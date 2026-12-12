import '../crane/crane_motion.dart';

/// Timing for celebrate (smile + sound) before the crane hauls the capsule.
class CapsuleLoadFxTiming {
  const CapsuleLoadFxTiming._();

  /// Smile / activated capsule hold before the crane descends.
  static const Duration celebrate = Duration(milliseconds: 1000);

  /// Crane haul reuses [CraneTimeline.total] (~2400ms; higher + slower drop).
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
