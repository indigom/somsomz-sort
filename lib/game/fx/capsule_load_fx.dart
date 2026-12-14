import '../crane/crane_motion.dart';

/// Timing for celebrate (smile + sound) before the crane hauls the capsule.
class CapsuleLoadFxTiming {
  const CapsuleLoadFxTiming._();

  /// Brief smile before the crane starts moving to the completed tube.
  /// Was 1000ms (felt like a stuck delay); keep haul motion at 2400ms.
  static const Duration celebrate = Duration(milliseconds: 180);

  /// Crane haul reuses [CraneTimeline.total] (~2400ms). Unchanged pace.
  static Duration get haul => CraneTimeline.total;

  static Duration get total => celebrate + haul;
}

/// Phases of one completed-capsule load presentation.
enum CapsuleLoadPhase {
  /// Glow + smile + woohoo; capsule still on the board until haul begins.
  celebrate,

  /// Crane picks up the capsule and drops it into the rocket.
  /// Board load is committed when this phase starts.
  hauling,

  done,
}

/// Resolve phase for progress [t] in 0…1 across celebrate-only (UI timer).
/// Hauling is driven by [CraneTimeline], not this helper.
CapsuleLoadPhase capsuleCelebratePhaseAt(double t) {
  if (t >= 1.0) return CapsuleLoadPhase.hauling;
  return CapsuleLoadPhase.celebrate;
}
