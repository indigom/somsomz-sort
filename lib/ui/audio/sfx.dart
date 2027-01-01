import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Game audio: looping BGM plus short cues.
///
/// Missing files and browser autoplay blocks fail silently. Web playback
/// starts only after [unlockFromUserGesture].
class Sfx {
  Sfx({
    AudioPlayer? bgmPlayer,
    List<AudioPlayer>? sfxPlayers,
    bool createPlayer = true,
  })  : _bgmPlayer = bgmPlayer,
        _sfxPlayers = sfxPlayers,
        _createPlayer = createPlayer;

  /// Test / headless helper that never touches the audio plugin.
  factory Sfx.silent() => Sfx(createPlayer: false);

  static const bgmAsset = 'audio/bgm_loop.mp3';
  static const choiceAsset = 'audio/choice.mp3';
  static const collectFailAsset = 'audio/collect_fail.mp3';
  static const collectSuccessAsset = 'audio/collect_success.mp3';
  static const collectAttachAsset = 'audio/collect_attach.mp3';
  static const craneMovementAsset = 'audio/crane_movement.mp3';
  static const missionFailedAsset = 'audio/mission_failed.mp3';
  static const missionSuccessAsset = 'audio/mission_success.mp3';

  static const bgmVolume = 0.34;
  static const sfxVolume = 1.0;

  AudioPlayer? _bgmPlayer;
  List<AudioPlayer>? _sfxPlayers;
  final bool _createPlayer;
  int _sfxCursor = 0;
  bool _unlocked = false;
  bool _bgmStarted = false;
  bool soundEnabled = true;

  /// Cues requested while this helper is silent. Used by tests.
  final List<String> played = <String>[];

  AudioPlayer? _ensureBgm() {
    if (_bgmPlayer != null) return _bgmPlayer;
    if (!_createPlayer) return null;
    try {
      _bgmPlayer = AudioPlayer();
    } catch (_) {
      return null;
    }
    return _bgmPlayer;
  }

  List<AudioPlayer> _ensureSfxPlayers() {
    final existing = _sfxPlayers;
    if (existing != null) return existing;
    if (!_createPlayer) return const <AudioPlayer>[];
    try {
      _sfxPlayers = [AudioPlayer(), AudioPlayer()];
    } catch (_) {
      _sfxPlayers = <AudioPlayer>[];
    }
    return _sfxPlayers!;
  }

  /// First user gesture unlocks web audio and starts the looping BGM.
  Future<void> unlockFromUserGesture() async {
    _unlocked = true;
    await _syncBgm();
  }

  Future<void> setSoundEnabled(bool enabled) async {
    soundEnabled = enabled;
    if (!enabled) {
      await _stopBgm();
      await _stopSfx();
      return;
    }
    await _syncBgm();
  }

  Future<void> playChoice() => _playCue('choice', choiceAsset);

  Future<void> playCollectFail() => _playCue('collect-fail', collectFailAsset);

  Future<void> playCollectSuccess() =>
      _playCue('collect-success', collectSuccessAsset);

  Future<void> playCollectAttach() =>
      _playCue('collect-attach', collectAttachAsset);

  Future<void> playCraneMovement() =>
      _playCue('crane-movement', craneMovementAsset);

  Future<void> playMissionFailed() =>
      _playCue('mission-failed', missionFailedAsset);

  Future<void> playMissionSuccess() =>
      _playCue('mission-success', missionSuccessAsset);

  Future<void> _playCue(String name, String asset) async {
    if (!soundEnabled) return;
    if (!_unlocked) {
      if (kIsWeb) return;
      _unlocked = true;
    }
    played.add(name);
    final players = _ensureSfxPlayers();
    if (players.isEmpty) return;
    final player = players[_sfxCursor % players.length];
    _sfxCursor++;
    try {
      await player.stop();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(sfxVolume);
      await player.play(AssetSource(asset));
    } catch (_) {}
  }

  Future<void> _syncBgm() async {
    if (!soundEnabled || !_unlocked || _bgmStarted) return;
    _bgmStarted = true;
    played.add('bgm');
    final player = _ensureBgm();
    if (player == null) return;
    try {
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(bgmVolume);
      await player.play(AssetSource(bgmAsset));
    } catch (_) {
      _bgmStarted = false;
    }
  }

  Future<void> _stopBgm() async {
    _bgmStarted = false;
    final player = _bgmPlayer;
    if (player == null) return;
    try {
      await player.pause();
    } catch (_) {}
  }

  Future<void> _stopSfx() async {
    final players = _sfxPlayers;
    if (players == null) return;
    for (final player in players) {
      try {
        await player.stop();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    final bgm = _bgmPlayer;
    final players = _sfxPlayers;
    _bgmPlayer = null;
    _sfxPlayers = null;
    if (bgm != null) {
      try {
        await bgm.dispose();
      } catch (_) {}
    }
    if (players == null) return;
    for (final player in players) {
      try {
        await player.dispose();
      } catch (_) {}
    }
  }
}
