/// Vertical chrome insets for the drawable glass band inside a capsule tube.
///
/// Kept in `game/layout` so board anchors stay aligned with UI slot layout
/// without importing widgets into gameplay code.
class CapsuleChromeInsets {
  const CapsuleChromeInsets({required this.top, required this.bottom});

  final double top;
  final double bottom;

  double contentHeight(double totalHeight) =>
      (totalHeight - top - bottom).clamp(1.0, totalHeight);
}

double _clampLoose(double value, double a, double b) {
  final lo = a < b ? a : b;
  final hi = a < b ? b : a;
  return value.clamp(lo, hi);
}

/// Chrome from the same border radii [CapsuleWidget] paints, minus outer pads.
///
/// Use this whenever radii are known so slots / crane anchors clear the
/// curved dome and heel — especially on dense 5-wide boards (L56+).
CapsuleChromeInsets capsuleChromeForRadii({
  required double topRadius,
  required double bottomRadius,
  required double padTop,
  required double padBottom,
  required double contentHeight,
  double maxFrac = 0.40,
}) {
  if (contentHeight <= 1) {
    return const CapsuleChromeInsets(top: 0, bottom: 0);
  }
  // Extra inset past the geometric radius so circular characters don't
  // visually kiss the curve (radius alone leaves centers on the tangent).
  const extra = 6.0;
  final rawTop = (topRadius - padTop + extra).clamp(0.0, contentHeight);
  final rawBottom =
      (bottomRadius - padBottom + extra).clamp(0.0, contentHeight);
  return _fitChrome(rawTop, rawBottom, contentHeight, maxFrac: maxFrac);
}

/// Chrome reserved so character slots stay out of the rounded dome/heel.
///
/// [forRasterArt] uses the 3-slice tube fractions (wide dome/heel). Placeholder
/// glass approximates [CapsuleWidget] outer radii from the content box (after
/// ~10% padX) so layout / crane code matches the painted tube.
CapsuleChromeInsets capsuleChromeInsets({
  required double width,
  required double height,
  bool forRasterArt = false,
}) {
  if (height <= 1 || width <= 1) {
    return const CapsuleChromeInsets(top: 0, bottom: 0);
  }
  if (forRasterArt) {
    final topH = _clampLoose(width * 0.72, 12.0, height * 0.22);
    final bottomH = _clampLoose(width * 0.95, 14.0, height * 0.24);
    return _fitChrome(topH, bottomH, height, maxFrac: 0.40);
  }
  // Content width is after padX ≈ 0.1 * outer. Recover outer for radii.
  final approxOuterW = width / 0.80;
  final topRadius = _clampLoose(approxOuterW * 0.32, 10.0, 18.0);
  final bottomRadius = _clampLoose(approxOuterW * 0.50, 14.0, 28.0);
  final outerPad = _clampLoose(height * 0.025, 2.0, 6.0);
  return capsuleChromeForRadii(
    topRadius: topRadius,
    bottomRadius: bottomRadius,
    padTop: outerPad,
    padBottom: outerPad,
    contentHeight: height,
    maxFrac: 0.40,
  );
}

CapsuleChromeInsets _fitChrome(
  double topH,
  double bottomH,
  double height, {
  double maxFrac = 0.40,
}) {
  if (topH + bottomH > height * maxFrac) {
    final scale = (height * maxFrac) / (topH + bottomH);
    return CapsuleChromeInsets(top: topH * scale, bottom: bottomH * scale);
  }
  return CapsuleChromeInsets(top: topH, bottom: bottomH);
}
