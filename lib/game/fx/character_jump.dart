/// Short arc used when characters pour between capsules (no crane).
class CharacterJumpTiming {
  const CharacterJumpTiming._();

  static const Duration base = Duration(milliseconds: 280);

  /// Extra time per additional character in a group pour (slight stagger).
  static const Duration stagger = Duration(milliseconds: 55);

  static Duration durationForCount(int count) {
    final extra = (count - 1).clamp(0, 3);
    return base + stagger * extra;
  }

  /// Back-compat alias for single-character pours.
  static Duration get duration => base;
}

/// Ease for jump height (peak near mid-flight).
double characterJumpArc(double t) {
  final x = t.clamp(0.0, 1.0);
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
