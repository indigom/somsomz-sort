import 'package:flutter/material.dart';

import '../../game/villains/villain_id.dart';

/// Raster + placeholder mapping for villains 1…5.
///
/// Walk cycles are two frames under `assets/villains/v{N}_walk0{1,2}.png`.
/// Source zip used `B0N-walk0M.png` (see Project store docs mapping).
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

  /// Optional idle PNG; when null the UI uses walk frame 0 or emoji.
  final String? idleAsset;

  /// Walk cycle frames (2+); empty falls back to emoji placeholder.
  final List<String> walkAssets;

  bool get hasWalkFrames => walkAssets.length >= 2;

  static const Map<VillainId, VillainArt> catalog = {
    VillainId.v1: VillainArt(
      id: VillainId.v1,
      label: 'V1',
      emoji: '😈',
      primary: Color(0xFF9B2226),
      walkAssets: [
        'assets/villains/v1_walk01.png',
        'assets/villains/v1_walk02.png',
      ],
    ),
    VillainId.v2: VillainArt(
      id: VillainId.v2,
      label: 'V2',
      emoji: '👹',
      primary: Color(0xFFAE2012),
      walkAssets: [
        'assets/villains/v2_walk01.png',
        'assets/villains/v2_walk02.png',
      ],
    ),
    VillainId.v3: VillainArt(
      id: VillainId.v3,
      label: 'V3',
      emoji: '👺',
      primary: Color(0xFFBB3E03),
      walkAssets: [
        'assets/villains/v3_walk01.png',
        'assets/villains/v3_walk02.png',
      ],
    ),
    VillainId.v4: VillainArt(
      id: VillainId.v4,
      label: 'V4',
      emoji: '🦇',
      primary: Color(0xFF6A040F),
      walkAssets: [
        'assets/villains/v4_walk01.png',
        'assets/villains/v4_walk02.png',
      ],
    ),
    VillainId.v5: VillainArt(
      id: VillainId.v5,
      label: 'Boss',
      emoji: '👿',
      primary: Color(0xFF370617),
      walkAssets: [
        'assets/villains/v5_walk01.png',
        'assets/villains/v5_walk02.png',
      ],
    ),
  };

  static VillainArt forId(VillainId id) => catalog[id]!;

  /// All walk (+ idle) paths for startup precache.
  static List<String> get allAssetPaths {
    final out = <String>[];
    for (final art in catalog.values) {
      if (art.idleAsset != null) out.add(art.idleAsset!);
      out.addAll(art.walkAssets);
    }
    return out;
  }
}
