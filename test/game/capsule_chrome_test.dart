import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/capsule_chrome.dart';

void main() {
  test('chrome leaves a mid band larger than either cap', () {
    for (final cap in [4, 5, 6, 7]) {
      final aspect = 0.58 + cap * 0.62;
      const width = 64.0;
      final height = width * aspect;
      final padX = (width * 0.1).clamp(3.0, 6.0);
      final outer = (height * 0.02).clamp(2.0, 6.0);
      final contentW = width - 2 * padX;
      final contentH = height - 2 * outer;
      final glass = capsuleChromeInsets(
        width: contentW,
        height: contentH,
        forRasterArt: false,
      );
      final art = capsuleChromeInsets(
        width: contentW,
        height: contentH,
        forRasterArt: true,
      );
      expect(glass.contentHeight(contentH) / contentH, greaterThan(0.70));
      expect(art.contentHeight(contentH) / contentH, greaterThan(0.45));
      expect(glass.top + glass.bottom, lessThan(art.top + art.bottom));
      final slotH = glass.contentHeight(contentH) / cap;
      expect(slotH, greaterThan(18));
    }
  });
}
