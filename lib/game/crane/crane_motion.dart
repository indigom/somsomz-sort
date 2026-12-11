import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../layout/capsule_board_layout.dart';

/// Animation phases for one claw grab-and-drop (~1.35s total).
enum CranePhase {
  moveToSource,
  descendGrab,
  closeClaw,
  ascend,
  travelToTarget,
  descendRelease,
  openClaw,
  retract,
  done,
}

/// Pure timing table — tweak weights here to retune feel without UI changes.
class CraneTimeline {
  const CraneTimeline._();

  /// Full grab → drop → retract cycle (~1.5× the previous 900ms haul).
  static const Duration total = Duration(milliseconds: 1350);

  /// Phase weights (must sum to 1.0).
  static const Map<CranePhase, double> weights = {
    CranePhase.moveToSource: 0.16,
    CranePhase.descendGrab: 0.12,
    CranePhase.closeClaw: 0.08,
    CranePhase.ascend: 0.12,
    CranePhase.travelToTarget: 0.18,
    CranePhase.descendRelease: 0.12,
    CranePhase.openClaw: 0.08,
    CranePhase.retract: 0.14,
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
  static double get releaseCommitProgress {
    var cursor = 0.0;
    for (final entry in weights.entries) {
      if (entry.key == CranePhase.openClaw) return cursor;
      cursor += entry.value;
    }
    return 0.78;
  }

  /// Progress (0…1) at which the source top character becomes hidden (grabbed).
  static double get grabHideProgress {
    var cursor = 0.0;
    for (final entry in weights.entries) {
      if (entry.key == CranePhase.closeClaw) return cursor;
      cursor += entry.value;
    }
    return 0.28;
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
  });

  /// Carriage position on the gantry (above the board).
  final Offset trolley;

  /// Claw / cargo world position (cable end).
  final Offset claw;

  /// 0 = fully closed, 1 = fully open.
  final double clawOpen;

  /// Whether the claw is holding the character visually.
  final bool carrying;

  /// Source capsule should hide its top character (held by claw).
  final bool hideSourceTop;

  /// Game state commit should already have happened by this sample.
  final bool shouldHaveReleased;

  final CranePhase phase;
}

/// Sample crane motion for one pour from [sourceGrab] to [targetGrab].
///
/// [home] is the idle trolley position (typically top-center, claw retracted).
/// [railY] is the Y of the horizontal gantry rail.
/// [retractedClawY] is the claw Y when the cable is short (parked under rail).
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

  final grabHide = t >= CraneTimeline.grabHideProgress;
  final released = t >= CraneTimeline.releaseCommitProgress;

  Offset trolley;
  Offset claw;
  double clawOpen;
  bool carrying;

  switch (phase) {
    case CranePhase.moveToSource:
      trolley = Offset(
        _lerp(home.dx, sourceGrab.dx, local),
        railY,
      );
      claw = Offset(trolley.dx, _lerp(retractedClawY, retractedClawY, 1));
      clawOpen = 1;
      carrying = false;
    case CranePhase.descendGrab:
      trolley = Offset(sourceGrab.dx, railY);
      claw = Offset(sourceGrab.dx, _lerp(retractedClawY, sourceGrab.dy, local));
      clawOpen = 1;
      carrying = false;
    case CranePhase.closeClaw:
      trolley = Offset(sourceGrab.dx, railY);
      claw = sourceGrab;
      clawOpen = 1 - local;
      carrying = local > 0.55;
    case CranePhase.ascend:
      trolley = Offset(sourceGrab.dx, railY);
      claw = Offset(sourceGrab.dx, _lerp(sourceGrab.dy, retractedClawY, local));
      clawOpen = 0;
      carrying = true;
    case CranePhase.travelToTarget:
      trolley = Offset(
        _lerp(sourceGrab.dx, targetGrab.dx, local),
        railY,
      );
      claw = Offset(trolley.dx, retractedClawY);
      clawOpen = 0;
      carrying = true;
    case CranePhase.descendRelease:
      trolley = Offset(targetGrab.dx, railY);
      claw = Offset(targetGrab.dx, _lerp(retractedClawY, targetGrab.dy, local));
      clawOpen = 0;
      carrying = true;
    case CranePhase.openClaw:
      trolley = Offset(targetGrab.dx, railY);
      claw = targetGrab;
      clawOpen = local;
      carrying = local < 0.35;
    case CranePhase.retract:
      trolley = Offset(
        _lerp(targetGrab.dx, home.dx, local),
        railY,
      );
      claw = Offset(
        trolley.dx,
        _lerp(targetGrab.dy, retractedClawY, math.min(1, local * 1.4)),
      );
      clawOpen = 1;
      carrying = false;
    case CranePhase.done:
      trolley = Offset(home.dx, railY);
      claw = Offset(home.dx, retractedClawY);
      clawOpen = 1;
      carrying = false;
  }

  return CranePose(
    trolley: trolley,
    claw: claw,
    clawOpen: clawOpen.clamp(0.0, 1.0),
    carrying: carrying,
    hideSourceTop: grabHide && !released,
    shouldHaveReleased: released,
    phase: phase,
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
