import 'package:flutter/material.dart';

/// Visual mapping for the claw crane (인형뽑기).
///
/// Placeholder shapes are drawn by [CranePainter]. To swap in real art later:
/// 1. Drop images under `assets/crane/` (e.g. `rail.png`, `claw_open.png`)
///    and declare them in `pubspec.yaml`.
/// 2. Set [railAsset], [trolleyAsset], [clawOpenAsset], [clawClosedAsset].
/// 3. Prefer those assets in the overlay when non-null; keep gameplay free of
///    hard-coded paths outside this mapping.
class CraneArt {
  const CraneArt({
    this.railAsset,
    this.trolleyAsset,
    this.clawOpenAsset,
    this.clawClosedAsset,
    this.railColor = const Color(0xFF9FB4C7),
    this.trolleyColor = const Color(0xFFE8F1F8),
    this.clawColor = const Color(0xFFFFC857),
    this.cableColor = const Color(0xFFCED4DA),
  });

  final String? railAsset;
  final String? trolleyAsset;
  final String? clawOpenAsset;
  final String? clawClosedAsset;

  final Color railColor;
  final Color trolleyColor;
  final Color clawColor;
  final Color cableColor;

  /// Default placeholder palette used by the game.
  static const CraneArt placeholder = CraneArt();

  bool get hasRasterArt =>
      railAsset != null ||
      trolleyAsset != null ||
      clawOpenAsset != null ||
      clawClosedAsset != null;
}
