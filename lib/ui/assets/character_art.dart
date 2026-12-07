import 'package:flutter/material.dart';

import '../../game/models/character_type.dart';

/// Placeholder visual mapping for characters.
///
/// To drop in real art later:
/// 1. Add images under `assets/characters/` (e.g. `aqua.png`) and declare them
///    in `pubspec.yaml`.
/// 2. Set optional [assetPath] here (or replace [emoji] rendering in
///    `CharacterWidget` with `Image.asset(art.assetPath!)`).
/// Background art can similarly replace the gradient scaffolds via a single
/// mapping in theme / screen decoration — keep gameplay widgets free of paths.
class CharacterArt {
  const CharacterArt({
    required this.emoji,
    required this.primary,
    required this.secondary,
    required this.labelKo,
    this.assetPath,
  });

  final String emoji;
  final Color primary;
  final Color secondary;
  final String labelKo;

  /// Optional real-art path; null means use placeholder emoji/colors.
  final String? assetPath;

  static const Map<CharacterType, CharacterArt> catalog = {
    CharacterType.aqua: CharacterArt(
      emoji: '👽',
      primary: Color(0xFF2EC4B6),
      secondary: Color(0xFF1B9AAA),
      labelKo: '아쿠아',
    ),
    CharacterType.coral: CharacterArt(
      emoji: '🚀',
      primary: Color(0xFFFF6B6B),
      secondary: Color(0xFFE85D4C),
      labelKo: '코랄',
    ),
    CharacterType.lime: CharacterArt(
      emoji: '🛸',
      primary: Color(0xFF8AC926),
      secondary: Color(0xFF6A9B1D),
      labelKo: '라임',
    ),
    CharacterType.violet: CharacterArt(
      emoji: '👾',
      primary: Color(0xFF9B5DE5),
      secondary: Color(0xFF7B2CBF),
      labelKo: '바이올렛',
    ),
    CharacterType.amber: CharacterArt(
      emoji: '⭐',
      primary: Color(0xFFFFB703),
      secondary: Color(0xFFFB8500),
      labelKo: '앰버',
    ),
    CharacterType.sky: CharacterArt(
      emoji: '🌙',
      primary: Color(0xFF4CC9F0),
      secondary: Color(0xFF4361EE),
      labelKo: '스카이',
    ),
    CharacterType.rose: CharacterArt(
      emoji: '🪐',
      primary: Color(0xFFF72585),
      secondary: Color(0xFFB5179E),
      labelKo: '로즈',
    ),
    CharacterType.mint: CharacterArt(
      emoji: '☄️',
      primary: Color(0xFF80ED99),
      secondary: Color(0xFF57CC99),
      labelKo: '민트',
    ),
  };

  static CharacterArt of(CharacterType type) => catalog[type]!;
}
