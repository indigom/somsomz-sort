import 'capsule.dart';
import 'character_type.dart';
import 'move.dart';

enum LevelOutcome { playing, won, failedTimeout, failedDeadEnd }

/// Immutable snapshot of a level in progress.
class GameState {
  final int level;
  final List<Capsule> capsules;
  final int timerSecondsRemaining;
  final int timerSecondsTotal;
  final int loadedCount;
  final int targetLoadCount;
  final bool undoAvailable;
  final Move? lastMove;
  final LevelOutcome outcome;
  final int? selectedIndex;

  const GameState({
    required this.level,
    required this.capsules,
    required this.timerSecondsRemaining,
    required this.timerSecondsTotal,
    required this.loadedCount,
    required this.targetLoadCount,
    required this.undoAvailable,
    this.lastMove,
    this.outcome = LevelOutcome.playing,
    this.selectedIndex,
  });

  bool get isPlaying => outcome == LevelOutcome.playing;
  bool get isWon => outcome == LevelOutcome.won;
  bool get isFailed =>
      outcome == LevelOutcome.failedTimeout ||
      outcome == LevelOutcome.failedDeadEnd;

  int get elapsedSeconds => timerSecondsTotal - timerSecondsRemaining;

  /// 0.0 at start → 1.0 when time is up (villains reach the rocket).
  double get villainProgress {
    if (timerSecondsTotal <= 0) return 1;
    return (elapsedSeconds / timerSecondsTotal).clamp(0.0, 1.0);
  }

  Set<CharacterType> get activeTypes {
    final types = <CharacterType>{};
    for (final c in capsules) {
      types.addAll(c.characters);
    }
    return types;
  }

  GameState copyWith({
    int? level,
    List<Capsule>? capsules,
    int? timerSecondsRemaining,
    int? timerSecondsTotal,
    int? loadedCount,
    int? targetLoadCount,
    bool? undoAvailable,
    Move? lastMove,
    bool clearLastMove = false,
    LevelOutcome? outcome,
    int? selectedIndex,
    bool clearSelection = false,
  }) {
    return GameState(
      level: level ?? this.level,
      capsules: capsules ??
          this.capsules.map((c) => c.copyWith()).toList(growable: false),
      timerSecondsRemaining:
          timerSecondsRemaining ?? this.timerSecondsRemaining,
      timerSecondsTotal: timerSecondsTotal ?? this.timerSecondsTotal,
      loadedCount: loadedCount ?? this.loadedCount,
      targetLoadCount: targetLoadCount ?? this.targetLoadCount,
      undoAvailable: undoAvailable ?? this.undoAvailable,
      lastMove: clearLastMove ? null : (lastMove ?? this.lastMove),
      outcome: outcome ?? this.outcome,
      selectedIndex:
          clearSelection ? null : (selectedIndex ?? this.selectedIndex),
    );
  }
}
