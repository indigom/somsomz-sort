import 'package:flutter/material.dart';

/// Visual mapping for the claw crane (인형뽑기).
///
/// Placeholder shapes are drawn by [CranePainter]. To swap in real art:
/// 1. Drop PNGs under `assets/crane/` (see [bundled] file names).
/// 2. Declare the folder in `pubspec.yaml` (`assets: - assets/crane/`).
/// 3. Pass [bundled] (or a custom [CraneArt]) into [CraneOverlay] instead of
///    [placeholder].
///
/// **Parts are separate layers** (rail / trolley / claw open / claw closed).
/// The cable stays a stroked line unless [cableAsset] is set.
///
/// Pivot notes (normalized 0…1 inside each image, origin = top-left):
/// - [trolleyCableAttach]: where the cable leaves the trolley (usually bottom-center).
/// - [clawCableAttach]: where the cable meets the claw (usually top-center).
/// - [clawGrabPivot]: where the held character is centered (below the hinge).
/// Open and closed claw images **must share the same pixel canvas and pivots**
/// so the tongs stay aligned while [clawOpen] animates.
class CraneArt {
  const CraneArt({
    this.railAsset,
    this.trolleyAsset,
    this.clawOpenAsset,
    this.clawClosedAsset,
    this.cableAsset,
    this.railLogicalSize = const Size(320, 12),
    this.trolleyLogicalSize = const Size(44, 24),
    this.clawLogicalSize = const Size(56, 48),
    this.cableLogicalWidth = 6,
    this.trolleyCableAttach = const Offset(0.5, 1.0),
    this.clawCableAttach = const Offset(0.5, 0.12),
    this.clawGrabPivot = const Offset(0.5, 0.72),
    this.railColor = const Color(0xFF9FB4C7),
    this.trolleyColor = const Color(0xFFE8F1F8),
    this.clawColor = const Color(0xFFFFC857),
    this.cableColor = const Color(0xFFCED4DA),
  });

  /// Horizontal gantry beam (`assets/crane/rail.png`).
  final String? railAsset;

  /// Carriage that slides on the rail (`assets/crane/trolley.png`).
  final String? trolleyAsset;

  /// Claw with tongs open (`assets/crane/claw_open.png`).
  final String? clawOpenAsset;

  /// Claw with tongs closed (`assets/crane/claw_closed.png`).
  final String? clawClosedAsset;

  /// Optional cable strip; when null the overlay draws a line.
  final String? cableAsset;

  /// Logical (1x) draw size for the rail tile/strip.
  final Size railLogicalSize;

  /// Logical (1x) draw size for the trolley.
  final Size trolleyLogicalSize;

  /// Logical (1x) draw size shared by open + closed claw images.
  final Size clawLogicalSize;

  /// Logical stroke/image width for the cable.
  final double cableLogicalWidth;

  /// Normalized pivot on the trolley where the cable attaches.
  final Offset trolleyCableAttach;

  /// Normalized pivot on the claw where the cable attaches.
  final Offset clawCableAttach;

  /// Normalized pivot on the claw where cargo is centered.
  final Offset clawGrabPivot;

  final Color railColor;
  final Color trolleyColor;
  final Color clawColor;
  final Color cableColor;

  /// Default vector placeholder (no raster files required).
  static const CraneArt placeholder = CraneArt();

  /// Raster pack paths — use after files exist under `assets/crane/`.
  static const CraneArt bundled = CraneArt(
    railAsset: 'assets/crane/rail.png',
    trolleyAsset: 'assets/crane/trolley.png',
    clawOpenAsset: 'assets/crane/claw_open.png',
    clawClosedAsset: 'assets/crane/claw_closed.png',
  );

  bool get hasRasterArt =>
      railAsset != null ||
      trolleyAsset != null ||
      clawOpenAsset != null ||
      clawClosedAsset != null ||
      cableAsset != null;

  bool get hasClawPair => clawOpenAsset != null && clawClosedAsset != null;

  /// Pick claw asset for the current open amount (1 = open, 0 = closed).
  String? clawAssetForOpen(double clawOpen) {
    if (clawOpenAsset == null && clawClosedAsset == null) return null;
    if (clawOpenAsset == null) return clawClosedAsset;
    if (clawClosedAsset == null) return clawOpenAsset;
    return clawOpen >= 0.5 ? clawOpenAsset : clawClosedAsset;
  }

  /// World-space point of [normalized] pivot inside a rect of [logicalSize]
  /// whose **grab/reference point** is pinned at [pin].
  ///
  /// For the claw, [pin] is [CranePose.claw] and [normalized] is usually
  /// [clawGrabPivot] (identity) or another pivot when converting attach points.
  Offset worldPointForPinnedPivot({
    required Offset pin,
    required Offset pinNormalized,
    required Offset normalized,
    required Size logicalSize,
  }) {
    final origin = Offset(
      pin.dx - logicalSize.width * pinNormalized.dx,
      pin.dy - logicalSize.height * pinNormalized.dy,
    );
    return Offset(
      origin.dx + logicalSize.width * normalized.dx,
      origin.dy + logicalSize.height * normalized.dy,
    );
  }
}
