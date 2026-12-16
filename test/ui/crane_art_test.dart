import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/ui/assets/crane_art.dart';

void main() {
  group('CraneArt', () {
    test('placeholder has no raster paths', () {
      expect(CraneArt.placeholder.hasRasterArt, isFalse);
      expect(CraneArt.placeholder.hasClawPair, isFalse);
    });

    test('bundled claw+rail rasters; trolley stays vector placeholder', () {
      expect(CraneArt.bundled.railAsset, 'assets/crane/rail.png');
      expect(CraneArt.bundled.trolleyAsset, isNull);
      expect(CraneArt.bundled.clawOpenAsset, 'assets/crane/claw_open.png');
      expect(CraneArt.bundled.clawClosedAsset, 'assets/crane/claw_closed.png');
      expect(CraneArt.bundled.hasRasterArt, isTrue);
      expect(CraneArt.bundled.hasClawPair, isTrue);
      expect(CraneArt.bundled.cableAsset, isNull);
    });

    test('clawAssetForOpen switches at 0.5', () {
      final art = CraneArt.bundled;
      expect(art.clawAssetForOpen(1.0), art.clawOpenAsset);
      expect(art.clawAssetForOpen(0.5), art.clawOpenAsset);
      expect(art.clawAssetForOpen(0.49), art.clawClosedAsset);
      expect(art.clawAssetForOpen(0.0), art.clawClosedAsset);
    });

    test('open/closed share logical size and grab pivot defaults', () {
      const art = CraneArt.bundled;
      expect(art.clawLogicalSize, const Size(104, 88));
      expect(art.clawGrabPivot, const Offset(0.5, 0.45));
      expect(art.clawCableAttach, const Offset(0.5, 0.12));
      expect(art.trolleyCableAttach, const Offset(0.5, 1.0));
    });

    test('displayBoost enlarges claw toward capsule width', () {
      final plain = CraneArt.scaleForCapsuleWidth(72, displayBoost: 1);
      final boosted = CraneArt.scaleForCapsuleWidth(72);
      expect(boosted / plain, closeTo(CraneArt.displayBoost, 1e-9));
      expect(
        CraneArt.bundled.scaledBy(boosted).clawLogicalSize.width,
        greaterThan(72 * 1.5),
      );
    });

    test('worldPointForPinnedPivot maps grab pivot to pin', () {
      const art = CraneArt.placeholder;
      const pin = Offset(100, 200);
      final world = art.worldPointForPinnedPivot(
        pin: pin,
        pinNormalized: art.clawGrabPivot,
        normalized: art.clawGrabPivot,
        logicalSize: art.clawLogicalSize,
      );
      expect(world.dx, closeTo(pin.dx, 1e-9));
      expect(world.dy, closeTo(pin.dy, 1e-9));
    });

    test('cable attach sits above grab pivot on the claw canvas', () {
      const art = CraneArt.placeholder;
      const pin = Offset(80, 160);
      final cable = art.worldPointForPinnedPivot(
        pin: pin,
        pinNormalized: art.clawGrabPivot,
        normalized: art.clawCableAttach,
        logicalSize: art.clawLogicalSize,
      );
      expect(cable.dx, closeTo(pin.dx, 1e-6));
      expect(cable.dy, lessThan(pin.dy));
    });

    test('scaleForCapsuleWidth tracks tube size', () {
      final small = CraneArt.scaleForCapsuleWidth(40);
      final large = CraneArt.scaleForCapsuleWidth(72);
      expect(large, greaterThan(small));
      final scaled = CraneArt.bundled.scaledBy(large);
      expect(scaled.clawLogicalSize.width, greaterThan(72));
      expect(scaled.clawGrabPivot, CraneArt.bundled.clawGrabPivot);
    });
  });
}
