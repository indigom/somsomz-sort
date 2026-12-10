import 'dart:async';

import 'package:flutter/foundation.dart';

import '../game/fx/capsule_load_fx.dart';
import '../game/level_config.dart';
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

  /// Snapshot at celebrate start (board slot may clear on release).
  final Capsule capsule;

  CapsuleLoadPhase phase = CapsuleLoadPhase.celebrate;
  bool grabbed = false;
  bool released = false;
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

  GameState? _state;
  UndoSnapshot? _undoSnapshot;
  Timer? _timer;
  int _maxUnlocked = 1;
  bool _loaded = false;
  CharacterJump? _jump;
  int? _queuedTap;
  CapsuleLoadFx? _loadFx;
  final List<int> _loadFxQueue = [];
  bool _soundEnabled = true;
  int? _rejectTargetIndex;
  int _rejectPulse = 0;
  Timer? _rejectTimer;

  GameState? get state => _state;
  int get maxUnlockedLevel => _maxUnlocked;
  bool get isReady => _loaded;
  LevelGenerator get generator => _generator;
  GameEngine get engine => _engine;
  Sfx get sfx => _sfx;
  bool get soundEnabled => _soundEnabled;

  /// Capsule that briefly flashes when an illegal pour target is tapped.
  int? get rejectTargetIndex => _rejectTargetIndex;

  /// Monotonic pulse so UI can re-trigger reject animation.
  int get rejectPulse => _rejectPulse;

  @visibleForTesting
  bool get debugHasUndoSnapshot => _undoSnapshot != null;

  @visibleForTesting
  List<Capsule>? get debugUndoCapsules =>
      _undoSnapshot?.capsules.map((c) => c.copyWith()).toList();

  CharacterJump? get characterJump => _jump;
  bool get isJumpAnimating => _jump != null;

  CapsuleLoadFx? get loadFx => _loadFx;
  bool get isLoadFxAnimating => _loadFx != null;
  bool get isCraneHauling =>
      _loadFx != null && _loadFx!.phase == CapsuleLoadPhase.hauling;

  bool get isBoardLocked => isJumpAnimating || isLoadFxAnimating;

  Future<void> init() async {
    _maxUnlocked = await _progress.loadMaxUnlocked();
    _soundEnabled = await _progress.loadSoundEnabled();
    _sfx.soundEnabled = _soundEnabled;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setSoundEnabled(bool enabled) async {
    _soundEnabled = enabled;
    _sfx.soundEnabled = enabled;
    await _progress.setSoundEnabled(enabled);
    notifyListeners();
  }

  Future<void> toggleSound() => setSoundEnabled(!_soundEnabled);

  /// First user gesture — unlocks web audio.
  Future<void> noteUserGesture() => _sfx.unlockFromUserGesture();

  void startLevel(int level) {
    _timer?.cancel();
    _resetFx();
    _state = _generator.generate(level);
    _undoSnapshot = null;
    _startTimer();
    notifyListeners();
  }

  @visibleForTesting
  void debugLoadState(GameState state) {
    _timer?.cancel();
    _resetFx();
    _state = state;
    _undoSnapshot = null;
    notifyListeners();
  }

  void restartLevel() {
    final level = _state?.level ?? 1;
    startLevel(level);
  }

  void tapCapsule(int index) {
    unawaited(noteUserGesture());
    final current = _state;
    if (current == null || !current.isPlaying) return;

    if (isBoardLocked) {
      _queuedTap = index;
      return;
    }

    _handleTap(current, index);
  }

  void _handleTap(GameState current, int index) {
    if (index < 0 || index >= current.capsules.length) return;
    final capsule = current.capsules[index];
    if (capsule.loaded || capsule.isComplete) return;

    if (current.selectedIndex == null) {
      if (capsule.isEmpty) return;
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
      _undoSnapshot = UndoSnapshot.fromState(current);
      final next = _engine.applyMove(
        current,
        Move(from, index, count: count),
      );
      if (next == null) {
        _applyState(current.copyWith(clearSelection: true));
        return;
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
    final after = _state;
    _jump = null;
    if (after != null) {
      _enqueueLoadFxFrom(after);
    }
    if (_loadFx == null && _loadFxQueue.isEmpty) {
      _flushQueuedTap();
    } else {
      notifyListeners();
    }
  }

  /// UI: celebrate hold finished → start crane haul.
  void beginLoadFxHaul() {
    final fx = _loadFx;
    if (fx == null || fx.phase != CapsuleLoadPhase.celebrate) return;
    fx.phase = CapsuleLoadPhase.hauling;
    notifyListeners();
  }

  void markLoadFxGrabbed() {
    final fx = _loadFx;
    if (fx == null || fx.grabbed) return;
    fx.grabbed = true;
    notifyListeners();
  }

  /// Crane opens at the rocket — commit load into game state.
  void commitLoadFxRelease() {
    final fx = _loadFx;
    final current = _state;
    if (fx == null || fx.released || current == null) return;
    fx.released = true;
    final next = _engine.loadCapsule(current, fx.index);
    _applyState(next);
  }

  /// Crane retract finished — next queued capsule or unlock input.
  void completeLoadFx() {
    if (_loadFx == null) return;
    _loadFx = null;
    _startNextLoadFx();
    if (_loadFx == null) {
      _flushQueuedTap();
    } else {
      notifyListeners();
    }
  }

  void undo() {
    final current = _state;
    final snap = _undoSnapshot;
    if (current == null) return;
    // Allow undo after a dead-end (primary recovery); not after a win/timeout.
    if (current.isWon || current.outcome == LevelOutcome.failedTimeout) {
      return;
    }
    if (isBoardLocked) return;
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
    // Dead-end may have cancelled the timer via _applyState — resume if needed.
    if (_timer == null || !(_timer?.isActive ?? false)) {
      _startTimer();
    }
    notifyListeners();
  }

  Future<void> onLevelCleared() async {
    final level = _state?.level ?? 1;
    final unlock = (level + 1).clamp(1, LevelConfig.totalLevels);
    await _progress.unlockThrough(unlock);
    _maxUnlocked = await _progress.loadMaxUnlocked();
    notifyListeners();
  }

  void disposeController() {
    _timer?.cancel();
    _rejectTimer?.cancel();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _rejectTimer?.cancel();
    unawaited(_sfx.dispose());
    super.dispose();
  }

  void _enqueueLoadFxFrom(GameState state) {
    for (final i in _engine.pendingLoadIndices(state)) {
      if (_loadFx?.index == i) continue;
      if (_loadFxQueue.contains(i)) continue;
      _loadFxQueue.add(i);
    }
    _startNextLoadFx();
  }

  void _startNextLoadFx() {
    if (_loadFx != null) return;
    if (_jump != null) return;
    if (_loadFxQueue.isEmpty) return;

    final index = _loadFxQueue.removeAt(0);
    final current = _state;
    if (current == null ||
        index >= current.capsules.length ||
        !current.capsules[index].isComplete) {
      _startNextLoadFx();
      return;
    }

    _loadFx = CapsuleLoadFx(
      index: index,
      capsule: current.capsules[index].copyWith(),
    );
    unawaited(_sfx.playWoohoo());
    notifyListeners();
  }

  void _flushQueuedTap() {
    final queued = _queuedTap;
    _queuedTap = null;
    final current = _state;
    if (queued != null && current != null && current.isPlaying) {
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
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = _state;
      if (current == null || !current.isPlaying) {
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
      // On win, keep the in-flight haul/jump so the last drop can finish.
      // On lose, abort FX immediately.
      if (next.isWon) {
        unawaited(onLevelCleared());
      } else {
        _resetFx();
      }
    }
    notifyListeners();
  }

  /// Test helper: advance celebrate → haul without UI timers.
  @visibleForTesting
  void debugBeginHaul() => beginLoadFxHaul();
}
