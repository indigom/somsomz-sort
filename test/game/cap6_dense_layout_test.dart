import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/capsule_board_layout.dart';
import 'package:magic_sort/game/layout/capsule_chrome.dart';
import 'package:magic_sort/game/layout/playfield_layout.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/level_config.dart';

void main() {
  test('L56 dense board clears capsule radii better than L55 cliff', () {
    final g = LevelGenerator(seed: 42);
    const screenW = 390.0;
    const playfieldH = 720.0;
    final split = computePlayfieldSplit(totalWidth: screenW - 16);

    Map<String, double> metrics(int level) {
      final types = g.typeCountForLevel(level);
      final empties = g.emptyCapsuleCountForLevel(level);
      final cap = capsuleCapacityForLevel(level);
      final count = types + empties;
      final m = computeCapsuleBoardLayout(
        capsuleCount: count,
        maxWidth: split.boardWidth,
        maxHeight: playfieldH,
        capacity: cap,
      );
      final outer = (m.capsuleHeight * 0.02).clamp(2.0, 6.0);
      final topRadius = (m.capsuleWidth * 0.32).clamp(10.0, 18.0);
      final bottomRadius = (m.capsuleWidth * 0.5).clamp(14.0, 28.0);
      final contentH = m.capsuleHeight - 2 * outer;
      final chrome = capsuleChromeForRadii(
        topRadius: topRadius,
        bottomRadius: bottomRadius,
        padTop: outer,
        padBottom: outer,
        contentHeight: contentH,
      );
      return {
        'count': count.toDouble(),
        'cols': m.split.widestRowCount.toDouble(),
        'width': m.capsuleWidth,
        'height': m.capsuleHeight,
        'slot': chrome.contentHeight(contentH) / cap,
        'topClear': chrome.top + outer - topRadius,
        'botClear': chrome.bottom + outer - bottomRadius,
      };
    }

    final a = metrics(55);
    final b = metrics(56);

    expect(a['count'], 7);
    expect(a['cols'], 4);
    expect(b['count'], 9);
    expect(b['cols'], 5);
    // Dense L56 tubes stay shorter/narrower than L55 but still clear radii.
    expect(b['width']!, lessThan(a['width']!));
    expect(b['topClear']!, greaterThanOrEqualTo(5));
    expect(b['botClear']!, greaterThanOrEqualTo(5));
    expect(b['slot']!, greaterThan(22));
  });
}
