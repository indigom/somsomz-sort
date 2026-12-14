import 'dart:math' as math;

import 'capsule_chrome.dart';

/// In-tube character size + vertical spacing (capsule outer size unchanged).
///
/// Builds on PR #20 glass-band sizing, then applies an extra **×1.2** scale.
/// If a full tube cannot fit that size with a visible gap, size is eased down
/// just enough to keep clear air between faces (never outside the glass band).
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

  /// Bottom edge of character [index] (0 = bottom of stack) within the band.
  ///
  /// Slot positions are fixed to the full-[capacity] pitch (size/gap unchanged).
  /// Partial fills stay bottom-aligned — characters never float or recenter.
  /// [count] is unused (kept so call sites stay readable).
  double stackBottom(int index, int count) {
    if (index < 0) return 0;
    return index * pitch;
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

/// Fraction of a glass-band cell used for the PR #20 face size.
const kCapsuleBandCellFill = 0.90;

/// Extra scale on top of the PR #20 size (user: ×1.2).
const kCapsuleExtraScale = 1.2;

/// Soft width fill inside the tube content (stay inside glass).
const kCapsuleWidthFill = 0.98;

/// Prefer at least this gap (fraction of a glass cell). May go slightly
/// negative so a full tube can still hit ×1.2; tube Clip.hardEdge keeps
/// faces inside the capsule glass. PNG padding usually still reads as air.
const kCapsulePreferGapFrac = 0.06;

/// Most negative gap allowed (fraction of a glass cell) to honor ×1.2.
const kCapsuleMinGapFrac = -0.10;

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

  // PR #20 base size (mid-band 1.25× vs glass-band cell).
  final midH = chrome.contentHeight(contentHeight);
  final midSlot = midH / slots;
  final hint = characterSizeHint ?? contentWidth * 0.62;
  final midRaw = math.min(
    contentWidth * 0.98,
    math.max(hint * kCapsuleMidSlotFill, midSlot * kCapsuleMidSlotFill),
  );
  final midBased =
      midRaw.clamp(8.0, math.max(8.0, midSlot * kCapsuleMidSlotFillMax));
  final bandBased = bandCell * kCapsuleBandCellFill;
  final pr20Base = math.min(
    contentWidth * 0.96,
    math.max(midBased, bandBased),
  );

  // User ask: PR #20 size × 1.2, still inside glass width.
  final widthCap = contentWidth * kCapsuleWidthFill;
  final desired = math.min(widthCap, pr20Base * kCapsuleExtraScale);

  // Fit ×1.2 into the band. Prefer a positive gap; allow mild box overlap
  // only when needed so the scale request is not silently dropped.
  final preferGap = bandCell * kCapsulePreferGapFrac;
  final minGap = bandCell * kCapsuleMinGapFrac;
  double charSize = desired;
  if (slots > 1) {
    final maxWithPreferGap = (bandH - preferGap * (slots - 1)) / slots;
    final maxWithMinGap = (bandH - minGap * (slots - 1)) / slots;
    if (desired <= maxWithPreferGap) {
      charSize = desired;
    } else {
      // Ease toward ×1.2 while staying within the overlap budget.
      charSize = math.min(desired, maxWithMinGap);
    }
  }
  charSize = charSize.clamp(8.0, bandH).toDouble();

  // Spread across the band (gap may be slightly negative on dense full tubes).
  var gap = 0.0;
  if (slots > 1) {
    final maxPitch = (bandH - charSize) / (slots - 1);
    gap = maxPitch - charSize;
  }

  return CapsuleCharacterStackMetrics(
    bandTop: bandTop,
    bandBottom: bandBottom,
    bandHeight: bandH,
    charSize: charSize,
    gap: gap,
  );
}
