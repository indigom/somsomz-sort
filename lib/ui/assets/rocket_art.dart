import 'package:flutter/material.dart';

/// Front-facing rocket visual mapping.
///
/// Place matching-canvas PNGs under `assets/rocket/`:
/// - [frontAsset] — `front.png`
/// - [flameAsset] — `flame.png` (same canvas; flame pre-aligned under nozzle)
///
/// Render both at the **same size** in a [Stack] so flame and body stay locked.
/// When null, [RocketPanel] draws a placeholder front rocket.
class RocketArt {
  const RocketArt({
    this.frontAsset,
    this.flameAsset,
    this.logicalSize = const Size(96, 163),
    /// Normalized point where capsules converge into the body (0…1 in image).
    /// Mid-body (around the face/window) — no explicit hatch on the art.
    this.hatchPivot = const Offset(0.5, 0.45),
  });

  final String? frontAsset;

  /// Exhaust flame layer; same pixel canvas as [frontAsset].
  final String? flameAsset;

  /// Authoring aspect hint (width × height). Bundled art is 911×1545.
  final Size logicalSize;

  final Offset hatchPivot;

  /// width / height of the raster canvas.
  double get canvasAspect =>
      logicalSize.height <= 0 ? 0.59 : logicalSize.width / logicalSize.height;

  static const RocketArt placeholder = RocketArt();

  static const RocketArt bundled = RocketArt(
    frontAsset: 'assets/rocket/front.png',
    flameAsset: 'assets/rocket/flame.png',
    // Matches shipped 911×1545 art.
    logicalSize: Size(911, 1545),
    hatchPivot: Offset(0.5, 0.45),
  );

  bool get hasRasterArt => frontAsset != null;

  bool get hasFlameArt => flameAsset != null;
}
