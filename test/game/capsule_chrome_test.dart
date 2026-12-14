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
      // Placeholder chrome clears border-radius caps but keeps most height
      // for slots (especially capacity 6–7).
      expect(glass.contentHeight(contentH) / contentH, greaterThan(0.55));
      expect(glass.contentHeight(contentH) / contentH, lessThan(0.92));
      expect(art.contentHeight(contentH) / contentH, greaterThan(0.45));
      expect(glass.top, greaterThanOrEqualTo(8));
      expect(glass.bottom, greaterThanOrEqualTo(10));
      final slotH = glass.contentHeight(contentH) / cap;
      expect(slotH, greaterThan(14));
    }
  });

  test('dense L56-style tubes keep slots clear of cap radii', () {
    // 5-wide board cell ≈ 45×208 at capacity 6 (dense aspect stretch).
    const width = 44.8;
    const height = 215.6;
    final padX = (width * 0.1).clamp(3.0, 6.0);
    final outer = (height * 0.02).clamp(2.0, 6.0);
    final contentH = height - 2 * outer;
    final topRadius = (width * 0.32).clamp(10.0, 18.0);
    final bottomRadius = (width * 0.5).clamp(14.0, 28.0);
    final chrome = capsuleChromeForRadii(
      topRadius: topRadius,
      bottomRadius: bottomRadius,
      padTop: outer,
      padBottom: outer,
      contentHeight: contentH,
    );
    // Chrome (inside pad) should clear the outer geometric caps.
    expect(chrome.top + outer, greaterThanOrEqualTo(topRadius * 0.90));
    expect(chrome.bottom + outer, greaterThanOrEqualTo(bottomRadius * 0.85));
    expect(chrome.contentHeight(contentH) / 6, greaterThan(18));
  });
}
