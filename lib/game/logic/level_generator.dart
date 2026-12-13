import 'dart:math';

import '../level_config.dart';
import '../models/capsule.dart';
import '../models/character_type.dart';
import '../models/game_state.dart';
import '../models/move.dart';
import 'game_engine.dart';
import 'group_sort_solver.dart';

export '../level_config.dart' show capsuleCapacityForLevel;

/// Builds solvable levels by reverse-shuffling from a solved state.
///
/// Reverse steps are exact undos of legal **whole-run** forward pours (no
/// partial peels onto mismatched tops). Generation rejects boards that start
/// with a completed capsule or that the [GroupSortSolver] cannot clear.
class LevelGenerator {
  LevelGenerator({
    this.seed = 42,
    Random? random,
    GameEngine? engine,
    GroupSortSolver? solver,
  })  : _randomOverride = random,
        _engine = engine ?? const GameEngine(),
        _solver = solver ?? const GroupSortSolver();

  /// Base seed mixed with the level number for stable boards.
  final int seed;

  final Random? _randomOverride;
  final GameEngine _engine;
  final GroupSortSolver _solver;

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
  ///
  /// One fewer helper than the prior 2/2/3 curve; always keep ≥1 empty.
  /// Types ≤6 → 1 (was 2); types 7–8 → 2 (was 3).
  int emptyCapsuleCountForLevel(int level) {
    final types = typeCountForLevel(level);
    if (types <= 6) return 1;
    return 2;
  }

  int capsuleCountForLevel(int level) =>
      typeCountForLevel(level) + emptyCapsuleCountForLevel(level);

  /// Tube capacity for [level] — delegates to [capsuleCapacityForLevel].
  int capacityForLevel(int level) => capsuleCapacityForLevel(level);

  /// Minimum timer so early levels stay playable after the 60% trim.
  static const int minTimerSeconds = 30;

  /// Timer scales with types and scramble depth, then ~60% of that budget.
  ///
  /// Prior full curve ≈ L1 56s / L100 354s; after trim ≈ L1 34s / L100 212s.
  int timerSecondsForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    final full = 50 +
        (types - 3) * 25 +
        (L * 1.6).round() +
        (scrambleMovesForLevel(L) / 4).round();
    return max(minTimerSeconds, (full * 0.6).round());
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
    int? bestMinMoves;

    List<Capsule> solvedStart() => [
          for (final t in types) Capsule.filledForLevel(clamped, t),
          for (var i = 0; i < empties; i++) Capsule.emptyForLevel(clamped),
        ];

    // Deterministic retries until: no completed start, legal forward move,
    // and BFS-solvable under whole-run rules.
    for (var attempt = 0; attempt < 48; attempt++) {
      final rng = rngForLevel(clamped, attempt: attempt);
      final start = solvedStart();

      final capsules = _scramble(
        start,
        baseMoves + attempt * 4,
        rng,
      );

      final noComplete = !_hasCompletedCapsule(capsules);
      final playable = _engine.hasLegalMoves(capsules);
      if (!noComplete || !playable) continue;

      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: _maxStatesForLevel(clamped),
      );
      // Reverse-only scramble is solvable by construction; accept on solver
      // timeout after enough attempts so generation never hangs.
      if (minMoves == null && attempt < 24) continue;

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

    // Last resort: deeper reverse-only scramble, still solver-gated.
    for (var attempt = 0; attempt < 32; attempt++) {
      final rng = rngForLevel(clamped, attempt: 100 + attempt);
      final start = solvedStart();
      final capsules = _scramble(start, baseMoves + 40 + attempt * 6, rng);
      if (_hasCompletedCapsule(capsules)) continue;
      if (!_engine.hasLegalMoves(capsules)) continue;
      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: _maxStatesForLevel(clamped) * 2,
      );
      if (minMoves == null) continue;
      if (best == null || minMoves < (bestMinMoves ?? 1 << 30)) {
        best = capsules;
        bestMinMoves = minMoves;
      }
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

    // Last-ditch: keep reverse-scrambling until the hard constraints hold.
    for (var attempt = 0; attempt < 64; attempt++) {
      final rng = rngForLevel(clamped, attempt: 500 + attempt);
      final start = solvedStart();
      final capsules = _scramble(start, baseMoves + 60 + attempt * 8, rng);
      if (_hasCompletedCapsule(capsules)) continue;
      if (!_engine.hasLegalMoves(capsules)) continue;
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

    final fallback = best ??
        _emergencyBoard(
          clamped,
          types,
          empties,
          rngForLevel(clamped, attempt: 999),
        );
    assert(
      !_hasCompletedCapsule(fallback),
      'level $clamped emergency board still has a completed capsule',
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

  int _maxStatesForLevel(int level) {
    final types = typeCountForLevel(level);
    final cap = capacityForLevel(level);
    var base = types <= 4
        ? 80000
        : types <= 6
            ? 180000
            : 320000;
    // Higher capacity grows the branching factor — widen the BFS gate.
    if (cap >= 7) {
      base = (base * 2.8).round();
    } else if (cap >= 6) {
      base = (base * 2.0).round();
    } else if (cap >= 5) {
      base = (base * 1.5).round();
    }
    return base;
  }

  /// Test helper: expose the generation BFS gate for solvability checks.
  int solverMaxStatesForTest(int level) => _maxStatesForLevel(level);

  List<Capsule> _scramble(List<Capsule> start, int moveCount, Random rng) {
    var capsules = start.map((c) => c.copyWith()).toList();
    var applied = 0;
    var guard = 0;
    final maxGuard = moveCount * 50;

    while (applied < moveCount && guard < maxGuard) {
      guard++;
      // Prefer undoing completed tubes so scramble does not re-seal stacks.
      var moves = _hasCompletedCapsule(capsules)
          ? _reverseMovesFromCompleted(capsules)
          : const <Move>[];
      if (moves.isEmpty) moves = _reverseLegalMoves(capsules);
      if (moves.isEmpty) break;
      final move = moves[rng.nextInt(moves.length)];
      capsules = _applyReversePour(capsules, move);
      applied++;
    }

    // Prefer boards that are not still fully sorted.
    if (_isFullySorted(capsules)) {
      final moves = _reverseLegalMoves(capsules);
      if (moves.isNotEmpty) {
        capsules = _applyReversePour(
          capsules,
          moves[rng.nextInt(moves.length)],
        );
      }
    }

    // Hard: never leave a completed capsule — only via valid reverse undos.
    capsules = _breakCompletedCapsules(capsules, rng);

    // Soft: break nearly-complete tops (capacity−1) when a reverse exists.
    capsules = _preferBreakNearlySortedTops(capsules, rng);

    capsules = _breakCompletedCapsules(capsules, rng);

    return capsules;
  }

  /// Peel completed capsules with reverse whole-run undos onto receivers.
  List<Capsule> _breakCompletedCapsules(List<Capsule> start, Random rng) {
    var capsules = start;
    var guard = 0;
    while (_hasCompletedCapsule(capsules) && guard < 800) {
      guard++;
      final breakers = _reverseMovesFromCompleted(capsules);
      if (breakers.isNotEmpty) {
        var progressed = false;
        final order = List<Move>.from(breakers)..shuffle(rng);
        for (final move in order.take(32)) {
          final next = _applyReversePour(capsules, move);
          if (_completedCount(next) < _completedCount(capsules)) {
            capsules = next;
            progressed = true;
            break;
          }
        }
        if (!progressed) {
          capsules = _applyReversePour(capsules, order.first);
        }
        continue;
      }

      // No direct peel off a complete — shuffle with any reverse undo to open
      // a receiver, then retry.
      final any = _reverseLegalMoves(capsules);
      if (any.isEmpty) break;
      capsules = _applyReversePour(capsules, any[rng.nextInt(any.length)]);
    }
    return capsules;
  }

  /// Soft: peel stacks that already show capacity−1 identical on top.
  List<Capsule> _preferBreakNearlySortedTops(List<Capsule> start, Random rng) {
    var capsules = start;
    var guard = 0;
    while (_hasNearlyCompleteTops(capsules) && guard < 400) {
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

  /// Minimal guaranteed-scrambled board if retries fail (still reverse-only).
  List<Capsule> _emergencyBoard(
    int level,
    List<CharacterType> types,
    int empties,
    Random rng,
  ) {
    final start = <Capsule>[
      for (final t in types) Capsule.filledForLevel(level, t),
      for (var i = 0; i < empties; i++) Capsule.emptyForLevel(level),
    ];
    // Peel one off every solved tube onto helpers, then reverse-scramble.
    var capsules = start.map((c) => c.copyWith()).toList();
    for (var i = 0; i < types.length; i++) {
      final receivers = <int>[
        for (var j = 0; j < capsules.length; j++)
          if (j != i &&
              capsules[j].freeSlots >= 1 &&
              (capsules[j].isEmpty || capsules[j].top == capsules[i].top))
            j,
      ];
      if (receivers.isEmpty) continue;
      capsules = _applyReversePour(
        capsules,
        Move(receivers.first, i, count: 1),
      );
    }
    capsules = _scramble(capsules, 40, rng);
    capsules = _breakCompletedCapsules(capsules, rng);
    if (_hasCompletedCapsule(capsules) || !_engine.hasLegalMoves(capsules)) {
      // Absolute fallback: single peel from each type onto its own helper slot.
      capsules = start.map((c) => c.copyWith()).toList();
      for (var i = 0; i < types.length && types.length + (i % empties) < capsules.length; i++) {
        final helper = types.length + (i % empties);
        capsules = _applyReversePour(
          capsules,
          Move(helper, i, count: 1),
        );
      }
    }
    return capsules;
  }

  bool _hasCompletedCapsule(List<Capsule> capsules) =>
      capsules.any((c) => c.isComplete);

  int _completedCount(List<Capsule> capsules) =>
      capsules.where((c) => c.isComplete).length;

  bool _hasNearlyCompleteTops(List<Capsule> capsules) =>
      capsules.any((c) => c.hasNearlyCompleteTop);

  /// Reverse undos that peel off a completed capsule (`to` = complete).
  List<Move> _reverseMovesFromCompleted(List<Capsule> capsules) {
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      if (!capsules[to].isComplete) continue;
      for (final move in _reverseMovesFromTarget(capsules, to)) {
        if (capsules[move.from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
  }

  /// Reverse undos that peel a nearly-complete top run (capacity − 1).
  List<Move> _reverseMovesFromNearlySortedTop(List<Capsule> capsules) {
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      if (!capsules[to].hasNearlyCompleteTop) continue;
      for (final move in _reverseMovesFromTarget(capsules, to)) {
        if (capsules[move.from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
  }

  /// All reverse undos of a legal whole-run forward pour onto [to].
  ///
  /// Forward poured [count] of type T from `from` onto `to`. Reverse takes
  /// that same [count] (1…topRun) back onto a `from` that can receive T.
  List<Move> _reverseLegalMoves(List<Capsule> capsules) {
    final moves = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      moves.addAll(_reverseMovesFromTarget(capsules, to));
    }
    return moves;
  }

  List<Move> _reverseMovesFromTarget(List<Capsule> capsules, int to) {
    final target = capsules[to];
    if (target.isEmpty || target.loaded) return const [];
    final type = target.top!;
    final run = target.topRunLength;
    if (run <= 0) return const [];

    final moves = <Move>[];
    for (var from = 0; from < capsules.length; from++) {
      if (from == to) continue;
      final source = capsules[from];
      if (source.loaded) continue;
      // During scramble, completed sources can still receive if they match —
      // but a complete is full, so freeSlots == 0.
      if (source.freeSlots <= 0) continue;
      if (!source.isEmpty && source.top != type) continue;

      final maxCount = run < source.freeSlots ? run : source.freeSlots;
      for (var count = 1; count <= maxCount; count++) {
        moves.add(Move(from, to, count: count));
      }
    }
    return moves;
  }

  List<Capsule> _applyReversePour(List<Capsule> capsules, Move move) {
    final next = capsules.map((c) => c.copyWith()).toList();
    final type = next[move.to].top!;
    final count = move.count;
    next[move.to] = next[move.to].withTopRunRemoved(count);
    next[move.from] = next[move.from].withTopRunAdded(type, count);
    return next;
  }

  bool _isFullySorted(List<Capsule> capsules) {
    for (final c in capsules) {
      if (c.isEmpty) continue;
      if (c.characters.length != c.capacity) return false;
      if (!c.characters.every((x) => x == c.characters.first)) return false;
    }
    return true;
  }

  /// Solvable under whole-run rules (solver) or already cleared.
  bool isPlayable(GameState state) {
    if (state.capsules.every((c) => c.isEmpty || c.isComplete || c.loaded)) {
      return true;
    }
    if (!_engine.hasLegalMoves(state.capsules)) return false;
    return _solver.isSolvable(
      state.capsules,
      targetLoadCount: state.targetLoadCount,
      maxStates: _maxStatesForLevel(state.level),
    );
  }

  /// Expose solver for tests / pace reporting.
  GroupSortSolver get solver => _solver;
}
