import '../models/capsule.dart';
import '../models/game_state.dart';
import '../models/move.dart';

/// Pure ball-sort rules, independent of Flutter UI.
class GameEngine {
  const GameEngine();

  /// Whether the top character of [from] can move onto [to].
  bool canMove(List<Capsule> capsules, int from, int to) {
    if (from == to) return false;
    if (from < 0 || to < 0 || from >= capsules.length || to >= capsules.length) {
      return false;
    }
    final source = capsules[from];
    final target = capsules[to];
    if (source.loaded || target.loaded) return false;
    if (source.isEmpty) return false;
    if (target.isFull) return false;
    if (target.isEmpty) return true;
    return target.top == source.top;
  }

  List<Move> legalMoves(List<Capsule> capsules) {
    final moves = <Move>[];
    for (var from = 0; from < capsules.length; from++) {
      for (var to = 0; to < capsules.length; to++) {
        if (canMove(capsules, from, to)) {
          moves.add(Move(from, to));
        }
      }
    }
    return moves;
  }

  bool hasLegalMoves(List<Capsule> capsules) =>
      legalMoves(capsules).isNotEmpty;

  /// Apply a move. Returns null if illegal.
  /// Completes & loads capsules that become full of one type.
  GameState? applyMove(GameState state, Move move) {
    if (!state.isPlaying) return null;
    if (!canMove(state.capsules, move.from, move.to)) return null;

    final capsules = state.capsules.map((c) => c.copyWith()).toList();
    final moving = capsules[move.from].top!;
    capsules[move.from] = capsules[move.from].withTopRemoved();
    capsules[move.to] = capsules[move.to].withTopAdded(moving);

    var loadedCount = state.loadedCount;
    for (var i = 0; i < capsules.length; i++) {
      if (capsules[i].isComplete) {
        capsules[i] = capsules[i].markLoaded();
        loadedCount++;
      }
    }

    final won = loadedCount >= state.targetLoadCount;
    final next = state.copyWith(
      capsules: capsules,
      loadedCount: loadedCount,
      lastMove: move,
      clearSelection: true,
      outcome: won ? LevelOutcome.won : LevelOutcome.playing,
    );

    if (won) return next;

    final remaining = capsules.any((c) => !c.loaded && c.characters.isNotEmpty);
    if (remaining && !hasLegalMoves(capsules)) {
      return next.copyWith(outcome: LevelOutcome.failedDeadEnd);
    }
    return next;
  }

  GameState tickTimer(GameState state) {
    if (!state.isPlaying) return state;
    final remaining = state.timerSecondsRemaining - 1;
    if (remaining <= 0) {
      return state.copyWith(
        timerSecondsRemaining: 0,
        outcome: LevelOutcome.failedTimeout,
        clearSelection: true,
      );
    }
    return state.copyWith(timerSecondsRemaining: remaining);
  }

  GameState selectCapsule(GameState state, int index) {
    if (!state.isPlaying) return state;
    if (index < 0 || index >= state.capsules.length) return state;
    final capsule = state.capsules[index];
    if (capsule.loaded) return state;

    if (state.selectedIndex == null) {
      if (capsule.isEmpty) return state;
      return state.copyWith(selectedIndex: index);
    }

    if (state.selectedIndex == index) {
      return state.copyWith(clearSelection: true);
    }

    final move = Move(state.selectedIndex!, index);
    return applyMove(state, move) ?? state.copyWith(clearSelection: true);
  }
}

/// Snapshot-based undo helper used by the controller.
class UndoSnapshot {
  final List<Capsule> capsules;
  final int loadedCount;

  const UndoSnapshot({
    required this.capsules,
    required this.loadedCount,
  });

  static UndoSnapshot fromState(GameState state) => UndoSnapshot(
        capsules: state.capsules.map((c) => c.copyWith()).toList(),
        loadedCount: state.loadedCount,
      );
}
