import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/capsule_character_stack.dart';
import 'package:magic_sort/game/layout/capsule_chrome.dart';

void main() {
  group('computeCapsuleCharacterStack', () {
    test('×1.2 of PR#20 size for capacities 4–7 stays in glass band', () {
      for (final cap in [4, 5, 6, 7]) {
        final aspect = 0.58 + cap * 0.62;
        const width = 64.0;
        final height = width * aspect;
        final padX = (width * 0.1).clamp(3.0, 6.0);
        final outer = (height * 0.02).clamp(2.0, 6.0);
        final contentW = width - 2 * padX;
        final contentH = height - 2 * outer;
        final chrome = capsuleChromeInsets(
          width: contentW,
          height: contentH,
          forRasterArt: true,
        );
        final stack = computeCapsuleCharacterStack(
          contentWidth: contentW,
          contentHeight: contentH,
          chrome: chrome,
          capacity: cap,
          characterSizeHint: width * 0.925,
        );

        final bandCell = stack.bandHeight / cap;
        final pr20Approx = bandCell * kCapsuleBandCellFill;
        expect(stack.charSize / pr20Approx, greaterThan(1.12));
        expect(stack.charSize / contentW, lessThanOrEqualTo(0.98 + 0.001));
        // Overlap budget only — never leave the band.
        expect(stack.gap, greaterThan(bandCell * kCapsuleMinGapFrac - 0.05));
        final top = stack.stackBottom(cap - 1, cap);
        expect(top, greaterThanOrEqualTo(-0.01));
        expect(top + stack.charSize, lessThanOrEqualTo(stack.bandHeight + 0.01));
      }
    });

    test('dense L56-style raster tube stays in-band', () {
      const width = 44.8;
      const height = 215.6;
      final padX = (width * 0.1).clamp(3.0, 6.0);
      final outer = (height * 0.02).clamp(2.0, 6.0);
      final contentW = width - 2 * padX;
      final contentH = height - 2 * outer;
      final chrome = capsuleChromeInsets(
        width: contentW,
        height: contentH,
        forRasterArt: true,
      );
      final stack = computeCapsuleCharacterStack(
        contentWidth: contentW,
        contentHeight: contentH,
        chrome: chrome,
        capacity: 6,
        characterSizeHint: width * 0.925,
      );
      final bandCell = stack.bandHeight / 6;
      expect(stack.charSize / (bandCell * kCapsuleBandCellFill), greaterThan(1.12));
      expect(stack.gap, greaterThan(bandCell * kCapsuleMinGapFrac - 0.05));
      final stackH = stack.charSize + 5 * stack.pitch;
      expect(stackH, closeTo(stack.bandHeight, 0.05));
    });

    test('partial fills stay bottom-aligned on fixed capacity slots', () {
      for (final cap in [4, 5, 6, 7]) {
        final aspect = 0.58 + cap * 0.62;
        const width = 64.0;
        final height = width * aspect;
        final padX = (width * 0.1).clamp(3.0, 6.0);
        final outer = (height * 0.02).clamp(2.0, 6.0);
        final contentW = width - 2 * padX;
        final contentH = height - 2 * outer;
        final chrome = capsuleChromeInsets(
          width: contentW,
          height: contentH,
          forRasterArt: true,
        );
        final stack = computeCapsuleCharacterStack(
          contentWidth: contentW,
          contentHeight: contentH,
          chrome: chrome,
          capacity: cap,
          characterSizeHint: width * 0.925,
        );

        // Bottom slot never floats — same Y for 1-of-N and N-of-N.
        expect(stack.stackBottom(0, 1), 0);
        expect(stack.stackBottom(0, cap), 0);
        for (var fill = 1; fill <= cap; fill++) {
          for (var i = 0; i < fill; i++) {
            expect(
              stack.stackBottom(i, fill),
              closeTo(i * stack.pitch, 0.001),
              reason: 'cap=$cap fill=$fill i=$i',
            );
          }
          // Top of remaining stack stays below band top (no recenter spread).
          final top = stack.stackBottom(fill - 1, fill) + stack.charSize;
          expect(top, lessThanOrEqualTo(stack.bandHeight + 0.01));
        }
      }
    });
  });
}
