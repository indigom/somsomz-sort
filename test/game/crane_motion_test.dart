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

    test('release happens after grab in the timeline', () {
      expect(
        CraneTimeline.releaseCommitProgress,
        greaterThan(CraneTimeline.grabHideProgress),
      );
      expect(CraneTimeline.total.inMilliseconds, inInclusiveRange(1200, 1500));
    });
  });

  group('sampleCranePose', () {
    const source = Offset(40, 120);
    const target = Offset(160, 200);
    const home = Offset(100, 0);
    const railY = 10.0;
    const retracted = 28.0;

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
    });

    test('hides source and carries mid-flight; releases near the end', () {
      final mid = sampleCranePose(
        t: 0.55,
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
    });

    test('claw reaches both source and target Y (two-row reach)', () {
      final atSource = sampleCranePose(
        t: CraneTimeline.grabHideProgress + 0.01,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(atSource.claw.dy, closeTo(source.dy, 8));

      // Just before openClaw — still descending onto target.
      final atTarget = sampleCranePose(
        t: CraneTimeline.releaseCommitProgress - 0.001,
        sourceGrab: source,
        targetGrab: target,
        home: home,
        railY: railY,
        retractedClawY: retracted,
      );
      expect(atTarget.claw.dx, closeTo(target.dx, 8));
      expect(atTarget.claw.dy, closeTo(target.dy, 8));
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
