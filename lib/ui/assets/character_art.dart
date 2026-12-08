import 'package:flutter/material.dart';

import '../../game/models/character_type.dart';

/// Placeholder visual mapping for characters.
///
/// To drop in real art later:
/// 1. Add images under `assets/characters/` (e.g. `aqua.png`, `aqua_smile.png`)
///    and declare `assets/characters/` in `pubspec.yaml`.
/// 2. Set [assetPath] / [smileAssetPath] (see expected paths below).
class CharacterArt {
  const CharacterArt({
    required this.emoji,
    required this.primary,
    required this.secondary,
    required this.labelKo,
    this.assetPath,
    this.smileEmoji = '😄',
    this.smileAssetPath,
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

  static const Map<CharacterType, CharacterArt> catalog = {
    CharacterType.aqua: CharacterArt(
      emoji: '👽',
      smileEmoji: '😁',
      primary: Color(0xFF2EC4B6),
      secondary: Color(0xFF1B9AAA),
      labelKo: '아쿠아',
    ),
    CharacterType.coral: CharacterArt(
      emoji: '🚀',
      smileEmoji: '😆',
      primary: Color(0xFFFF6B6B),
      secondary: Color(0xFFE85D4C),
      labelKo: '코랄',
    ),
    CharacterType.lime: CharacterArt(
      emoji: '🛸',
      smileEmoji: '😄',
      primary: Color(0xFF8AC926),
      secondary: Color(0xFF6A9B1D),
      labelKo: '라임',
    ),
    CharacterType.violet: CharacterArt(
      emoji: '👾',
      smileEmoji: '🤩',
      primary: Color(0xFF9B5DE5),
      secondary: Color(0xFF7B2CBF),
      labelKo: '바이올렛',
    ),
    CharacterType.amber: CharacterArt(
      emoji: '⭐',
      smileEmoji: '😊',
      primary: Color(0xFFFFB703),
      secondary: Color(0xFFFB8500),
      labelKo: '앰버',
    ),
    CharacterType.sky: CharacterArt(
      emoji: '🌙',
      smileEmoji: '😃',
      primary: Color(0xFF4CC9F0),
      secondary: Color(0xFF4361EE),
      labelKo: '스카이',
    ),
    CharacterType.rose: CharacterArt(
      emoji: '🪐',
      smileEmoji: '🥰',
      primary: Color(0xFFF72585),
      secondary: Color(0xFFB5179E),
      labelKo: '로즈',
    ),
    CharacterType.mint: CharacterArt(
      emoji: '☄️',
      smileEmoji: '😺',
      primary: Color(0xFF80ED99),
      secondary: Color(0xFF57CC99),
      labelKo: '민트',
    ),
  };

  /// Suggested on-disk names once art is ready (not loaded until paths are set).
  static String suggestedIdlePath(CharacterType type) =>
      'assets/characters/${type.name}.png';

  static String suggestedSmilePath(CharacterType type) =>
      'assets/characters/${type.name}_smile.png';

  static CharacterArt of(CharacterType type) => catalog[type]!;
}
