import 'dart:math';

import '../level_config.dart';
import '../models/capsule.dart';
import '../models/character_type.dart';
import '../models/game_state.dart';
import '../models/move.dart';
import 'game_engine.dart';

/// Builds solvable levels by reverse-shuffling from a solved state.
///
/// Difficulty ramps across [LevelConfig.totalLevels]:
/// - Types: 3 → 8
/// - Empty helper capsules: 2 early, then 2–3 so boards stay solvable
/// - Scramble depth and timer scale with types + level
///
/// Generation is **deterministic per level** via [seed] (unless a shared
/// [random] override is injected for tests).
class LevelGenerator {
  LevelGenerator({
    this.seed = 42,
    Random? random,
    GameEngine? engine,
  })  : _randomOverride = random,
        _engine = engine ?? const GameEngine();

  /// Base seed mixed with the level number for stable boards.
  final int seed;

  final Random? _randomOverride;
  final GameEngine _engine;

  static const int totalLevels = LevelConfig.totalLevels;

  /// Level bands for type count (capsule count = types + empties).
  /// L1–10: 3, L11–25: 4, L26–40: 5, L41–55: 6, L56–75: 7, L76–100: 8
  int typeCountForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    if (L <= 10) return 3;
    if (L <= 25) return 4;
    if (L <= 40) return 5;
    if (L <= 55) return 6;
    if (L <= 75) return 7;
    return CharacterType.maxTypes;
  }

  /// Extra empty capsules so the puzzle stays playable as type count grows.
  int emptyCapsuleCountForLevel(int level) {
    final types = typeCountForLevel(level);
    if (types <= 4) return 2;
    if (types <= 6) return 2;
    // 7–8 types: one more empty buffer.
    return 3;
  }

  int capsuleCountForLevel(int level) =>
      typeCountForLevel(level) + emptyCapsuleCountForLevel(level);

  /// Timer scales with types and scramble depth; stays fair through L100.
  ///
  /// Full budget is then halved (rounded) so L1 ≈ 28s and L100 ≈ 177s.
  int timerSecondsForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    // Base for 3-type early levels, then grow with types and late-game depth.
    final full = 50 +
        (types - 3) * 25 +
        (L * 1.6).round() +
        (scrambleMovesForLevel(L) / 4).round();
    return (full / 2).round();
  }

  /// How many reverse pours to scramble the solved board.
  int scrambleMovesForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    // Gentle early, deeper late — not linear with L so L100 isn't absurd.
    final bandBonus = switch (types) {
      3 => 0,
      4 => 8,
      5 => 16,
      6 => 24,
      7 => 32,
      _ => 40,
    };
    return 14 + bandBonus + (L ~/ 5);
  }

  /// Per-level RNG so `generate(n)` is stable regardless of call order.
  Random rngForLevel(int level, {int attempt = 0}) {
    final override = _randomOverride;
    if (override != null) return override;
    final L = level.clamp(1, totalLevels);
    return Random(seed + L * 10007 + attempt * 7919);
  }

  GameState generate(int level) {
    final clamped = level.clamp(1, totalLevels);
    final typeCount = typeCountForLevel(clamped);
    final types = CharacterType.values.take(typeCount).toList();
    final empties = emptyCapsuleCountForLevel(clamped);
    final timer = timerSecondsForLevel(clamped);
    final baseMoves = scrambleMovesForLevel(clamped);

    List<Capsule>? best;

    // Deterministic retries: deeper scramble / different RNG stream until the
    // board has no completed capsules and at least one legal forward move.
    for (var attempt = 0; attempt < 32; attempt++) {
      final rng = rngForLevel(clamped, attempt: attempt);
      final start = <Capsule>[
        for (final t in types)
          Capsule(characters: List.filled(Capsule.capacity, t)),
        for (var i = 0; i < empties; i++) const Capsule(),
      ];

      final capsules = _scramble(
        start,
        baseMoves + attempt * 3,
        rng,
      );

      final noComplete = !_hasCompletedCapsule(capsules);
      final playable = _engine.hasLegalMoves(capsules);
      if (noComplete && playable) {
        return GameState(
          level: clamped,
          capsules: capsules,
          timerSecondsRemaining: timer,
          timerSecondsTotal: timer,
          loadedCount: 0,
          targetLoadCount: typeCount,
          undoAvailable: true,
        );
      }

      // Keep a playable candidate even if soft goals failed (shouldn't happen).
      if (playable) {
        best ??= capsules;
      }
    }

    final fallback = best ??
        _forceBreakOntoEmpties(
          <Capsule>[
            for (final t in types)
              Capsule(characters: List.filled(Capsule.capacity, t)),
            for (var i = 0; i < empties; i++) const Capsule(),
          ],
          rngForLevel(clamped, attempt: 99),
        );

    return GameState(
      level: clamped,
      capsules: fallback,
      timerSecondsRemaining: timer,
      timerSecondsTotal: timer,
      loadedCount: 0,
      targetLoadCount: typeCount,
      undoAvailable: true,
    );
  }

  List<Capsule> _scramble(List<Capsule> start, int moveCount, Random rng) {
    var capsules = start.map((c) => c.copyWith()).toList();
    var applied = 0;
    var guard = 0;
    final maxGuard = moveCount * 40;

    while (applied < moveCount && guard < maxGuard) {
      guard++;
      final moves = _reverseLegalMoves(capsules);
      if (moves.isEmpty) break;
      final move = moves[rng.nextInt(moves.length)];
      capsules = _applyReversePour(capsules, move);
      applied++;
    }

    if (_isFullySorted(capsules)) {
      final moves = _reverseLegalMoves(capsules);
      if (moves.isNotEmpty) {
        capsules = _applyReversePour(
          capsules,
          moves[rng.nextInt(moves.length)],
        );
      }
    }

    // Hard requirement: never start with a completed (full + uniform) capsule.
    capsules = _breakCompletedCapsules(capsules, rng);

    // Soft preference: break "3 identical on top" when possible without
    // creating a completed capsule or killing all legal forward moves.
    capsules = _preferBreakNearlySortedTops(capsules, rng);

    // Final hard pass.
    capsules = _breakCompletedCapsules(capsules, rng);

    return capsules;
  }

  /// Last-resort: peel every completed capsule onto an empty helper tube.
  List<Capsule> _forceBreakOntoEmpties(List<Capsule> start, Random rng) {
    var capsules = _scramble(start, scrambleMovesForLevel(1) + 20, rng);
    var guard = 0;
    while (_hasCompletedCapsule(capsules) && guard < 200) {
      guard++;
      final empties = <int>[
        for (var i = 0; i < capsules.length; i++)
          if (capsules[i].isEmpty) i,
      ];
      final completes = <int>[
        for (var i = 0; i < capsules.length; i++)
          if (capsules[i].isComplete) i,
      ];
      if (empties.isEmpty || completes.isEmpty) break;
      // Reverse pour: take from complete (`to`) onto empty (`from`).
      capsules = _applyReversePour(
        capsules,
        Move(empties.first, completes.first),
      );
    }
    return capsules;
  }

  /// Keep applying reverse pours that dismantle completed capsules.
  /// Prefers pouring onto empty tubes to preserve forward mobility.
  List<Capsule> _breakCompletedCapsules(List<Capsule> start, Random rng) {
    var capsules = start;
    var guard = 0;
    while (_hasCompletedCapsule(capsules) && guard < 800) {
      guard++;
      final breakers = _reverseMovesFromCompleted(capsules);
      final pool =
          breakers.isNotEmpty ? breakers : _reverseLegalMoves(capsules);
      if (pool.isEmpty) break;
      final next =
          _applyReversePour(capsules, pool[rng.nextInt(pool.length)]);
      // Refuse steps that remove the last legal forward move when another
      // breaker exists that keeps the board playable.
      if (!_engine.hasLegalMoves(next) && breakers.length > 1) {
        final playable = breakers
            .map((m) => _applyReversePour(capsules, m))
            .where(_engine.hasLegalMoves)
            .toList();
        if (playable.isNotEmpty) {
          capsules = playable[rng.nextInt(playable.length)];
          continue;
        }
      }
      capsules = next;
    }
    return capsules;
  }

  /// Soft: peel stacks that already show 3 identical on top (nearly sorted).
  List<Capsule> _preferBreakNearlySortedTops(List<Capsule> start, Random rng) {
    var capsules = start;
    var guard = 0;
    while (_hasThreeIdenticalOnTop(capsules) && guard < 400) {
      guard++;
      final breakers = _reverseMovesFromNearlySortedTop(capsules);
      if (breakers.isEmpty) break;

      var progressed = false;
      final order = List<Move>.from(breakers)..shuffle(rng);
      for (final move in order.take(16)) {
        final next = _applyReversePour(capsules, move);
        if (_hasCompletedCapsule(next)) continue;
        if (!_engine.hasLegalMoves(next)) continue;
        capsules = next;
        progressed = true;
        break;
      }
      if (!progressed) break;
    }
    return capsules;
  }

  bool _hasCompletedCapsule(List<Capsule> capsules) =>
      capsules.any((c) => c.isComplete);

  bool _hasThreeIdenticalOnTop(List<Capsule> capsules) =>
      capsules.any(_threeIdenticalOnTop);

  bool _threeIdenticalOnTop(Capsule c) {
    if (c.characters.length < 3) return false;
    final n = c.characters.length;
    final a = c.characters[n - 1];
    return a == c.characters[n - 2] && a == c.characters[n - 3];
  }

  /// Reverse moves that pour off a completed capsule (`to` = complete).
  /// Empty destinations first so we keep an open forward pour.
  List<Move> _reverseMovesFromCompleted(List<Capsule> capsules) {
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      if (!capsules[to].isComplete) continue;
      for (var from = 0; from < capsules.length; from++) {
        if (from == to) continue;
        if (capsules[from].isFull) continue;
        final move = Move(from, to);
        if (capsules[from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
  }

  /// Reverse moves that pour off a capsule with 3 identical on top.
  List<Move> _reverseMovesFromNearlySortedTop(List<Capsule> capsules) {
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      if (!_threeIdenticalOnTop(capsules[to])) continue;
      if (capsules[to].isComplete) continue; // handled by hard pass
      for (var from = 0; from < capsules.length; from++) {
        if (from == to) continue;
        if (capsules[from].isFull) continue;
        final move = Move(from, to);
        if (capsules[from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
  }

  List<Move> _reverseLegalMoves(List<Capsule> capsules) {
    final moves = <Move>[];
    for (var from = 0; from < capsules.length; from++) {
      for (var to = 0; to < capsules.length; to++) {
        if (from == to) continue;
        final source = capsules[from];
        final target = capsules[to];
        if (target.isEmpty) continue;
        if (source.isFull) continue;
        moves.add(Move(from, to));
      }
    }
    return moves;
  }

  List<Capsule> _applyReversePour(List<Capsule> capsules, Move move) {
    final next = capsules.map((c) => c.copyWith()).toList();
    final type = next[move.to].top!;
    next[move.to] = next[move.to].withTopRemoved();
    next[move.from] = next[move.from].withTopAdded(type);
    return next;
  }

  bool _isFullySorted(List<Capsule> capsules) {
    for (final c in capsules) {
      if (c.isEmpty) continue;
      if (c.characters.length != Capsule.capacity) return false;
      if (!c.characters.every((x) => x == c.characters.first)) return false;
    }
    return true;
  }

  /// Reverse-scramble boards are intended to stay solvable; this lightweight
  /// check used by tests requires a legal forward move (or already cleared).
  bool isPlayable(GameState state) =>
      _engine.hasLegalMoves(state.capsules) ||
      state.capsules.every((c) => c.isEmpty || c.isComplete);
}
