import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/playfield_layout.dart';

void main() {
  group('computePlayfieldSplit', () {
    test('gives ~30% rocket width on 360 phone without starving board', () {
      // Content width after horizontal padding ≈ 344 on a 360 device.
      final split = computePlayfieldSplit(totalWidth: 344);
      expect(split.rocketWidth, greaterThanOrEqualTo(108));
      expect(split.boardWidth, greaterThanOrEqualTo(180));
      expect(
        split.boardWidth + split.gap + split.rocketWidth,
        closeTo(344, 0.5),
      );
    });

    test('keeps board usable on very narrow widths', () {
      final split = computePlayfieldSplit(totalWidth: 280);
      expect(split.boardWidth, greaterThanOrEqualTo(160));
      expect(split.rocketWidth, greaterThanOrEqualTo(88));
    });

    test('caps rocket width on tablets', () {
      final split = computePlayfieldSplit(totalWidth: 700);
      expect(split.rocketWidth, lessThanOrEqualTo(148));
      expect(split.boardWidth, greaterThan(500));
    });
  });

  group('computeRocketFaceSize', () {
    test('defaults to ~75% of the prior full-panel face', () {
      expect(rocketFaceDisplayScale, 0.75);
      final full = computeRocketFaceSize(
        panelWidth: 120,
        panelHeight: 400,
        displayScale: 1.0,
      );
      final face = computeRocketFaceSize(panelWidth: 120, panelHeight: 400);
      expect(face.width, closeTo(full.width * 0.75, 0.5));
      expect(face.height, closeTo(full.height * 0.75, 0.5));
    });

    test('scales up inside a larger rocket panel', () {
      final face = computeRocketFaceSize(panelWidth: 120, panelHeight: 400);
      expect(face.width, greaterThanOrEqualTo(96 * rocketFaceDisplayScale));
      expect(face.height, greaterThan(face.width));
      expect(
        face.height,
        lessThanOrEqualTo(400 * 0.72 * rocketFaceDisplayScale + 1),
      );
    });

    test('respects bundled canvas aspect (taller face)', () {
      final face = computeRocketFaceSize(
        panelWidth: 120,
        panelHeight: 500,
        aspectWH: 911 / 1545,
      );
      expect(face.height / face.width, closeTo(1545 / 911, 0.15));
    });
  });
}
