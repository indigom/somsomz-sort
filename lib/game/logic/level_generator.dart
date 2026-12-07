import 'dart:math';

import '../models/capsule.dart';
import '../models/character_type.dart';
import '../models/game_state.dart';
import '../models/move.dart';
import 'game_engine.dart';

/// Builds solvable levels by reverse-shuffling from a solved state.
class LevelGenerator {
  LevelGenerator({Random? random, GameEngine? engine})
      : _random = random ?? Random(),
        _engine = engine ?? const GameEngine();

  final Random _random;
  final GameEngine _engine;

  /// Level 1 → 3 types; grows with level; capped at 8.
  int typeCountForLevel(int level) {
    final n = 2 + level; // L1=3, L2=4, ...
    return n.clamp(3, CharacterType.maxTypes);
  }

  /// Extra empty capsules so the puzzle is playable.
  int emptyCapsuleCountForLevel(int level) {
    final types = typeCountForLevel(level);
    if (types <= 3) return 2;
    if (types <= 5) return 2;
    return 2;
  }

  /// Timer scales with difficulty (more types → more time).
  int timerSecondsForLevel(int level) {
    final types = typeCountForLevel(level);
    // Base 45s + 20s per type beyond 3 + small level bump.
    return 45 + (types - 3) * 20 + (level.clamp(1, 20) * 3);
  }

  /// How many reverse pours to scramble the solved board.
  int scrambleMovesForLevel(int level) {
    final types = typeCountForLevel(level);
    return 12 + types * 6 + level * 2;
  }

  GameState generate(int level) {
    final typeCount = typeCountForLevel(level);
    final types = CharacterType.values.take(typeCount).toList();
    final empties = emptyCapsuleCountForLevel(level);

    // Solved: one full capsule per type + empties.
    var capsules = <Capsule>[
      for (final t in types)
        Capsule(characters: List.filled(Capsule.capacity, t)),
      for (var i = 0; i < empties; i++) const Capsule(),
    ];

    capsules = _scramble(capsules, scrambleMovesForLevel(level));

    return GameState(
      level: level,
      capsules: capsules,
      timerSecondsRemaining: timerSecondsForLevel(level),
      timerSecondsTotal: timerSecondsForLevel(level),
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

    // Ensure we didn't accidentally leave a fully sorted board.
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

  /// Reverse of a normal pour: take top of [to] and put onto [from],
  /// allowing breakup of uniform stacks (used only for generation).
  List<Move> _reverseLegalMoves(List<Capsule> capsules) {
    final moves = <Move>[];
    for (var from = 0; from < capsules.length; from++) {
      for (var to = 0; to < capsules.length; to++) {
        if (from == to) continue;
        final source = capsules[from]; // will receive
        final target = capsules[to]; // will donate top
        if (target.isEmpty) continue;
        if (source.isFull) continue;
        // Prefer breaking non-empty stacks; always legal if space exists.
        moves.add(Move(from, to));
      }
    }
    return moves;
  }

  List<Capsule> _applyReversePour(List<Capsule> capsules, Move move) {
    // move.from receives, move.to donates (inverse of GameEngine.applyMove).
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

  /// Quick check that the generated board has at least one legal forward move.
  bool isPlayable(GameState state) =>
      _engine.hasLegalMoves(state.capsules) ||
      state.capsules.every((c) => c.isEmpty || c.isComplete);
}
