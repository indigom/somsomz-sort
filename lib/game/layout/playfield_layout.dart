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

/// Visual scale of the rocket face relative to the prior full-panel fit.
///
/// Applied in [computeRocketFaceSize] so hatch / launch / flame stay locked.
const double rocketFaceDisplayScale = 0.75;

/// Villain sprite size relative to the prior approach-pack fit (~120%).
const double villainDisplayScale = 1.2;

/// Logical size of the front-facing rocket art inside the panel.
///
/// [aspectWH] is width/height of the art canvas (bundled front+flame ≈ 0.59).
SizeLike computeRocketFaceSize({
  required double panelWidth,
  required double panelHeight,
  double aspectWH = 96 / 163,
  double displayScale = rocketFaceDisplayScale,
}) {
  final safeAspect = aspectWH <= 0 ? 0.59 : aspectWH;
  final scale = displayScale.clamp(0.2, 1.5);
  final w = (panelWidth * 0.95).clamp(72.0, 140.0);
  // Taller face so the full rocket+flame canvas reads large in the column.
  final h = (w / safeAspect).clamp(96.0, panelHeight * 0.72);
  return SizeLike(w * scale, h * scale);
}

class SizeLike {
  const SizeLike(this.width, this.height);
  final double width;
  final double height;
}
