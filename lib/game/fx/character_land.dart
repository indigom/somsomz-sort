import 'dart:math' as math;

/// Soft squash-&-stretch when poured characters settle into a capsule.
///
/// Visual-only — does not extend jump lock, crane celebrate, or rocket timing.
class CharacterLandTiming {
  const CharacterLandTiming._();

  /// Full settle window (~one soft spring ring-down).
  static const Duration duration = Duration(milliseconds: 380);

  /// Peak vertical squash amount (scaleY = 1 − this at impact).
  static const double squashAmp = 0.14;

  /// Horizontal counter-stretch relative to vertical squash.
  static const double stretchRatio = 0.85;
}

/// Deformation for land progress [t] in 0…1.
///
/// Returns `(scaleX, scaleY, dy)` where [dy] is a small downward settle in
/// logical pixels relative to [charSize] (caller multiplies if needed).
/// Alignment should be bottom-center so the stack compresses into the tube floor.
({double scaleX, double scaleY, double dyNorm}) characterLandDeform(double t) {
  final x = t.clamp(0.0, 1.0);
  // Underdamped: impact starts squashed (cos phase), damps within ~380ms.
  final envelope = math.exp(-5.8 * x);
  final ampY = -CharacterLandTiming.squashAmp * envelope * math.cos(x * math.pi * 2.15);
  final scaleY = 1.0 + ampY;
  final scaleX = 1.0 - ampY * CharacterLandTiming.stretchRatio;
  // Slight vertical bob so the whole stack feels springy together.
  final dyNorm = ampY * 0.45;
  return (scaleX: scaleX, scaleY: scaleY, dyNorm: dyNorm);
}
