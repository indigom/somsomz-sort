import 'package:flutter/material.dart';

import '../../game/villains/villain_id.dart';

/// Placeholder (and later raster) mapping for villains 1…5.
///
/// Walk-frame paths can be added here without changing [villainsForLevel].
class VillainArt {
  const VillainArt({
    required this.id,
    required this.label,
    required this.emoji,
    required this.primary,
    this.idleAsset,
    this.walkAssets = const [],
  });

  final VillainId id;
  final String label;
  final String emoji;
  final Color primary;

  /// Optional idle PNG; when null the UI uses [emoji] + [primary] blob.
  final String? idleAsset;

  /// Optional walk cycle frames (2–4); empty until art lands.
  final List<String> walkAssets;

  bool get hasWalkFrames => walkAssets.length >= 2;

  static const Map<VillainId, VillainArt> catalog = {
    VillainId.v1: VillainArt(
      id: VillainId.v1,
      label: 'V1',
      emoji: '😈',
      primary: Color(0xFF9B2226),
    ),
    VillainId.v2: VillainArt(
      id: VillainId.v2,
      label: 'V2',
      emoji: '👹',
      primary: Color(0xFFAE2012),
    ),
    VillainId.v3: VillainArt(
      id: VillainId.v3,
      label: 'V3',
      emoji: '👺',
      primary: Color(0xFFBB3E03),
    ),
    VillainId.v4: VillainArt(
      id: VillainId.v4,
      label: 'V4',
      emoji: '🦇',
      primary: Color(0xFF6A040F),
    ),
    VillainId.v5: VillainArt(
      id: VillainId.v5,
      label: 'Boss',
      emoji: '👿',
      primary: Color(0xFF370617),
    ),
  };

  static VillainArt forId(VillainId id) => catalog[id]!;
}
