import 'package:flutter/material.dart';

/// Visual mapping for capsule idle vs activated (completed) states.
///
/// Drop art under `assets/capsules/` and set [idleAsset] / [activatedAsset].
/// When null, [CapsuleWidget] uses placeholder glass / glow styles.
class CapsuleArt {
  const CapsuleArt({
    this.idleAsset,
    this.activatedAsset,
    this.activatedGlow = const Color(0xFFFFF3A0),
    this.activatedBorder = const Color(0xFFFFD60A),
  });

  /// Normal tube chrome (`assets/capsules/idle.png`).
  final String? idleAsset;

  /// Completed / celebrating tube (`assets/capsules/activated.png`).
  final String? activatedAsset;

  final Color activatedGlow;
  final Color activatedBorder;

  static const CapsuleArt placeholder = CapsuleArt();

  static const CapsuleArt bundled = CapsuleArt(
    idleAsset: 'assets/capsules/idle.png',
    activatedAsset: 'assets/capsules/activated.png',
  );

  bool get hasRasterArt => idleAsset != null || activatedAsset != null;
}
