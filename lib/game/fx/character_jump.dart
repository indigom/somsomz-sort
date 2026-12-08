/// Short arc used when a character pours between capsules (no crane).
class CharacterJumpTiming {
  const CharacterJumpTiming._();

  static const Duration duration = Duration(milliseconds: 280);
}

/// Ease for jump height (peak near mid-flight).
double characterJumpArc(double t) {
  final x = t.clamp(0.0, 1.0);
  // Smooth up-down parabola peaking at 1.
  return 4 * x * (1 - x);
}

/// Horizontal/vertical lerp with a small lift.
OffsetLike characterJumpOffset({
  required double t,
  required double fromX,
  required double fromY,
  required double toX,
  required double toY,
  double lift = 36,
}) {
  final x = t.clamp(0.0, 1.0);
  final eased = x * x * (3 - 2 * x);
  return OffsetLike(
    fromX + (toX - fromX) * eased,
    fromY + (toY - fromY) * eased - lift * characterJumpArc(x),
  );
}

class OffsetLike {
  const OffsetLike(this.dx, this.dy);
  final double dx;
  final double dy;
}
