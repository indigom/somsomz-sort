import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/layout/capsule_board_layout.dart';

void main() {
  group('CraneTimeline', () {
    test('phase weights sum to 1.0', () {
      final sum = CraneTimeline.weights.values.fold<double>(0, (a, b) => a + b);
      expect(sum, closeTo(1.0, 1e-9));
    });

    test('phaseAt walks phases in order', () {
      expect(CraneTimeline.phaseAt(0).phase, CranePhase.moveToSource);
      expect(
        CraneTimeline.phaseAt(CraneTimeline.grabHideProgress).phase,
        CranePhase.closeClaw,
      );
      expect(
        CraneTimeline.phaseAt(CraneTimeline.releaseCommitProgress).phase,
        CranePhase.openClaw,
      );
      expect(CraneTimeline.phaseAt(1).phase, CranePhase.done);
    });

    test('release happens after grab; haul is 2400ms for higher/slower drop', () {
      expect(
        CraneTimeline.releaseCommitProgress,
        greaterThan(CraneTimeline.grabHideProgress),
      );
      expect(CraneTimeline.total.inMilliseconds, 2400);
      expect(CraneTimeline.minHoverY, greaterThan(100));
    });
  });

  group('sampleCranePose', () {
    const source = Offset(40, 120);
    const target = Offset(160, 200);
    const home = Offset(100, 0);
    const railY = 10.0;
    const retracted = 28.0;

    final hover = craneHoverAboveTarget(
      targetGrab: target,
      retractedClawY: retracted,
    );

    test('starts open above the board and ends retracted at home', () {
      final start = sampleCranePose(
        t: 0,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(start.clawOpen, 1);
      expect(start.carrying, isFalse);
      expect(start.hideSourceTop, isFalse);
      expect(start.showCargo, isFalse);

      final end = sampleCranePose(
        t: 1,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(end.phase, CranePhase.done);
      expect(end.carrying, isFalse);
      expect(end.trolley.dx, closeTo(home.dx, 0.01));
      expect(end.showCargo, isFalse);
    });

    test('hides source and carries mid-flight; releases at hover open', () {
      final mid = sampleCranePose(
        t: 0.45,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(mid.hideSourceTop, isTrue);
      expect(mid.carrying, isTrue);
      expect(mid.shouldHaveReleased, isFalse);

      final afterRelease = sampleCranePose(
        t: CraneTimeline.releaseCommitProgress + 0.02,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(afterRelease.shouldHaveReleased, isTrue);
      expect(afterRelease.hideSourceTop, isFalse);
      expect(afterRelease.claw.dy, lessThan(target.dy - 40));
    });

    test('travels to hover above rocket, not down onto the hatch', () {
      // End of travelToTarget (just before openClaw).
      final atHover = sampleCranePose(
        t: CraneTimeline.releaseCommitProgress - 0.001,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(atHover.claw.dx, closeTo(hover.dx, 8));
      expect(atHover.claw.dy, lessThan(target.dy - 40));
      expect(atHover.claw.dy, greaterThan(retracted + 10));
      expect(atHover.carrying, isTrue);
    });

    test('hover sits high above hatch with air gap; clears HUD floor', () {
      expect(hover.dy, lessThan(target.dy - 60));
      // Capsule hangs below claw — leave enough gap that cargo clears the tip.
      expect(target.dy - hover.dy, greaterThanOrEqualTo(72));
      // Tall hatch: drop starts higher than the old ~55%-of-span hover.
      final tallHatch = const Offset(300, 700);
      final tallHover = craneHoverAboveTarget(
        targetGrab: tallHatch,
        retractedClawY: retracted,
      );
      final oldStyleY = retracted + (700 - retracted) * 0.55;
      expect(tallHover.dy, lessThan(oldStyleY - 40));
      expect(tallHover.dy, greaterThanOrEqualTo(CraneTimeline.minHoverY - 0.01));
    });

    test('drop falls toward hatch with shrink+fade; claw stays high', () {
      // Mid dropCargo.
      var cursor = 0.0;
      for (final e in CraneTimeline.weights.entries) {
        if (e.key == CranePhase.dropCargo) break;
        cursor += e.value;
      }
      final midDropT = cursor + CraneTimeline.weights[CranePhase.dropCargo]! * 0.5;
      final falling = sampleCranePose(
        t: midDropT,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(falling.phase, CranePhase.dropCargo);
      expect(falling.claw.dy, closeTo(hover.dy, 4));
      expect(falling.cargo.dy, greaterThan(falling.claw.dy));
      expect(falling.cargo.dy, lessThan(target.dy + 1));
      expect(falling.cargoScale, lessThan(1.0));
      expect(falling.cargoOpacity, lessThan(1.0));
      expect(falling.showCargo, isTrue);
      expect(falling.clawOpen, 1);

      final endDrop = sampleCranePose(
        t: cursor + CraneTimeline.weights[CranePhase.dropCargo]! - 0.001,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(endDrop.cargo.dy, closeTo(target.dy, 6));
      expect(endDrop.cargoOpacity, lessThan(0.15));
    });

    test('claw reaches source Y on grab', () {
      final atSource = sampleCranePose(
        t: CraneTimeline.grabHideProgress + 0.01,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(atSource.claw.dy, closeTo(source.dy, 8));
    });

    test('grab hide aligns with claw cargo so there is no blank frame', () {
      final justBefore = sampleCranePose(
        t: CraneTimeline.grabHideProgress - 0.001,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      final atGrab = sampleCranePose(
        t: CraneTimeline.grabHideProgress + 0.001,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      // Board still owns the capsule just before grab.
      expect(justBefore.showCargo, isFalse);
      expect(justBefore.hideSourceTop, isFalse);
      // The instant the board hides, claw cargo must already be drawable.
      expect(atGrab.hideSourceTop, isTrue);
      expect(atGrab.showCargo, isTrue);
      expect(atGrab.carrying, isTrue);
    });
  });

  group('computeCapsuleAnchors', () {
    test('centers two rows and reaches bottom-row grab points', () {
      final metrics = computeCapsuleBoardLayout(
        capsuleCount: 5,
        maxWidth: 320,
        maxHeight: 480,
      );
      final anchors = computeCapsuleAnchors(
        capsuleCount: 5,
        metrics: metrics,
        boardSize: const Size(320, 480),
        fillCounts: const [2, 2, 2, 1, 1],
      );
      expect(anchors, hasLength(5));

      // Top row (3) and bottom row (2) — bottom grabs sit lower.
      final topY = anchors[0].grabPoint.dy;
      final bottomY = anchors[3].grabPoint.dy;
      expect(bottomY, greaterThan(topY));

      // Bottom row span is centered under the board.
      final botLeft = anchors[3].center.dx;
      final botRight = anchors[4].center.dx;
      final mid = (botLeft + botRight) / 2;
      expect(mid, closeTo(160, 1.0));
    });
  });
}
