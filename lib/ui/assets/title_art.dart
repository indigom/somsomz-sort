/// Bundled title-screen art for the start screen.
class TitleArt {
  const TitleArt._();

  /// Full-screen portrait backdrop with logo and characters already drawn in.
  static const String background = 'assets/title/title_background.jpg';

  /// Purple START button (idle). The word START is part of the image.
  static const String startIdle = 'assets/title/start_idle.png';

  /// Green START button shown while the pointer is down.
  static const String startPressed = 'assets/title/start_pressed.png';

  /// Native pixel size of both START button images.
  static const double startWidth = 703;
  static const double startHeight = 214;
  static const double startAspectRatio = startWidth / startHeight;
}
