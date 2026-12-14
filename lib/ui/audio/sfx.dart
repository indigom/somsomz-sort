import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Lightweight SFX helper. Missing files / autoplay blocks fail silently.
class Sfx {
  Sfx({AudioPlayer? player, bool createPlayer = true})
      : _player = player,
        _createPlayer = createPlayer;

  /// Test / headless helper that never touches the audio plugin.
  factory Sfx.silent() => Sfx(createPlayer: false);

  AudioPlayer? _player;
  final bool _createPlayer;
  bool _unlocked = false;
  bool soundEnabled = true;

  /// Primary path (mp3). Fallbacks tried if load fails.
  /// [AssetSource] paths are relative to the Flutter `assets/` folder.
  static const primaryAsset = 'audio/woohoo.mp3';
  static const fallbackAssets = <String>[
    'audio/woohoo.ogg',
    'audio/woohoo.wav',
  ];

  /// Full pubspec asset paths (for docs / drop-in reference).
  static const primaryPubspecPath = 'assets/audio/woohoo.mp3';

  AudioPlayer? _ensurePlayer() {
    if (_player != null) return _player;
    if (!_createPlayer) return null;
    try {
      _player = AudioPlayer();
    } catch (_) {
      return null;
    }
    return _player;
  }

  /// Call from the first user gesture so web autoplay policy allows later plays.
  Future<void> unlockFromUserGesture() async {
    _unlocked = true;
    final player = _ensurePlayer();
    if (player == null) return;
    try {
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(0);
      await player.play(AssetSource(primaryAsset));
      await player.stop();
      await player.setVolume(1);
    } catch (_) {
      for (final path in fallbackAssets) {
        try {
          await player.setVolume(0);
          await player.play(AssetSource(path));
          await player.stop();
          await player.setVolume(1);
          break;
        } catch (_) {}
      }
    }
  }

  Future<void> playWoohoo() async {
    if (!soundEnabled) return;
    final player = _ensurePlayer();
    if (player == null) return;
    if (!_unlocked) {
      // Web: skip until unlocked; other platforms may still work.
      if (kIsWeb) return;
      _unlocked = true;
    }
    try {
      await player.stop();
      await player.play(AssetSource(primaryAsset));
    } catch (_) {
      for (final path in fallbackAssets) {
        try {
          await player.stop();
          await player.play(AssetSource(path));
          return;
        } catch (_) {}
      }
    }
  }

  Future<void> dispose() async {
    final player = _player;
    if (player == null) return;
    try {
      await player.dispose();
    } catch (_) {}
  }
}
