import 'dart:math' as math;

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
/// - [clawGrabPivot]: where the **held capsule** is centered (below the hinge).
/// Open and closed claw images **must share the same pixel canvas and pivots**
/// so the tongs stay aligned while [clawOpen] animates.
///
/// **Capsule sizing:** Capsule tubes scale with level density / screen size.
/// Use [scaleForCapsuleWidth] + [scaledBy] so the closed tongs visually span
/// the capsule (draw claw ≈ capsule×[spanFactor]×[displayBoost]). Base
/// [clawLogicalSize] is authored for capsule haul (~104×88 @1x).
class CraneArt {
  const CraneArt({
    this.railAsset,
    this.trolleyAsset,
    this.clawOpenAsset,
    this.clawClosedAsset,
    this.cableAsset,
    this.railLogicalSize = const Size(320, 12),
    this.trolleyLogicalSize = const Size(44, 24),
    this.clawLogicalSize = const Size(104, 88),
    this.cableLogicalWidth = 6,
    this.trolleyCableAttach = const Offset(0.5, 1.0),
    this.clawCableAttach = const Offset(0.5, 0.12),
    // Body/tongs junction — pin here; overlay hangs cargo ~10px below.
    this.clawGrabPivot = const Offset(0.5, 0.45),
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
  /// When hauling capsules, scale this via [scaledBy] so tongs match tube width.
  final Size clawLogicalSize;

  /// Logical stroke/image width for the cable.
  final double cableLogicalWidth;

  /// Normalized pivot on the trolley where the cable attaches.
  final Offset trolleyCableAttach;

  /// Normalized pivot on the claw where the cable attaches.
  final Offset clawCableAttach;

  /// Normalized pivot on the claw where the capsule cargo is centered.
  final Offset clawGrabPivot;

  final Color railColor;
  final Color trolleyColor;
  final Color clawColor;
  final Color cableColor;

  /// Default vector placeholder (no raster files required).
  static const CraneArt placeholder = CraneArt();

  /// Claw + rail rasters under `assets/crane/` (trolley stays vector until
  /// art lands — leave that asset path null so [CranePainter] draws it).
  static const CraneArt bundled = CraneArt(
    railAsset: 'assets/crane/rail.png',
    clawOpenAsset: 'assets/crane/claw_open.png',
    clawClosedAsset: 'assets/crane/claw_closed.png',
    clawLogicalSize: Size(104, 88),
  );

  /// Extra visual scale so raster tongs read at capsule size (not character).
  static const double displayBoost = 1.8;

  /// Scale factor so claw width ≈ [capsuleWidth] × [spanFactor] × [displayBoost].
  ///
  /// Art note: author open/closed claws on a shared canvas whose **inner tong
  /// span when closed** matches the tube width at scale 1.0 against
  /// [clawLogicalSize] (default 104×88). Screens/levels that shrink tubes
  /// automatically get a smaller claw via this helper.
  static double scaleForCapsuleWidth(
    double capsuleWidth, {
    double baseClawWidth = 104,
    double spanFactor = 1.15,
    double displayBoost = CraneArt.displayBoost,
  }) {
    if (baseClawWidth <= 0) return 1;
    return ((capsuleWidth * spanFactor * displayBoost) / baseClawWidth)
        .clamp(0.7, 4.0);
  }

  /// Copy with uniformly scaled claw / trolley / cable (rail stays full-width).
  CraneArt scaledBy(double factor) {
    final f = factor.clamp(0.5, 2.5);
    final trolleyF = math.min(f, 1.5);
    return CraneArt(
      railAsset: railAsset,
      trolleyAsset: trolleyAsset,
      clawOpenAsset: clawOpenAsset,
      clawClosedAsset: clawClosedAsset,
      cableAsset: cableAsset,
      railLogicalSize: railLogicalSize,
      trolleyLogicalSize: Size(
        trolleyLogicalSize.width * trolleyF,
        trolleyLogicalSize.height * trolleyF,
      ),
      clawLogicalSize: Size(
        clawLogicalSize.width * f,
        clawLogicalSize.height * f,
      ),
      cableLogicalWidth: cableLogicalWidth * math.min(f, 1.3),
      trolleyCableAttach: trolleyCableAttach,
      clawCableAttach: clawCableAttach,
      clawGrabPivot: clawGrabPivot,
      railColor: railColor,
      trolleyColor: trolleyColor,
      clawColor: clawColor,
      cableColor: cableColor,
    );
  }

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
