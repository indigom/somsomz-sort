import 'package:flutter/material.dart';

/// Front-facing rocket visual mapping.
///
/// Place `assets/rocket/front.png` and set [frontAsset] (or use [bundled]).
/// When null, [RocketPanel] draws a placeholder front rocket.
class RocketArt {
  const RocketArt({
    this.frontAsset,
    this.logicalSize = const Size(96, 128),
    /// Normalized hatch point where flying capsules converge (0…1 in image).
    this.hatchPivot = const Offset(0.5, 0.22),
  });

  final String? frontAsset;
  final Size logicalSize;
  final Offset hatchPivot;

  static const RocketArt placeholder = RocketArt();

  static const RocketArt bundled = RocketArt(
    frontAsset: 'assets/rocket/front.png',
  );

  bool get hasRasterArt => frontAsset != null;
}
