import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/capsule_character_stack.dart';
import 'package:magic_sort/game/layout/capsule_chrome.dart';

void main() {
  group('computeCapsuleCharacterStack', () {
    test('glass-band sizing beats mid-band clamp for capacities 4–7', () {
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

        final midSlot = chrome.contentHeight(contentH) / cap;
        final oldMax = midSlot * 0.98 * 1.25; // PR #19 mid-band ceiling
        final bandCell = stack.bandHeight / cap;

        // At least the #19 mid-band 1.25×, and usually the taller glass cell.
        expect(stack.charSize, greaterThanOrEqualTo(oldMax - 0.05));
        expect(stack.charSize, greaterThanOrEqualTo(bandCell * 0.88 - 0.05));
        expect(stack.charSize / contentW, greaterThan(0.70));
        expect(stack.gap, greaterThan(1.5));
        expect(stack.pitch, greaterThan(stack.charSize));

        final stackH = stack.charSize + (cap - 1) * stack.pitch;
        expect(stackH, closeTo(stack.bandHeight, 0.05));
        expect(stack.charSize, lessThan(bandCell));
      }
    });

    test('dense L56-style raster tube stays in-band with gaps', () {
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
      expect(stack.gap, greaterThan(2.0));
      expect(stack.charSize / contentW, greaterThan(0.72));
      final stackH = stack.charSize + 5 * stack.pitch;
      expect(stackH, lessThanOrEqualTo(stack.bandHeight + 0.01));
    });
  });
}
