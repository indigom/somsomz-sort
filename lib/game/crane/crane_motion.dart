import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

import '../layout/capsule_board_layout.dart';
import '../layout/capsule_character_stack.dart';
import '../layout/capsule_chrome.dart';

/// Animation phases for one claw grab-and-drop (~2.4s total).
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

  /// Full grab → high hover → slow drop → retract.
  /// Movement pace stays at 2400ms; reaction delay after complete is
  /// [CapsuleLoadFxTiming.celebrate], not this duration.
  static const Duration total = Duration(milliseconds: 2400);

  /// Claw Y floor so a hanging capsule clears the top HUD / timer band.
  static const double minHoverY = 152.0;

  /// Phase weights (must sum to 1.0). Extra share on travel + fall.
  static const Map<CranePhase, double> weights = {
    CranePhase.moveToSource: 0.11,
    CranePhase.descendGrab: 0.09,
    CranePhase.closeClaw: 0.05,
    CranePhase.ascend: 0.09,
    CranePhase.travelToTarget: 0.16,
    CranePhase.openClaw: 0.05,
    CranePhase.dropCargo: 0.32,
    CranePhase.retract: 0.13,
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

  /// Progress (0…1) at which the board capsule hides and claw cargo appears.
  ///
  /// Must align with [sampleCranePose]'s `showCargo` flip inside [closeClaw]
  /// (`moveLocal > 0.55`). Firing at the start of closeClaw left a blank gap
  /// where the board was already cleared but claw cargo was not yet drawn.
  static double get grabHideProgress {
    var cursor = 0.0;
    for (final entry in weights.entries) {
      if (entry.key == CranePhase.closeClaw) {
        return cursor + entry.value * 0.55;
      }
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

/// Hover point high above the rocket tip (same X as hatch).
///
/// Higher than the prior ~55%-of-span hover so fall distance increases.
/// Floored at [CraneTimeline.minHoverY] so hanging cargo clears the HUD.
Offset craneHoverAboveTarget({
  required Offset targetGrab,
  required double retractedClawY,
}) {
  final span = (targetGrab.dy - retractedClawY).clamp(1.0, 4000.0);
  final tipClear = targetGrab.dy - 72.0;
  // ~30% of the way from the rail toward the hatch (was ~55%) → higher drop.
  final highDrop = retractedClawY + span * 0.30;
  var hoverY = math.min(highDrop, tipClear);
  hoverY = math.max(hoverY, math.min(CraneTimeline.minHoverY, tipClear));
  hoverY = math.max(retractedClawY + 24.0, hoverY);
  return Offset(targetGrab.dx, hoverY);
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
  final rawLocal = resolved.local.clamp(0.0, 1.0);
  // Crane carriage/claw travel: ease-in-out. Fall uses a softer ease-in.
  final moveLocal = _easeInOut(rawLocal);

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
        _lerp(home.dx, sourceGrab.dx, moveLocal),
        railY,
      );
      claw = Offset(trolley.dx, retractedClawY);
      clawOpen = 1;
      carrying = false;
      cargo = claw;
      showCargo = false;
    case CranePhase.descendGrab:
      trolley = Offset(sourceGrab.dx, railY);
      claw = Offset(
        sourceGrab.dx,
        _lerp(retractedClawY, sourceGrab.dy, moveLocal),
      );
      clawOpen = 1;
      carrying = false;
      cargo = claw;
      showCargo = false;
    case CranePhase.closeClaw:
      trolley = Offset(sourceGrab.dx, railY);
      claw = sourceGrab;
      clawOpen = 1 - moveLocal;
      carrying = moveLocal > 0.55;
      cargo = claw;
      // Draw cargo as soon as the claw is mostly closed — same threshold as
      // [CraneTimeline.grabHideProgress] / board hide.
      showCargo = carrying;
    case CranePhase.ascend:
      trolley = Offset(sourceGrab.dx, railY);
      claw = Offset(
        sourceGrab.dx,
        _lerp(sourceGrab.dy, retractedClawY, moveLocal),
      );
      clawOpen = 0;
      carrying = true;
      cargo = claw;
      showCargo = true;
    case CranePhase.travelToTarget:
      trolley = Offset(
        _lerp(sourceGrab.dx, hover.dx, moveLocal),
        railY,
      );
      // Descend toward hover height while crossing to the rocket column.
      claw = Offset(trolley.dx, _lerp(retractedClawY, hover.dy, moveLocal));
      clawOpen = 0;
      carrying = true;
      cargo = claw;
      showCargo = true;
    case CranePhase.openClaw:
      // High hover above the rocket; tongs open and release the capsule.
      trolley = Offset(hover.dx, railY);
      claw = hover;
      clawOpen = moveLocal;
      carrying = moveLocal < 0.35;
      cargo = hover;
      showCargo = true;
    case CranePhase.dropCargo:
      // Claw stays open high above; capsule falls with mild ease-in gravity.
      trolley = Offset(hover.dx, railY);
      claw = hover;
      clawOpen = 1;
      carrying = false;
      final fallT = _easeInSoft(rawLocal);
      cargo = Offset(hover.dx, _lerp(hover.dy, targetGrab.dy, fallT));
      // Shrink/fade keyed to fall progress so cargo stays visible into mid-body.
      cargoScale = (1.0 - 0.85 * fallT).clamp(0.1, 1.0);
      cargoOpacity = (1.0 - math.pow(fallT, 2.4)).clamp(0.0, 1.0);
      showCargo = cargoOpacity > 0.02;
    case CranePhase.retract:
      trolley = Offset(
        _lerp(hover.dx, home.dx, moveLocal),
        railY,
      );
      claw = Offset(
        trolley.dx,
        _lerp(hover.dy, retractedClawY, math.min(1, moveLocal * 1.4)),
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
  int capacity = 4,
}) {
  final split = metrics.split;
  final anchors = <CapsuleAnchor>[];
  if (split.rowCount == 0 || capsuleCount <= 0) return anchors;
  final slots = capacity.clamp(1, 12);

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
        ? fillCounts[index].clamp(0, slots)
        : 1;
    // Match CapsuleWidget character stack (125% size + spaced pitch).
    final outerPad = (metrics.capsuleHeight * 0.02).clamp(2.0, 6.0);
    final padX = (metrics.capsuleWidth * 0.1).clamp(3.0, 6.0);
    final contentW = metrics.capsuleWidth - 2 * padX;
    final contentH = metrics.capsuleHeight - 2 * outerPad;
    final chrome = capsuleChromeInsets(
      width: contentW,
      height: contentH,
      forRasterArt: false,
    );
    final stack = computeCapsuleCharacterStack(
      contentWidth: contentW,
      contentHeight: contentH,
      chrome: chrome,
      capacity: slots,
      characterSizeHint: metrics.characterSize,
    );
    final contentTop = top + outerPad;
    final grabY = fill <= 0
        ? contentTop + stack.bandTop + stack.bandHeight * 0.5
        : contentTop +
            stack.centerYFromContentTop(fill - 1, fill);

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

/// Smoothstep ease-in-out for crane trolley / claw travel.
double _easeInOut(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Mild ease-in for free-fall (gentler than t²).
double _easeInSoft(double t) {
  final x = t.clamp(0.0, 1.0);
  return math.pow(x, 1.35).toDouble();
}
