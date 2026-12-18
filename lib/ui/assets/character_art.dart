import 'package:flutter/material.dart';

import '../../game/models/character_type.dart';

/// Visual mapping for characters (idle + smile + surprise raster art).
///
/// Hat-art mapping (source `char{N}-{idle,smile}.png`, stronger-color v2):
/// - aqua ← char2 mint-teal hat
/// - coral ← char6 strawberry-pink hat
/// - lime ← char5 strawberry-beige hat (green leaf accents)
/// - violet ← char8 lavender hat
/// - amber ← char4 orange-ear hat
/// - sky ← char7 white/black spotted hat
/// - rose ← char3 pink hat
/// - mint ← char1 leopard-beige hat
///
/// Surprise faces (`*_surprise.png`) show on the liftable top-run while a
/// capsule is selected; idle returns on deselect / after drop. Completed
/// capsules keep smile faces (`*_smile.png`) through celebrate and crane haul.
///
/// [primary]/[secondary] track hat colors so glow/markers stay distinguishable.
///
/// Bump [rasterArtRevision] whenever bundled PNG bytes change so web builds
/// mint a new AssetManifest / service-worker hash and drop stale faces.
class CharacterArt {
  /// Raster pack revision (v7 = remapped surprise art from 놀람.zip).
  static const int rasterArtRevision = 7;
  const CharacterArt({
    required this.emoji,
    required this.primary,
    required this.secondary,
    required this.labelKo,
    this.assetPath,
    this.smileEmoji = '😄',
    this.smileAssetPath,
    this.surpriseEmoji = '😲',
    this.surpriseAssetPath,
  });

  final String emoji;
  final Color primary;
  final Color secondary;
  final String labelKo;

  /// Idle art, e.g. `assets/characters/aqua.png`.
  final String? assetPath;

  /// Placeholder smile glyph when [smileAssetPath] is null.
  final String smileEmoji;

  /// Smiling face art, e.g. `assets/characters/aqua_smile.png`.
  final String? smileAssetPath;

  /// Placeholder surprise glyph when [surpriseAssetPath] is null.
  final String surpriseEmoji;

  /// Shocked face while selected, e.g. `assets/characters/aqua_surprise.png`.
  final String? surpriseAssetPath;

  bool get hasRasterArt =>
      assetPath != null || smileAssetPath != null || surpriseAssetPath != null;

  static const Map<CharacterType, CharacterArt> catalog = {
    CharacterType.aqua: CharacterArt(
      emoji: '👽',
      smileEmoji: '😁',
      // Mint-teal sherpa hat (char2).
      primary: Color(0xFF5EBEB2),
      secondary: Color(0xFF2A9B8F),
      labelKo: '아쿠아',
      assetPath: 'assets/characters/aqua.png',
      smileAssetPath: 'assets/characters/aqua_smile.png',
      surpriseAssetPath: 'assets/characters/aqua_surprise.png',
    ),
    CharacterType.coral: CharacterArt(
      emoji: '🚀',
      smileEmoji: '😆',
      // Strawberry-pink hat (char6).
      primary: Color(0xFFFF7A8A),
      secondary: Color(0xFFE85D6C),
      labelKo: '코랄',
      assetPath: 'assets/characters/coral.png',
      smileAssetPath: 'assets/characters/coral_smile.png',
      surpriseAssetPath: 'assets/characters/coral_surprise.png',
    ),
    CharacterType.lime: CharacterArt(
      emoji: '🛸',
      smileEmoji: '😄',
      // Strawberry-beige hat + green leaf accents (char5).
      primary: Color(0xFFE8C4A0),
      secondary: Color(0xFF7CB518),
      labelKo: '라임',
      assetPath: 'assets/characters/lime.png',
      smileAssetPath: 'assets/characters/lime_smile.png',
      surpriseAssetPath: 'assets/characters/lime_surprise.png',
    ),
    CharacterType.violet: CharacterArt(
      emoji: '👾',
      smileEmoji: '🤩',
      // Lavender hat (char8).
      primary: Color(0xFFB89AD9),
      secondary: Color(0xFF8B6BB8),
      labelKo: '바이올렛',
      assetPath: 'assets/characters/violet.png',
      smileAssetPath: 'assets/characters/violet_smile.png',
      surpriseAssetPath: 'assets/characters/violet_surprise.png',
    ),
    CharacterType.amber: CharacterArt(
      emoji: '⭐',
      smileEmoji: '😊',
      // Orange-ear hat (char4).
      primary: Color(0xFFFF9F1C),
      secondary: Color(0xFFF77F00),
      labelKo: '앰버',
      assetPath: 'assets/characters/amber.png',
      smileAssetPath: 'assets/characters/amber_smile.png',
      surpriseAssetPath: 'assets/characters/amber_surprise.png',
    ),
    CharacterType.sky: CharacterArt(
      emoji: '🌙',
      smileEmoji: '😃',
      // White/black spotted hat (char7) — cream + ink markers.
      primary: Color(0xFFE8E4E0),
      secondary: Color(0xFF4A4543),
      labelKo: '스카이',
      assetPath: 'assets/characters/sky.png',
      smileAssetPath: 'assets/characters/sky_smile.png',
      surpriseAssetPath: 'assets/characters/sky_surprise.png',
    ),
    CharacterType.rose: CharacterArt(
      emoji: '🪐',
      smileEmoji: '🥰',
      // Pink hat (char3).
      primary: Color(0xFFFF6B9D),
      secondary: Color(0xFFE0407A),
      labelKo: '로즈',
      assetPath: 'assets/characters/rose.png',
      smileAssetPath: 'assets/characters/rose_smile.png',
      surpriseAssetPath: 'assets/characters/rose_surprise.png',
    ),
    CharacterType.mint: CharacterArt(
      emoji: '☄️',
      smileEmoji: '😺',
      // Leopard-beige hat (char1) — warm tan markers.
      primary: Color(0xFFD4A574),
      secondary: Color(0xFFA67C52),
      labelKo: '민트',
      assetPath: 'assets/characters/mint.png',
      smileAssetPath: 'assets/characters/mint_smile.png',
      surpriseAssetPath: 'assets/characters/mint_surprise.png',
    ),
  };

  /// All idle + smile + surprise asset paths (for startup precache).
  static List<String> get allAssetPaths {
    final out = <String>[];
    for (final art in catalog.values) {
      if (art.assetPath != null) out.add(art.assetPath!);
      if (art.smileAssetPath != null) out.add(art.smileAssetPath!);
      if (art.surpriseAssetPath != null) out.add(art.surpriseAssetPath!);
    }
    return out;
  }

  /// Suggested on-disk names (matches bundled raster layout).
  static String suggestedIdlePath(CharacterType type) =>
      'assets/characters/${type.name}.png';

  static String suggestedSmilePath(CharacterType type) =>
      'assets/characters/${type.name}_smile.png';

  static String suggestedSurprisePath(CharacterType type) =>
      'assets/characters/${type.name}_surprise.png';

  static CharacterArt of(CharacterType type) => catalog[type]!;
}
