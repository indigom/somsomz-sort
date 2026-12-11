import '../models/capsule.dart';
import '../models/game_state.dart';
import '../models/move.dart';

/// Pure ball-sort rules, independent of Flutter UI.
///
/// Top same-type runs move **as a whole**. If the destination lacks space for
/// the entire run, the pour is illegal (no partial moves).
class GameEngine {
  const GameEngine();

  /// Size of the top run that would pour from [from] onto [to] (0 = illegal).
  int pourCount(List<Capsule> capsules, int from, int to) {
    if (!canMove(capsules, from, to)) return 0;
    return capsules[from].topRunLength;
  }

  /// Whether the entire top run of [from] can move onto [to].
  bool canMove(List<Capsule> capsules, int from, int to) {
    if (from == to) return false;
    if (from < 0 || to < 0 || from >= capsules.length || to >= capsules.length) {
      return false;
    }
    final source = capsules[from];
    final target = capsules[to];
    if (source.loaded || target.loaded) return false;
    // Completed capsules wait for load FX — treat as sealed.
    if (source.isComplete || target.isComplete) return false;
    if (source.isEmpty) return false;
    final run = source.topRunLength;
    if (run <= 0) return false;
    if (target.freeSlots < run) return false;
    if (target.isEmpty) return true;
    return target.top == source.top;
  }

  List<Move> legalMoves(List<Capsule> capsules) {
    final moves = <Move>[];
    for (var from = 0; from < capsules.length; from++) {
      for (var to = 0; to < capsules.length; to++) {
        final n = pourCount(capsules, from, to);
        if (n > 0) {
          moves.add(Move(from, to, count: n));
        }
      }
    }
    return moves;
  }

  bool hasLegalMoves(List<Capsule> capsules) =>
      legalMoves(capsules).isNotEmpty;

  /// Apply a whole-run pour. Returns null if illegal.
  ///
  /// Capsules that become [Capsule.isComplete] stay on the board (sealed) so
  /// the UI can play celebrate → crane-haul FX. Call [loadCapsule] when the
  /// FX finishes to mark them loaded.
  GameState? applyMove(GameState state, Move move) {
    if (!state.isPlaying) return null;
    final count = pourCount(state.capsules, move.from, move.to);
    if (count <= 0) return null;

    final capsules = state.capsules.map((c) => c.copyWith()).toList();
    final type = capsules[move.from].top!;
    capsules[move.from] = capsules[move.from].withTopRunRemoved(count);
    capsules[move.to] = capsules[move.to].withTopRunAdded(type, count);

    final next = state.copyWith(
      capsules: capsules,
      lastMove: Move(move.from, move.to, count: count),
      clearSelection: true,
      outcome: LevelOutcome.playing,
    );

    return _withDeadEndCheck(next);
  }

  /// Mark a completed capsule as loaded onto the rocket (after load FX).
  GameState loadCapsule(GameState state, int index) {
    if (!state.isPlaying) return state;
    if (index < 0 || index >= state.capsules.length) return state;
    final capsule = state.capsules[index];
    if (!capsule.isComplete) return state;

    final capsules = state.capsules.map((c) => c.copyWith()).toList();
    capsules[index] = capsules[index].markLoaded();
    final loadedCount = state.loadedCount + 1;
    final won = loadedCount >= state.targetLoadCount;

    final next = state.copyWith(
      capsules: capsules,
      loadedCount: loadedCount,
      clearSelection: true,
      outcome: won ? LevelOutcome.won : LevelOutcome.playing,
    );
    if (won) return next;
    return _withDeadEndCheck(next);
  }

  /// Indices of capsules that are complete but not yet loaded.
  List<int> pendingLoadIndices(GameState state) {
    final out = <int>[];
    for (var i = 0; i < state.capsules.length; i++) {
      if (state.capsules[i].isComplete) out.add(i);
    }
    return out;
  }

  GameState _withDeadEndCheck(GameState state) {
    final unsorted = state.capsules.any(
      (c) => !c.loaded && !c.isComplete && c.characters.isNotEmpty,
    );
    final awaitingFx = state.capsules.any((c) => c.isComplete);
    if (unsorted && !hasLegalMoves(state.capsules) && !awaitingFx) {
      return state.copyWith(outcome: LevelOutcome.failedDeadEnd);
    }
    return state;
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
