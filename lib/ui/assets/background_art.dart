/// Full-screen space backdrop mapping.
///
/// Drop `assets/background/background.jpg` and use [bundled] (or set
/// [imageAsset] on a custom instance). When null, screens fall back to the
/// legacy navy gradient.
class BackgroundArt {
  const BackgroundArt({
    this.imageAsset,
    /// Extra top dim so HUD/timer stay readable over a bright moon.
    this.topScrimOpacity = 0.42,
    this.bottomScrimOpacity = 0.18,
  });

  /// Cover image path, e.g. `assets/background/background.jpg`.
  final String? imageAsset;

  /// 0…1 black scrim strength at the top edge (HUD zone).
  final double topScrimOpacity;

  /// 0…1 black scrim strength at the bottom edge.
  final double bottomScrimOpacity;

  static const BackgroundArt placeholder = BackgroundArt();

  static const BackgroundArt bundled = BackgroundArt(
    imageAsset: 'assets/background/background.jpg',
    // Moon sits upper-right — keep HUD/timer readable.
    topScrimOpacity: 0.55,
    bottomScrimOpacity: 0.22,
  );

  bool get hasRasterArt => imageAsset != null;
}
