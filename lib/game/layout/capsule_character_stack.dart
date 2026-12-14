import 'dart:math' as math;

import 'capsule_chrome.dart';

/// In-tube character size + vertical spacing (capsule outer size unchanged).
///
/// Size takes the larger of:
/// - 1.25× the #18 mid-band fill (PR #19 intent), and
/// - ~90% of the visible glass-band cell
/// so thick raster chrome can no longer hide the scale-up behind a tiny
/// mid-band `slotH` clamp. Remaining band height becomes clear gaps.
class CapsuleCharacterStackMetrics {
  const CapsuleCharacterStackMetrics({
    required this.bandTop,
    required this.bandBottom,
    required this.bandHeight,
    required this.charSize,
    required this.gap,
  });

  /// Inset from content top to the character band.
  final double bandTop;

  /// Inset from content bottom to the character band.
  final double bandBottom;

  final double bandHeight;
  final double charSize;

  /// Clear air between consecutive character boxes (≥ 0).
  final double gap;

  double get pitch => charSize + gap;

  /// Bottom of character [index] (0 = bottom of stack) within the band.
  double stackBottom(int index, int count) {
    if (count <= 0) return 0;
    final stackH = charSize + (count - 1) * pitch;
    final base = (bandHeight - stackH) / 2;
    return base + index * pitch;
  }

  /// Character center Y measured from the content box top.
  double centerYFromContentTop(int indexFromBottom, int count) {
    final bottom = stackBottom(indexFromBottom, count);
    return bandTop + bandHeight - bottom - charSize / 2;
  }
}

/// 125% of the #18 mid-band fill (0.94 / max 0.98).
const kCapsuleMidSlotFill = 0.94 * 1.25;
const kCapsuleMidSlotFillMax = 0.98 * 1.25;

/// Fraction of a glass-band cell used for the face (rest funds gaps).
const kCapsuleBandCellFill = 0.90;

/// Soft width fill inside the tube content (stay inside glass).
const kCapsuleWidthFill = 0.96;

/// Compute stack metrics for a tube's content box.
CapsuleCharacterStackMetrics computeCapsuleCharacterStack({
  required double contentWidth,
  required double contentHeight,
  required CapsuleChromeInsets chrome,
  required int capacity,
  double? characterSizeHint,
}) {
  final slots = capacity.clamp(1, 12);

  // Reclaim nearly all chrome slack for the stack band.
  final bandTop = math.min(chrome.top, math.max(2.0, contentHeight * 0.015));
  final bandBottom =
      math.min(chrome.bottom, math.max(3.0, contentHeight * 0.02));
  final bandH =
      (contentHeight - bandTop - bandBottom).clamp(1.0, contentHeight);
  final bandCell = bandH / slots;

  // Legacy mid-band 1.25× path (what PR #19 computed before the glass spread).
  final midH = chrome.contentHeight(contentHeight);
  final midSlot = midH / slots;
  final hint = characterSizeHint ?? contentWidth * 0.62;
  final midRaw = math.min(
    contentWidth * 0.98,
    math.max(hint * kCapsuleMidSlotFill, midSlot * kCapsuleMidSlotFill),
  );
  final midBased =
      midRaw.clamp(8.0, math.max(8.0, midSlot * kCapsuleMidSlotFillMax));

  // Glass-band path — wins when raster chrome shrinks the mid-band.
  final bandBased = bandCell * kCapsuleBandCellFill;
  final widthCap = contentWidth * kCapsuleWidthFill;

  // Prefer the larger look, but leave ≥8% of a cell so full tubes keep a gap.
  final maxForGap = bandCell * 0.92;
  final charSize = math
      .min(widthCap, math.max(midBased, bandBased))
      .clamp(8.0, maxForGap)
      .toDouble();

  // Spread a full tube across the band; leftover height becomes clear gaps.
  var gap = 0.0;
  if (slots > 1) {
    final maxPitch = (bandH - charSize) / (slots - 1);
    gap = math.max(0.0, maxPitch - charSize);
  }

  return CapsuleCharacterStackMetrics(
    bandTop: bandTop,
    bandBottom: bandBottom,
    bandHeight: bandH,
    charSize: charSize,
    gap: gap,
  );
}
