import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/capsule_character_stack.dart';
import 'package:magic_sort/game/layout/capsule_chrome.dart';

void main() {
  group('computeCapsuleCharacterStack', () {
    test('keeps 125% size and clear gaps for capacities 4–7', () {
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

        // Size still larger than classic mid-band slot (125% fill).
        final midSlot = chrome.contentHeight(contentH) / cap;
        expect(stack.charSize, greaterThan(midSlot * 1.05));
        // Full-band spread: clear gap, stack nearly fills the glass band.
        expect(stack.gap, greaterThan(4.0));
        expect(stack.pitch, greaterThan(stack.charSize));
        final stackH = stack.charSize + (cap - 1) * stack.pitch;
        expect(stackH, closeTo(stack.bandHeight, 0.05));

        // Bottoms stay in-band; top of highest char does too.
        final topBottom = stack.stackBottom(cap - 1, cap);
        expect(topBottom, greaterThanOrEqualTo(-0.01));
        expect(
          topBottom + stack.charSize,
          lessThanOrEqualTo(stack.bandHeight + 0.01),
        );
      }
    });

    test('dense L56-style tube fits without overlap', () {
      const width = 44.8;
      const height = 215.6;
      final padX = (width * 0.1).clamp(3.0, 6.0);
      final outer = (height * 0.02).clamp(2.0, 6.0);
      final contentW = width - 2 * padX;
      final contentH = height - 2 * outer;
      // Match play: raster tube art chrome.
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
      expect(stack.gap, greaterThan(3.0));
      expect(stack.pitch, greaterThan(stack.charSize));
      final stackH = stack.charSize + 5 * stack.pitch;
      expect(stackH, lessThanOrEqualTo(stack.bandHeight + 0.01));
    });
  });
}
