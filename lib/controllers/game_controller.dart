import 'dart:async';

import 'package:flutter/foundation.dart';

import '../game/level_config.dart';
import '../game/logic/game_engine.dart';
import '../game/logic/level_generator.dart';
import '../game/models/game_state.dart';
import '../game/progress/progress_store.dart';

/// UI-facing controller: timer ticks, selection, undo snapshot, progress.
class GameController extends ChangeNotifier {
  GameController({
    GameEngine? engine,
    LevelGenerator? generator,
    ProgressStore? progressStore,
  })  : _engine = engine ?? const GameEngine(),
        _generator = generator ?? LevelGenerator(),
        _progress = progressStore ?? ProgressStore();

  final GameEngine _engine;
  final LevelGenerator _generator;
  final ProgressStore _progress;

  GameState? _state;
  UndoSnapshot? _undoSnapshot;
  Timer? _timer;
  int _maxUnlocked = 1;
  bool _loaded = false;

  GameState? get state => _state;
  int get maxUnlockedLevel => _maxUnlocked;
  bool get isReady => _loaded;
  LevelGenerator get generator => _generator;

  Future<void> init() async {
    _maxUnlocked = await _progress.loadMaxUnlocked();
    _loaded = true;
    notifyListeners();
  }

  void startLevel(int level) {
    _timer?.cancel();
    _state = _generator.generate(level);
    _undoSnapshot = null;
    _startTimer();
    notifyListeners();
  }

  /// Test / screenshot helper: load a fixed board without starting the timer.
  @visibleForTesting
  void debugLoadState(GameState state) {
    _timer?.cancel();
    _state = state;
    _undoSnapshot = null;
    notifyListeners();
  }

  void restartLevel() {
    final level = _state?.level ?? 1;
    startLevel(level);
  }

  void tapCapsule(int index) {
    final current = _state;
    if (current == null || !current.isPlaying) return;

    // Before applying a move from a selection, snapshot for undo.
    final hadSelection = current.selectedIndex != null;
    if (hadSelection && current.selectedIndex != index) {
      _undoSnapshot = UndoSnapshot.fromState(current);
    }

    final next = _engine.selectCapsule(current, index);
    _applyState(next);
  }

  void undo() {
    final current = _state;
    final snap = _undoSnapshot;
    if (current == null || !current.isPlaying) return;
    if (!current.undoAvailable || snap == null) return;

    _state = current.copyWith(
      capsules: snap.capsules.map((c) => c.copyWith()).toList(),
      loadedCount: snap.loadedCount,
      undoAvailable: false,
      clearLastMove: true,
      clearSelection: true,
      outcome: LevelOutcome.playing,
    );
    _undoSnapshot = null;
    notifyListeners();
  }

  Future<void> onLevelCleared() async {
    final level = _state?.level ?? 1;
    // Cap at totalLevels so clearing L100 does not show "해금 101 / 100".
    final unlock = (level + 1).clamp(1, LevelConfig.totalLevels);
    await _progress.unlockThrough(unlock);
    _maxUnlocked = await _progress.loadMaxUnlocked();
    notifyListeners();
  }

  void disposeController() {
    _timer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = _state;
      if (current == null || !current.isPlaying) {
        _timer?.cancel();
        return;
      }
      _applyState(_engine.tickTimer(current));
    });
  }

  void _applyState(GameState next) {
    _state = next;
    if (!next.isPlaying) {
      _timer?.cancel();
      if (next.isWon) {
        // Fire-and-forget unlock; UI also awaits via callback.
        unawaited(onLevelCleared());
      }
    }
    notifyListeners();
  }
}
