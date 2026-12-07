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
class LevelGenerator {
  LevelGenerator({Random? random, GameEngine? engine})
      : _random = random ?? Random(),
        _engine = engine ?? const GameEngine();

  final Random _random;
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
  int timerSecondsForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    // Base for 3-type early levels, then grow with types and late-game depth.
    // L1 ≈ 60s, mid ≈ 2–3 min, L100 ≈ ~4.5 min.
    return 50 +
        (types - 3) * 25 +
        (L * 1.6).round() +
        (scrambleMovesForLevel(L) / 4).round();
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

  GameState generate(int level) {
    final clamped = level.clamp(1, totalLevels);
    final typeCount = typeCountForLevel(clamped);
    final types = CharacterType.values.take(typeCount).toList();
    final empties = emptyCapsuleCountForLevel(clamped);

    var capsules = <Capsule>[
      for (final t in types)
        Capsule(characters: List.filled(Capsule.capacity, t)),
      for (var i = 0; i < empties; i++) const Capsule(),
    ];

    capsules = _scramble(capsules, scrambleMovesForLevel(clamped));

    final timer = timerSecondsForLevel(clamped);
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

  List<Capsule> _scramble(List<Capsule> start, int moveCount) {
    var capsules = start.map((c) => c.copyWith()).toList();
    var applied = 0;
    var guard = 0;
    final maxGuard = moveCount * 40;

    while (applied < moveCount && guard < maxGuard) {
      guard++;
      final moves = _reverseLegalMoves(capsules);
      if (moves.isEmpty) break;
      final move = moves[_random.nextInt(moves.length)];
      capsules = _applyReversePour(capsules, move);
      applied++;
    }

    if (_isFullySorted(capsules)) {
      final moves = _reverseLegalMoves(capsules);
      if (moves.isNotEmpty) {
        capsules = _applyReversePour(
          capsules,
          moves[_random.nextInt(moves.length)],
        );
      }
    }

    return capsules;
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

  bool isPlayable(GameState state) =>
      _engine.hasLegalMoves(state.capsules) ||
      state.capsules.every((c) => c.isEmpty || c.isComplete);
}
