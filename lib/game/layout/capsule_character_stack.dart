import 'dart:math' as math;

import 'capsule_chrome.dart';

/// In-tube character size + vertical spacing (capsule outer size unchanged).
///
/// Size follows the 125% slot fill. Spacing uses reclaimed chrome slack so
/// faces sit with a clear gap while staying inside the glass band.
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

/// 125% of the #18 slot fill.
const kCapsuleSlotFill = 0.94 * 1.25;
const kCapsuleSlotFillMax = 0.98 * 1.25;

/// Compute stack metrics for a tube's content box.
///
/// [characterSizeHint] is the board soft hint; size is still clamped by the
/// classic mid-band slot height so the 125% look stays stable.
CapsuleCharacterStackMetrics computeCapsuleCharacterStack({
  required double contentWidth,
  required double contentHeight,
  required CapsuleChromeInsets chrome,
  required int capacity,
  double? characterSizeHint,
}) {
  final slots = capacity.clamp(1, 12);
  final midH = chrome.contentHeight(contentHeight);
  final slotH = midH / slots;
  final hint = characterSizeHint ?? contentWidth * 0.62;
  final rawChar = math.min(
    contentWidth * 0.98,
    math.max(hint * kCapsuleSlotFill, slotH * kCapsuleSlotFill),
  );
  final charSize =
      rawChar.clamp(8.0, math.max(8.0, slotH * kCapsuleSlotFillMax)).toDouble();

  // Reclaim nearly all chrome slack for gaps — keep only a thin glass pad so
  // faces stay inside the tube (user: top/bottom spare is plenty for 4–7).
  final bandTop = math.min(chrome.top, math.max(2.0, contentHeight * 0.015));
  final bandBottom =
      math.min(chrome.bottom, math.max(3.0, contentHeight * 0.02));
  final bandH =
      (contentHeight - bandTop - bandBottom).clamp(1.0, contentHeight);

  // Spread a full tube across the whole glass band so top/bottom slack
  // becomes clear air between faces. Partial stacks share that pitch.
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
