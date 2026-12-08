import 'dart:math' as math;

/// Split the playfield between the capsule board and the rocket column.
class PlayfieldSplit {
  const PlayfieldSplit({
    required this.boardWidth,
    required this.rocketWidth,
    required this.gap,
  });

  final double boardWidth;
  final double rocketWidth;
  final double gap;
}

/// Compute rocket panel width so a larger front rocket fits on small phones
/// without overlapping the capsule board (e.g. 360×640).
PlayfieldSplit computePlayfieldSplit({
  required double totalWidth,
  double gap = 6,
  double minRocketWidth = 108,
  double maxRocketWidth = 148,
  double minBoardWidth = 180,
}) {
  if (totalWidth <= 0) {
    return PlayfieldSplit(
      boardWidth: minBoardWidth,
      rocketWidth: minRocketWidth,
      gap: gap,
    );
  }

  // Prefer ~30% for rocket on phones; clamp to keep board usable.
  var rocket = (totalWidth * 0.30).clamp(minRocketWidth, maxRocketWidth);
  var board = totalWidth - gap - rocket;
  if (board < minBoardWidth) {
    board = math.min(minBoardWidth, totalWidth - gap - 88);
    rocket = math.max(88, totalWidth - gap - board);
  }
  return PlayfieldSplit(
    boardWidth: board,
    rocketWidth: rocket,
    gap: gap,
  );
}

/// Logical size of the front-facing rocket art inside the panel.
SizeLike computeRocketFaceSize({
  required double panelWidth,
  required double panelHeight,
}) {
  final w = (panelWidth * 0.92).clamp(72.0, 136.0);
  final h = (w * 1.35).clamp(96.0, panelHeight * 0.55);
  return SizeLike(w, h);
}

class SizeLike {
  const SizeLike(this.width, this.height);
  final double width;
  final double height;
}
