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

/// Chrome reserved so character slots stay out of the rounded dome/heel.
///
/// [forRasterArt] uses the 3-slice tube fractions (wide dome/heel). Placeholder
/// glass only needs modest insets matching the border-radius caps.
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
  // Placeholder glass: light insets so slots clear the rounded caps without
  // leaving a large empty dome/heel (raster art uses the heavier path above).
  final topH = _clampLoose(width * 0.20, 4.0, height * 0.06);
  final bottomH = _clampLoose(width * 0.24, 5.0, height * 0.07);
  return _fitChrome(topH, bottomH, height, maxFrac: 0.22);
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
