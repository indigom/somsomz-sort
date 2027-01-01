import 'dart:async';

import 'package:flutter/foundation.dart';

import '../game/fx/capsule_load_fx.dart';
import '../game/fx/character_land.dart';
import '../game/level_config.dart';
import '../game/logic/board_shuffle.dart';
import '../game/logic/game_engine.dart';
import '../game/logic/level_generator.dart';
import '../game/models/capsule.dart';
import '../game/models/character_type.dart';
import '../game/models/game_state.dart';
import '../game/models/move.dart';
import '../game/progress/progress_store.dart';
import '../ui/audio/sfx.dart';

/// Short character pour presentation (immediate board apply + jump arc).
class CharacterJump {
  CharacterJump({
    required this.from,
    required this.to,
    required this.type,
    this.count = 1,
  });

  final int from;
  final int to;
  final CharacterType type;

  /// How many top-run characters moved together.
  final int count;
}

/// Celebrate → crane-haul presentation for one completed capsule.
class CapsuleLoadFx {
  CapsuleLoadFx({
    required this.index,
    required this.capsule,
  });

  final int index;

  /// Snapshot at celebrate start (board slot clears when claw grabs).
  final Capsule capsule;

  CapsuleLoadPhase phase = CapsuleLoadPhase.celebrate;
  bool grabbed = false;
  bool released = false;

  /// True once [GameEngine.loadCapsule] committed this capsule.
  bool committed = false;
}

/// UI-facing controller: timer, selection, jump, capsule-load crane, SFX.
class GameController extends ChangeNotifier {
  GameController({
    GameEngine? engine,
    LevelGenerator? generator,
    ProgressStore? progressStore,
    Sfx? sfx,
  })  : _engine = engine ?? const GameEngine(),
        _generator = generator ?? LevelGenerator(),
        _progress = progressStore ?? ProgressStore(),
        _sfx = sfx ?? Sfx();

  final GameEngine _engine;
  final LevelGenerator _generator;
  final ProgressStore _progress;
  final Sfx _sfx;

  /// Called after a clear has been saved on this device.
  VoidCallback? onProgressSaved;

  GameState? _state;
  UndoSnapshot? _undoSnapshot;
  Timer? _timer;
  int _maxUnlocked = 1;
  bool _loaded = false;
  CharacterJump? _jump;
  int? _queuedTap;
  CapsuleLoadFx? _loadFx;
  final List<CapsuleLoadFx> _loadFxQueue = [];
  bool _soundEnabled = true;
  int? _rejectTargetIndex;
  int _rejectPulse = 0;
  Timer? _rejectTimer;
  int? _landTargetIndex;
  int _landPulse = 0;
  Timer? _landTimer;

  /// All targets logically loaded; win dialog waits until haul FX finishes
  /// plus [rocketLaunchDelay] after the last cargo release retracts.
  bool _pendingWin = false;

  /// Beat between last capsule cargo arrival and rocket fly-off / clear dialog.
  static const Duration rocketLaunchDelay = Duration(milliseconds: 400);

  Timer? _winPresentationTimer;

  /// Celebrate hold → auto-start haul (UI must not schedule this in build).
  Timer? _celebrateHaulTimer;

  GameState? get state => _state;

  /// Release builds stay progress-gated. Debug builds, or release with
  /// `--dart-define=UNLOCK_ALL_LEVELS=true`, expose every level in select.
  static const bool unlockAllLevels = bool.fromEnvironment(
    'UNLOCK_ALL_LEVELS',
    defaultValue: false,
  );

  int get maxUnlockedLevel {
    if (kDebugMode || unlockAllLevels) return LevelConfig.totalLevels;
    return _maxUnlocked;
  }

  bool get isReady => _loaded;
  LevelGenerator get generator => _generator;
  GameEngine get engine => _engine;
  Sfx get sfx => _sfx;
  bool get soundEnabled => _soundEnabled;

  /// Capsule that briefly flashes when an illegal pour target is tapped.
  int? get rejectTargetIndex => _rejectTargetIndex;

  /// Monotonic pulse so UI can re-trigger reject animation.
  int get rejectPulse => _rejectPulse;

  /// Capsule that plays a soft land jiggle after a pour settles.
  int? get landTargetIndex => _landTargetIndex;

  /// Monotonic pulse so UI can re-trigger land squash/stretch.
  int get landPulse => _landPulse;

  @visibleForTesting
  bool get debugHasUndoSnapshot => _undoSnapshot != null;

  @visibleForTesting
  List<Capsule>? get debugUndoCapsules =>
      _undoSnapshot?.capsules.map((c) => c.copyWith()).toList();

  @visibleForTesting
  bool get debugPendingWin => _pendingWin;

  CharacterJump? get characterJump => _jump;
  bool get isJumpAnimating => _jump != null;

  CapsuleLoadFx? get loadFx => _loadFx;
  bool get isLoadFxAnimating => _loadFx != null;
  bool get isCraneHauling =>
      _loadFx != null && _loadFx!.phase == CapsuleLoadPhase.hauling;

  /// True while any celebrate/haul is queued or active.
  bool get hasPendingLoadFx =>
      _loadFx != null || _loadFxQueue.isNotEmpty;

  /// Jump arc briefly locks pours; crane haul does **not** lock the board.
  bool get isBoardLocked => isJumpAnimating;

  /// Clear / launch dialog should wait for this (includes post-haul beat).
  bool get isAwaitingClearPresentation =>
      _pendingWin || _winPresentationTimer != null;

  Future<void> init() async {
    _maxUnlocked = await _progress.loadMaxUnlocked();
    _soundEnabled = await _progress.loadSoundEnabled();
    _sfx.soundEnabled = _soundEnabled;
    _loaded = true;
    notifyListeners();
  }

  /// Picks up progress that was written to the store from outside.
  Future<void> reloadProgress() async {
    _maxUnlocked = await _progress.loadMaxUnlocked();
    notifyListeners();
  }

  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    await _sfx.setSoundEnabled(enabled);
    await _progress.setSoundEnabled(enabled);
    notifyListeners();
  }

  Future<void> toggleSound() => setSoundEnabled(!_soundEnabled);

  /// First user gesture — unlocks web audio.
  Future<void> noteUserGesture() => _sfx.unlockFromUserGesture();

  void startLevel(int level) {
    _timer?.cancel();
    _cancelWinPresentation();
    _resetFx();
    _pendingWin = false;
    _state = _generator.generate(level);
    _undoSnapshot = null;
    _startTimer();
    notifyListeners();
  }

  @visibleForTesting
  void debugLoadState(GameState state) {
    _timer?.cancel();
    _cancelWinPresentation();
    _resetFx();
    _pendingWin = false;
    _state = state;
    _undoSnapshot = null;
    notifyListeners();
  }

  void restartLevel() {
    final level = _state?.level ?? 1;
    startLevel(level);
  }

  /// True before the first pour of this attempt, including after a restart.
  ///
  /// A pour locks shuffle until the player restarts or undoes back to the
  /// opening board. Shuffle is for trying a new opening combination, not for
  /// changing a board that is already in play.
  bool get canShuffle {
    final current = _state;
    if (current == null || !current.isPlaying) return false;
    if (_pendingWin || isBoardLocked || hasPendingLoadFx) return false;
    if (isAwaitingClearPresentation) return false;
    if (current.lastMove != null || current.loadedCount > 0) return false;
    if (current.capsules.any((c) => c.isComplete || c.loaded)) return false;
    var movable = 0;
    for (final capsule in current.capsules) {
      if (!capsule.loaded) movable += capsule.characters.length;
    }
    return movable >= 2;
  }

  /// Reshuffle the opening deal. Tube fill heights stay the same.
  ///
  /// The timer keeps running. Shuffle does not spend the level's one undo.
  /// Returns false when the board stays unchanged.
  bool shuffleBoard() {
    final current = _state;
    if (current == null || !canShuffle) return false;

    final next = BoardShuffle(
      maxStates: _generator.solverMaxStatesForTest(current.level),
    ).shuffle(current);
    if (next == null) return false;

    _queuedTap = null;
    _state = next.copyWith(undoAvailable: current.undoAvailable);
    notifyListeners();
    return true;
  }

  void tapCapsule(int index) {
    unawaited(noteUserGesture());
    final current = _state;
    if (current == null || !current.isPlaying) return;
    // Last cargo already committed — board is clearing; ignore pours.
    // (Rocket still waits for haul + [rocketLaunchDelay] before isWon.)
    if (_pendingWin) return;

    // Jump arc briefly locks pours, but celebrate / crane haul do **not**.
    // While locked, still allow select / deselect so play stays responsive;
    // pours are queued and flush when the jump ends.
    if (isBoardLocked) {
      if (_trySelectDuringLock(current, index)) return;
      _queuedTap = index;
      return;
    }

    _handleTap(current, index);
  }

  /// Selection-only updates while a jump arc is playing (no board mutation).
  bool _trySelectDuringLock(GameState current, int index) {
    if (index < 0 || index >= current.capsules.length) return false;
    final capsule = current.capsules[index];
    if (capsule.loaded || capsule.isComplete) return false;

    if (current.selectedIndex == null) {
      if (capsule.isEmpty) return false;
      unawaited(_sfx.playChoice());
      _applyState(current.copyWith(selectedIndex: index));
      return true;
    }
    if (current.selectedIndex == index) {
      _applyState(current.copyWith(clearSelection: true));
      return true;
    }
    return false;
  }

  void _handleTap(GameState current, int index) {
    if (index < 0 || index >= current.capsules.length) return;
    final capsule = current.capsules[index];
    if (capsule.loaded || capsule.isComplete) return;

    if (current.selectedIndex == null) {
      if (capsule.isEmpty) return;
      unawaited(_sfx.playChoice());
      _applyState(current.copyWith(selectedIndex: index));
      return;
    }

    if (current.selectedIndex == index) {
      _applyState(current.copyWith(clearSelection: true));
      return;
    }

    final from = current.selectedIndex!;
    final count = _engine.pourCount(current.capsules, from, index);
    if (count > 0) {
      final type = current.capsules[from].top!;
      final targetWasEmpty = current.capsules[index].isEmpty;
      _undoSnapshot = UndoSnapshot.fromState(current);
      final next = _engine.applyMove(
        current,
        Move(from, index, count: count),
      );
      if (next == null) {
        _applyState(current.copyWith(clearSelection: true));
        return;
      }
      // Play as soon as the pour seals the tube — not after the jump arc.
      // Same-type attach is the incomplete stack; sealing keeps collect-success.
      if (next.capsules[index].isComplete) {
        unawaited(_sfx.playCollectSuccess());
      } else if (!targetWasEmpty) {
        unawaited(_sfx.playCollectAttach());
      }
      // Immediate board apply + group jump lock (duration scales with count).
      _jump = CharacterJump(
        from: from,
        to: index,
        type: type,
        count: count,
      );
      _state = next;
      notifyListeners();
      return;
    }

    // Whole run does not fit (or type mismatch): keep selection, short reject.
    _pulseReject(index);
  }

  void _pulseReject(int index) {
    unawaited(_sfx.playCollectFail());
    _rejectTimer?.cancel();
    _rejectTargetIndex = index;
    _rejectPulse++;
    notifyListeners();
    _rejectTimer = Timer(const Duration(milliseconds: 320), () {
      if (_rejectTargetIndex == index) {
        _rejectTargetIndex = null;
        notifyListeners();
      }
    });
  }

  /// UI: jump arc finished.
  void completeCharacterJump() {
    if (_jump == null) return;
    final landTo = _jump!.to;
    final after = _state;
    _jump = null;
    _pulseLand(landTo);
    if (after != null) {
      _enqueueLoadFxFrom(after);
    }
    _flushQueuedTap();
    notifyListeners();
  }

  void _pulseLand(int index) {
    _landTimer?.cancel();
    _landTargetIndex = index;
    _landPulse++;
    // Visual-only; does not lock input. Clear after the jiggle ends.
    _landTimer = Timer(CharacterLandTiming.duration, () {
      if (_landTargetIndex == index) {
        _landTargetIndex = null;
        notifyListeners();
      }
    });
  }

  /// Celebrate hold finished → start crane haul.
  ///
  /// Prefer the controller timer from [_scheduleCelebrateHaul]; the GameScreen
  /// used to schedule this from `build`, which could miss rebuilds / leave the
  /// board on smile for the whole pickup.
  ///
  /// Board load is **not** committed yet — the completed capsule stays on the
  /// board until [markLoadFxGrabbed] so there is no empty-frame flicker
  /// between haul start and the claw closing.
  void beginLoadFxHaul() {
    _celebrateHaulTimer?.cancel();
    _celebrateHaulTimer = null;
    final fx = _loadFx;
    final current = _state;
    if (fx == null || fx.phase != CapsuleLoadPhase.celebrate) return;
    if (current == null) return;

    fx.phase = CapsuleLoadPhase.hauling;
    unawaited(_sfx.playCraneMovement());
    notifyListeners();
  }

  /// Claw closed on the capsule — hide board copy and commit rocket load.
  void markLoadFxGrabbed() {
    final fx = _loadFx;
    final current = _state;
    if (fx == null || fx.grabbed) return;
    fx.grabbed = true;
    if (current != null) {
      _commitLoadForFx(fx, current);
    }
    notifyListeners();
  }

  /// Crane opens at the rocket — visual only (board already committed).
  void commitLoadFxRelease() {
    final fx = _loadFx;
    if (fx == null || fx.released) return;
    fx.released = true;
    notifyListeners();
  }

  /// Crane retract finished — next queued capsule or finalize win.
  void completeLoadFx() {
    if (_loadFx == null) return;
    _loadFx = null;
    _startNextLoadFx();
    if (_loadFx == null) {
      _finalizePendingWinIfReady();
      _flushQueuedTap();
    }
    notifyListeners();
  }

  void undo() {
    final current = _state;
    final snap = _undoSnapshot;
    if (current == null) return;
    // Allow undo after a dead-end; not after a win/timeout or pending clear.
    if (current.isWon ||
        current.outcome == LevelOutcome.failedTimeout ||
        _pendingWin) {
      return;
    }
    if (isBoardLocked) return;
    if (!current.undoAvailable || snap == null) return;

    // Abort in-flight / queued hauls — board snapshot is authoritative.
    _cancelWinPresentation();
    _celebrateHaulTimer?.cancel();
    _celebrateHaulTimer = null;
    _loadFx = null;
    _loadFxQueue.clear();
    _pendingWin = false;

    _state = current.copyWith(
      capsules: snap.capsules.map((c) => c.copyWith()).toList(),
      loadedCount: snap.loadedCount,
      undoAvailable: false,
      clearLastMove: true,
      clearSelection: true,
      outcome: LevelOutcome.playing,
    );
    _undoSnapshot = null;
    if (_timer == null || !(_timer?.isActive ?? false)) {
      _startTimer();
    }
    notifyListeners();
  }

  Future<void> onLevelCleared() async {
    final cleared = _state;
    final level = cleared?.level ?? 1;
    final unlock = (level + 1).clamp(1, LevelConfig.totalLevels);
    await _progress.unlockThrough(unlock);
    if (cleared != null) {
      await _progress.mergeBestSeconds({level: cleared.elapsedSeconds});
    }
    await reloadProgress();
    onProgressSaved?.call();
  }

  void disposeController() {
    _timer?.cancel();
    _rejectTimer?.cancel();
    _landTimer?.cancel();
    _celebrateHaulTimer?.cancel();
    _celebrateHaulTimer = null;
    _cancelWinPresentation();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rejectTimer?.cancel();
    _landTimer?.cancel();
    _celebrateHaulTimer?.cancel();
    _celebrateHaulTimer = null;
    _cancelWinPresentation();
    unawaited(_sfx.dispose());
    super.dispose();
  }

  void _enqueueLoadFxFrom(GameState state) {
    for (final i in _engine.pendingLoadIndices(state)) {
      if (_loadFx?.index == i) continue;
      if (_loadFxQueue.any((fx) => fx.index == i)) continue;
      if (i >= state.capsules.length || !state.capsules[i].isComplete) {
        continue;
      }
      _loadFxQueue.add(
        CapsuleLoadFx(
          index: i,
          capsule: state.capsules[i].copyWith(),
        ),
      );
    }
    _startNextLoadFx();
  }

  void _startNextLoadFx() {
    if (_loadFx != null) return;
    if (_loadFxQueue.isEmpty) return;

    final next = _loadFxQueue.removeAt(0);
    final current = _state;
    // If undo / race cleared the complete before haul, skip.
    if (current == null ||
        next.index >= current.capsules.length ||
        (!current.capsules[next.index].isComplete && !next.committed)) {
      // Still allow hauling if already committed (shouldn't be in queue).
      if (!next.committed) {
        _startNextLoadFx();
        return;
      }
    }

    _loadFx = next;
    _scheduleCelebrateHaul();
  }

  void _scheduleCelebrateHaul() {
    _celebrateHaulTimer?.cancel();
    final fx = _loadFx;
    if (fx == null || fx.phase != CapsuleLoadPhase.celebrate) return;
    _celebrateHaulTimer = Timer(CapsuleLoadFxTiming.celebrate, () {
      _celebrateHaulTimer = null;
      if (!identical(_loadFx, fx)) return;
      beginLoadFxHaul();
    });
  }

  void _commitLoadForFx(CapsuleLoadFx fx, GameState current) {
    if (fx.committed) return;
    if (fx.index < 0 || fx.index >= current.capsules.length) {
      fx.committed = true;
      return;
    }
    if (!current.capsules[fx.index].isComplete) {
      // Already loaded somehow — treat as committed.
      fx.committed = true;
      return;
    }

    final next = _engine.loadCapsule(current, fx.index);
    fx.committed = true;
    if (next.isWon) {
      _pendingWin = true;
      _state = next.copyWith(outcome: LevelOutcome.playing);
    } else {
      _state = next;
    }
  }

  void _cancelWinPresentation() {
    _winPresentationTimer?.cancel();
    _winPresentationTimer = null;
  }

  /// After the last haul retracts, wait [rocketLaunchDelay] then mark won
  /// (rocket fly-off + clear dialog). Does not start the rocket during haul.
  void _finalizePendingWinIfReady() {
    if (!_pendingWin) return;
    if (_loadFx != null || _loadFxQueue.isNotEmpty) return;
    if (_winPresentationTimer != null) return;

    _winPresentationTimer = Timer(rocketLaunchDelay, () {
      _winPresentationTimer = null;
      if (!_pendingWin) return;
      if (_loadFx != null || _loadFxQueue.isNotEmpty) return;
      final current = _state;
      if (current == null) return;
      _pendingWin = false;
      _state = current.copyWith(outcome: LevelOutcome.won);
      _timer?.cancel();
      unawaited(onLevelCleared());
      notifyListeners();
    });
  }

  void _flushQueuedTap() {
    final queued = _queuedTap;
    _queuedTap = null;
    final current = _state;
    if (queued != null &&
        current != null &&
        current.isPlaying &&
        !_pendingWin &&
        !isBoardLocked) {
      _handleTap(current, queued);
    }
  }

  void _resetFx() {
    _jump = null;
    _loadFx = null;
    _loadFxQueue.clear();
    _queuedTap = null;
    _rejectTimer?.cancel();
    _rejectTargetIndex = null;
    _landTimer?.cancel();
    _landTargetIndex = null;
    _celebrateHaulTimer?.cancel();
    _celebrateHaulTimer = null;
    _cancelWinPresentation();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = _state;
      if (current == null) {
        _timer?.cancel();
        return;
      }
      // After all capsules are logically loaded, freeze the clock so the last
      // haul FX can finish without an unfair timeout.
      if (_pendingWin) return;
      if (!current.isPlaying) {
        _timer?.cancel();
        return;
      }
      // Timer keeps ticking during jump / celebrate / crane haul.
      _applyState(_engine.tickTimer(current));
    });
  }

  void _applyState(GameState next) {
    _state = next;
    if (!next.isPlaying) {
      _timer?.cancel();
      if (next.isWon) {
        unawaited(onLevelCleared());
      } else {
        _resetFx();
        _pendingWin = false;
      }
    }
    notifyListeners();
  }

  /// Test helper: advance celebrate → haul without UI timers.
  @visibleForTesting
  void debugBeginHaul() => beginLoadFxHaul();
}
