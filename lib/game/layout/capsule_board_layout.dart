import 'dart:math' as math;

/// How many capsules sit on the top vs bottom row.
///
/// Always two rows when [capsuleCount] ≥ 2, with the **top** row getting the
/// extra capsule when the count is odd:
/// 4→2+2, 5→3+2, 6→3+3, 7→4+3, 8→4+4, …
class CapsuleRowSplit {
  const CapsuleRowSplit({required this.topCount, required this.bottomCount});

  final int topCount;
  final int bottomCount;

  int get widestRowCount => math.max(topCount, bottomCount);

  int get rowCount {
    if (topCount <= 0) return 0;
    return bottomCount > 0 ? 2 : 1;
  }

  /// Balanced two-row split; top gets the remainder.
  static CapsuleRowSplit forCount(int capsuleCount) {
    if (capsuleCount <= 0) {
      return const CapsuleRowSplit(topCount: 0, bottomCount: 0);
    }
    if (capsuleCount == 1) {
      return const CapsuleRowSplit(topCount: 1, bottomCount: 0);
    }
    final top = (capsuleCount + 1) ~/ 2;
    final bottom = capsuleCount ~/ 2;
    return CapsuleRowSplit(topCount: top, bottomCount: bottom);
  }
}

/// Sized capsule board metrics derived from available space.
class CapsuleBoardMetrics {
  const CapsuleBoardMetrics({
    required this.split,
    required this.capsuleWidth,
    required this.capsuleHeight,
    required this.gap,
    required this.characterSize,
  });

  final CapsuleRowSplit split;
  final double capsuleWidth;
  final double capsuleHeight;
  final double gap;

  /// Character diameter that fits inside a capsule slot.
  final double characterSize;
}

/// Pure layout computation for the two-row capsule board.
///
/// Sizes capsules from the **widest** row and the available height so rows stay
/// centered and scale smoothly from large early-level tubes down to a
/// comfortable minimum tap target when the board is crowded.
CapsuleBoardMetrics computeCapsuleBoardLayout({
  required int capsuleCount,
  required double maxWidth,
  required double maxHeight,
  /// Tube capacity (4…7) — taller tubes for higher capacity.
  int capacity = 4,
  double gap = 8,
  double minCapsuleWidth = 40,
  double maxCapsuleWidth = 78,
  double? minCapsuleHeight,
  double? maxCapsuleHeight,
  double? aspectRatio,
}) {
  final cap = capacity.clamp(4, 7);
  final split = CapsuleRowSplit.forCount(capsuleCount);
  final cols = split.widestRowCount;
  final rows = split.rowCount;
  // Prefer aspect grows with slots so taller tubes stay readable. On dense
  // boards (L56+: 5-wide / 9 tubes) width is the binding constraint — stretch
  // height a bit so 6–7 slot stacks keep chrome clearance in the shaft.
  var resolvedAspect = aspectRatio ?? (0.58 + cap * 0.62);
  if (aspectRatio == null && cols >= 5 && cap >= 6) {
    resolvedAspect *= 1.12;
  }
  final resolvedMinH = minCapsuleHeight ?? (18.0 + cap * 24.0);
  final resolvedMaxH =
      maxCapsuleHeight ?? (48.0 + cap * 34.0).clamp(180.0, 300.0);
  if (cols == 0 || maxWidth <= 0 || maxHeight <= 0) {
    return CapsuleBoardMetrics(
      split: split,
      capsuleWidth: minCapsuleWidth,
      capsuleHeight: resolvedMinH,
      gap: gap,
      characterSize: minCapsuleWidth * 0.62,
    );
  }

  final widthBudget =
      (maxWidth - gap * (cols - 1)).clamp(1.0, double.infinity) / cols;
  final heightBudget =
      (maxHeight - gap * (rows - 1)).clamp(1.0, double.infinity) / rows;

  // Fit preferred aspect into the cell budget.
  var width = math.min(widthBudget, maxCapsuleWidth);
  var height = width * resolvedAspect;

  if (height > heightBudget) {
    height = math.min(heightBudget, resolvedMaxH);
    width = height / resolvedAspect;
  }

  // Prefer the larger look early; only shrink when space forces it.
  if (width > maxCapsuleWidth) {
    width = maxCapsuleWidth;
    height = width * resolvedAspect;
  }
  if (height > resolvedMaxH) {
    height = resolvedMaxH;
    width = height / resolvedAspect;
  }

  // Floor: keep a usable tap target even on small phones / dense boards.
  if (width < minCapsuleWidth) {
    width = minCapsuleWidth;
    height = width * resolvedAspect;
  }
  if (height < resolvedMinH) {
    height = resolvedMinH;
    // Re-derive width from height, but never below the tap minimum.
    width = math.max(minCapsuleWidth, height / resolvedAspect);
  }

  // If the floor overflows the budget, shrink to fit. Prefer the tap minimum
  // when possible; on very dense boards (large rocket + many tubes) allow a
  // soft shrink so rows never overflow the board width.
  if (width * cols + gap * (cols - 1) > maxWidth + 0.5) {
    final fitW = (maxWidth - gap * (cols - 1)) / cols;
    width = math.max(minCapsuleWidth * 0.82, fitW);
    if (width * cols + gap * (cols - 1) > maxWidth + 0.5) {
      width = fitW.clamp(28.0, maxCapsuleWidth);
    }
    height = width * resolvedAspect;
  }
  if (height * rows + gap * (rows - 1) > maxHeight + 0.5) {
    height = math.max(
      resolvedMinH * 0.78,
      (maxHeight - gap * (rows - 1)) / rows,
    );
    width = math.max(minCapsuleWidth * 0.78, height / resolvedAspect);
    // Width may still overflow after height-driven shrink — clamp again.
    final maxWForCols = (maxWidth - gap * (cols - 1)) / cols;
    if (width > maxWForCols) {
      width = maxWForCols.clamp(28.0, maxCapsuleWidth);
      height = width * resolvedAspect;
    }
  }

  // Soft board hint (~1.25× the #18 0.74w); CapsuleWidget still fits to slots.
  final characterSize =
      (width * 0.925).clamp((width * 0.55).clamp(12.0, 20.0), 64.0);

  return CapsuleBoardMetrics(
    split: split,
    capsuleWidth: width,
    capsuleHeight: height,
    gap: gap,
    characterSize: characterSize,
  );
}
