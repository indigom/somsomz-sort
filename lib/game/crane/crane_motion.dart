import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../layout/capsule_board_layout.dart';

/// Animation phases for one claw grab-and-drop (~1.76s total).
enum CranePhase {
  moveToSource,
  descendGrab,
  closeClaw,
  ascend,
  travelToTarget,
  openClaw,
  /// Capsule falls from hover toward hatch; claw stays above the rocket.
  dropCargo,
  retract,
  done,
}

/// Pure timing table — tweak weights here to retune feel without UI changes.
class CraneTimeline {
  const CraneTimeline._();

  /// Full grab → hover → drop → retract (~1.3× the previous 1350ms haul).
  static const Duration total = Duration(milliseconds: 1755);

  /// Phase weights (must sum to 1.0).
  static const Map<CranePhase, double> weights = {
    CranePhase.moveToSource: 0.12,
    CranePhase.descendGrab: 0.10,
    CranePhase.closeClaw: 0.06,
    CranePhase.ascend: 0.10,
    CranePhase.travelToTarget: 0.15,
    CranePhase.openClaw: 0.07,
    CranePhase.dropCargo: 0.24,
    CranePhase.retract: 0.16,
    CranePhase.done: 0.0,
  };

  /// Resolve which phase [t] (0…1) is in and the local 0…1 progress inside it.
  static ({CranePhase phase, double local}) phaseAt(double t) {
    final clamped = t.clamp(0.0, 1.0);
    if (clamped >= 1.0) {
      return (phase: CranePhase.done, local: 1.0);
    }
    var cursor = 0.0;
    for (final entry in weights.entries) {
      if (entry.key == CranePhase.done) continue;
      final next = cursor + entry.value;
      if (clamped < next || entry.value == 0) {
        final local =
            entry.value <= 0 ? 1.0 : (clamped - cursor) / entry.value;
        return (phase: entry.key, local: local.clamp(0.0, 1.0));
      }
      cursor = next;
    }
    return (phase: CranePhase.done, local: 1.0);
  }

  /// Progress (0…1) at which cargo should commit into game state (release).
  /// Fires when the claw opens above the rocket (drop begins).
  static double get releaseCommitProgress {
    var cursor = 0.0;
    for (final entry in weights.entries) {
      if (entry.key == CranePhase.openClaw) return cursor;
      cursor += entry.value;
    }
    return 0.64;
  }

  /// Progress (0…1) at which the source top character becomes hidden (grabbed).
  static double get grabHideProgress {
    var cursor = 0.0;
    for (final entry in weights.entries) {
      if (entry.key == CranePhase.closeClaw) return cursor;
      cursor += entry.value;
    }
    return 0.22;
  }
}

/// Instantaneous claw pose in board-local coordinates.
class CranePose {
  const CranePose({
    required this.trolley,
    required this.claw,
    required this.clawOpen,
    required this.carrying,
    required this.hideSourceTop,
    required this.shouldHaveReleased,
    required this.phase,
    required this.cargo,
    required this.cargoScale,
    required this.cargoOpacity,
    required this.showCargo,
  });

  /// Carriage position on the gantry (above the board).
  final Offset trolley;

  /// Claw / tongs world position (cable end).
  final Offset claw;

  /// 0 = fully closed, 1 = fully open.
  final double clawOpen;

  /// Whether the claw is holding the capsule visually (pre-drop).
  final bool carrying;

  /// Source capsule should hide its top character (held by claw).
  final bool hideSourceTop;

  /// Game state commit should already have happened by this sample.
  final bool shouldHaveReleased;

  final CranePhase phase;

  /// Where the capsule is drawn (may diverge from [claw] during free-fall).
  final Offset cargo;

  /// Visual shrink while falling into the rocket (1 → small).
  final double cargoScale;

  /// Fade while falling into the rocket (1 → 0).
  final double cargoOpacity;

  /// Whether the hauled capsule sprite should be painted.
  final bool showCargo;
}

/// Hover point in the air above the rocket tip (same X as hatch).
///
/// Accounts for the capsule hanging below the claw so the held cargo sits
/// above the tip — not covering the rocket body before release.
Offset craneHoverAboveTarget({
  required Offset targetGrab,
  required double retractedClawY,
}) {
  final span = (targetGrab.dy - retractedClawY).clamp(1.0, 4000.0);
  // ~55% of the way from the rail toward the hatch, but always leave room
  // above mid-body so the free-fall into the body is readable.
  final hoverY = math.min(
    retractedClawY + span * 0.55,
    targetGrab.dy - 72.0,
  );
  return Offset(targetGrab.dx, math.max(retractedClawY + 24.0, hoverY));
}

/// Sample crane motion for one haul from [sourceGrab] to a drop above [targetGrab].
///
/// [home] is the idle trolley position (typically top-center, claw retracted).
/// [railY] is the Y of the horizontal gantry rail.
/// [retractedClawY] is the claw Y when the cable is short (parked under rail).
/// [targetGrab] is the hatch / mid-body absorb point the capsule falls toward.
CranePose sampleCranePose({
  required double t,
  required Offset sourceGrab,
  required Offset targetGrab,
  required Offset home,
  required double railY,
  required double retractedClawY,
}) {
  final resolved = CraneTimeline.phaseAt(t);
  final phase = resolved.phase;
  final local = _smooth(resolved.local);
  final rawLocal = resolved.local.clamp(0.0, 1.0);

  final grabHide = t >= CraneTimeline.grabHideProgress;
  final released = t >= CraneTimeline.releaseCommitProgress;
  final hover = craneHoverAboveTarget(
    targetGrab: targetGrab,
    retractedClawY: retractedClawY,
  );

  Offset trolley;
  Offset claw;
  double clawOpen;
  bool carrying;
  Offset cargo;
  double cargoScale = 1.0;
  double cargoOpacity = 1.0;
  bool showCargo;

  switch (phase) {
    case CranePhase.moveToSource:
      trolley = Offset(
        _lerp(home.dx, sourceGrab.dx, local),
        railY,
      );
      claw = Offset(trolley.dx, retractedClawY);
      clawOpen = 1;
      carrying = false;
      cargo = claw;
      showCargo = false;
    case CranePhase.descendGrab:
      trolley = Offset(sourceGrab.dx, railY);
      claw = Offset(sourceGrab.dx, _lerp(retractedClawY, sourceGrab.dy, local));
      clawOpen = 1;
      carrying = false;
      cargo = claw;
      showCargo = false;
    case CranePhase.closeClaw:
      trolley = Offset(sourceGrab.dx, railY);
      claw = sourceGrab;
      clawOpen = 1 - local;
      carrying = local > 0.55;
      cargo = claw;
      showCargo = carrying;
    case CranePhase.ascend:
      trolley = Offset(sourceGrab.dx, railY);
      claw = Offset(sourceGrab.dx, _lerp(sourceGrab.dy, retractedClawY, local));
      clawOpen = 0;
      carrying = true;
      cargo = claw;
      showCargo = true;
    case CranePhase.travelToTarget:
      trolley = Offset(
        _lerp(sourceGrab.dx, hover.dx, local),
        railY,
      );
      // Descend toward hover height while crossing to the rocket column.
      claw = Offset(trolley.dx, _lerp(retractedClawY, hover.dy, local));
      clawOpen = 0;
      carrying = true;
      cargo = claw;
      showCargo = true;
    case CranePhase.openClaw:
      // Hover above the rocket; tongs open and release the capsule.
      trolley = Offset(hover.dx, railY);
      claw = hover;
      clawOpen = local;
      carrying = local < 0.35;
      cargo = hover;
      showCargo = true;
    case CranePhase.dropCargo:
      // Claw stays open above the rocket; capsule falls with ease-in gravity.
      trolley = Offset(hover.dx, railY);
      claw = hover;
      clawOpen = 1;
      carrying = false;
      final fallT = _easeIn(rawLocal);
      cargo = Offset(hover.dx, _lerp(hover.dy, targetGrab.dy, fallT));
      // Shrink steadily; fade late so the capsule stays readable into the body.
      cargoScale = (1.0 - 0.88 * rawLocal).clamp(0.08, 1.0);
      cargoOpacity = (1.0 - _easeIn(rawLocal)).clamp(0.0, 1.0);
      showCargo = cargoOpacity > 0.02;
    case CranePhase.retract:
      trolley = Offset(
        _lerp(hover.dx, home.dx, local),
        railY,
      );
      claw = Offset(
        trolley.dx,
        _lerp(hover.dy, retractedClawY, math.min(1, local * 1.4)),
      );
      clawOpen = 1;
      carrying = false;
      cargo = claw;
      cargoScale = 0.08;
      cargoOpacity = 0;
      showCargo = false;
    case CranePhase.done:
      trolley = Offset(home.dx, railY);
      claw = Offset(home.dx, retractedClawY);
      clawOpen = 1;
      carrying = false;
      cargo = claw;
      cargoScale = 0.08;
      cargoOpacity = 0;
      showCargo = false;
  }

  return CranePose(
    trolley: trolley,
    claw: claw,
    clawOpen: clawOpen.clamp(0.0, 1.0),
    carrying: carrying,
    hideSourceTop: grabHide && !released,
    shouldHaveReleased: released,
    phase: phase,
    cargo: cargo,
    cargoScale: cargoScale,
    cargoOpacity: cargoOpacity,
    showCargo: showCargo,
  );
}

/// Board-local layout anchors for a capsule tube.
class CapsuleAnchor {
  const CapsuleAnchor({
    required this.origin,
    required this.size,
    required this.center,
    required this.grabPoint,
    required this.liftPoint,
  });

  final Offset origin;
  final Size size;
  final Offset center;

  /// Approximate center of the topmost character slot (or rim if empty).
  final Offset grabPoint;

  /// Where the claw grips a completed capsule (near the tube top/center).
  final Offset liftPoint;
}

/// Compute per-capsule anchors for the centered two-row board layout.
List<CapsuleAnchor> computeCapsuleAnchors({
  required int capsuleCount,
  required CapsuleBoardMetrics metrics,
  required Size boardSize,
  List<int>? fillCounts,
}) {
  final split = metrics.split;
  final anchors = <CapsuleAnchor>[];
  if (split.rowCount == 0 || capsuleCount <= 0) return anchors;

  final totalH = metrics.capsuleHeight * split.rowCount +
      metrics.gap * (split.rowCount - 1);
  final startY = (boardSize.height - totalH) / 2;

  for (var index = 0; index < capsuleCount; index++) {
    final onTop = index < split.topCount;
    final row = onTop ? 0 : 1;
    final col = onTop ? index : index - split.topCount;
    final countInRow = onTop ? split.topCount : split.bottomCount;
    final rowWidth = countInRow * metrics.capsuleWidth +
        math.max(0, countInRow - 1) * metrics.gap;
    final startX = (boardSize.width - rowWidth) / 2;

    final left = startX + col * (metrics.capsuleWidth + metrics.gap);
    final top = startY + row * (metrics.capsuleHeight + metrics.gap);
    final origin = Offset(left, top);
    final size = Size(metrics.capsuleWidth, metrics.capsuleHeight);
    final center = origin + Offset(size.width / 2, size.height / 2);

    final fill = (fillCounts != null && index < fillCounts.length)
        ? fillCounts[index].clamp(0, 4)
        : 1;
    final padTop = (metrics.capsuleHeight * 0.05).clamp(4.0, 10.0);
    final padBottom = (metrics.capsuleHeight * 0.04).clamp(4.0, 8.0);
    final slotH =
        (metrics.capsuleHeight - padTop - padBottom) / 4; // Capsule.capacity
    // Top character sits in the highest occupied slot (from bottom).
    final occupiedFromTop = 4 - fill;
    final grabY = fill <= 0
        ? top + padTop + slotH * 0.5
        : top + padTop + occupiedFromTop * slotH + slotH * 0.5;

    final midX = left + size.width / 2;
    anchors.add(
      CapsuleAnchor(
        origin: origin,
        size: size,
        center: center,
        grabPoint: Offset(midX, grabY),
        // Claw approaches from above; grip slightly below the rim.
        liftPoint: Offset(midX, top + size.height * 0.18),
      ),
    );
  }
  return anchors;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _smooth(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Ease-in (accelerate) for free-fall feel.
double _easeIn(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x;
}
