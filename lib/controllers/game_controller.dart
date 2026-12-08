import 'dart:async';

import 'package:flutter/foundation.dart';

import '../game/level_config.dart';
import '../game/logic/game_engine.dart';
import '../game/logic/level_generator.dart';
import '../game/models/character_type.dart';
import '../game/models/game_state.dart';
import '../game/models/move.dart';
import '../game/progress/progress_store.dart';

/// In-flight claw transfer. Game rules stay in [GameEngine]; this only defers
/// [GameEngine.applyMove] until the crane releases.
class CraneTransfer {
  CraneTransfer({
    required this.from,
    required this.to,
    required this.type,
  });

  final int from;
  final int to;
  final CharacterType type;

  /// Claw has closed on the source top character (hide it in the capsule).
  bool grabbed = false;

  /// Cargo committed into game state at the target.
  bool released = false;
}

/// UI-facing controller: timer ticks, selection, undo snapshot, progress,
/// and claw-crane transfer lifecycle.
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
  CraneTransfer? _crane;
  int? _queuedTap;

  GameState? get state => _state;
  int get maxUnlockedLevel => _maxUnlocked;
  bool get isReady => _loaded;
  LevelGenerator get generator => _generator;
  GameEngine get engine => _engine;

  /// Non-null while the claw animation is running.
  CraneTransfer? get craneTransfer => _crane;

  bool get isCraneAnimating => _crane != null;

  Future<void> init() async {
    _maxUnlocked = await _progress.loadMaxUnlocked();
    _loaded = true;
    notifyListeners();
  }

  void startLevel(int level) {
    _timer?.cancel();
    _crane = null;
    _queuedTap = null;
    _state = _generator.generate(level);
    _undoSnapshot = null;
    _startTimer();
    notifyListeners();
  }

  /// Test / screenshot helper: load a fixed board without starting the timer.
  @visibleForTesting
  void debugLoadState(GameState state) {
    _timer?.cancel();
    _crane = null;
    _queuedTap = null;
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

    // Lock board input during the claw animation; remember at most one tap.
    if (_crane != null) {
      _queuedTap = index;
      return;
    }

    _handleTap(current, index);
  }

  void _handleTap(GameState current, int index) {
    if (index < 0 || index >= current.capsules.length) return;
    final capsule = current.capsules[index];
    if (capsule.loaded) return;

    // Selection (no move yet).
    if (current.selectedIndex == null) {
      if (capsule.isEmpty) return;
      _applyState(current.copyWith(selectedIndex: index));
      return;
    }

    // Toggle off.
    if (current.selectedIndex == index) {
      _applyState(current.copyWith(clearSelection: true));
      return;
    }

    final from = current.selectedIndex!;
    // Valid pour → start crane; applyMove happens on release.
    if (_engine.canMove(current.capsules, from, index)) {
      final type = current.capsules[from].top!;
      _undoSnapshot = UndoSnapshot.fromState(current);
      _crane = CraneTransfer(from: from, to: index, type: type);
      _state = current.copyWith(clearSelection: true);
      notifyListeners();
      return;
    }

    // Illegal target: clear selection (same outcome as GameEngine.selectCapsule).
    _applyState(current.copyWith(clearSelection: true));
  }

  /// Called when the claw closes on the source top character.
  void markCraneGrabbed() {
    final transfer = _crane;
    if (transfer == null || transfer.grabbed) return;
    transfer.grabbed = true;
    notifyListeners();
  }

  /// Called by the crane overlay when the claw opens over the target.
  void commitCraneRelease() {
    final transfer = _crane;
    final current = _state;
    if (transfer == null || transfer.released || current == null) return;

    transfer.released = true;
    final next = _engine.applyMove(
      current,
      Move(transfer.from, transfer.to),
    );
    if (next != null) {
      _applyState(next);
    } else {
      notifyListeners();
    }
  }

  /// Called when the claw finishes retracting to idle.
  void completeCraneAnimation() {
    _crane = null;
    final queued = _queuedTap;
    _queuedTap = null;
    notifyListeners();

    final current = _state;
    if (queued != null && current != null && current.isPlaying) {
      _handleTap(current, queued);
    }
  }

  void undo() {
    final current = _state;
    final snap = _undoSnapshot;
    if (current == null || !current.isPlaying) return;
    if (_crane != null) return; // locked during animation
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
      // Timer keeps ticking during claw animation.
      _applyState(_engine.tickTimer(current));
    });
  }

  void _applyState(GameState next) {
    _state = next;
    if (!next.isPlaying) {
      _timer?.cancel();
      _crane = null;
      _queuedTap = null;
      if (next.isWon) {
        // Fire-and-forget unlock; UI also awaits via callback.
        unawaited(onLevelCleared());
      }
    }
    notifyListeners();
  }
}
