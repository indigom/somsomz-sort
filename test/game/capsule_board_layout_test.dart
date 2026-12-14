import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/capsule_board_layout.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

void main() {
  group('CapsuleRowSplit', () {
    test('balances two rows with top getting the extra', () {
      expect(_pair(0), (0, 0));
      expect(_pair(1), (1, 0));
      expect(_pair(2), (1, 1));
      expect(_pair(3), (2, 1));
      expect(_pair(4), (2, 2));
      expect(_pair(5), (3, 2));
      expect(_pair(6), (3, 3));
      expect(_pair(7), (4, 3));
      expect(_pair(8), (4, 4));
      expect(_pair(9), (5, 4));
      expect(_pair(10), (5, 5));
      expect(_pair(11), (6, 5));
    });

    test('covers every count used by levels 1–100', () {
      final gen = LevelGenerator();
      for (var level = 1; level <= 100; level++) {
        final count = gen.capsuleCountForLevel(level);
        final split = CapsuleRowSplit.forCount(count);
        expect(split.topCount + split.bottomCount, count);
        expect(split.topCount, greaterThanOrEqualTo(split.bottomCount));
        expect(split.topCount - split.bottomCount, lessThanOrEqualTo(1));
      }
    });
  });

  group('computeCapsuleBoardLayout', () {
    const phoneNarrow = SizeLike(360, 520); // board area after HUD/rocket
    const phoneTall = SizeLike(390, 640);
    const tabletWide = SizeLike(700, 720);

    test('large capsules when few tubes on a roomy board', () {
      final m = computeCapsuleBoardLayout(
        capsuleCount: 4,
        maxWidth: phoneTall.width,
        maxHeight: phoneTall.height,
      );
      expect(m.split.topCount, 2);
      expect(m.split.bottomCount, 2);
      expect(m.capsuleWidth, greaterThanOrEqualTo(60));
      expect(m.capsuleHeight, greaterThan(m.capsuleWidth * 2.5));
      expect(m.characterSize, greaterThan(30));
    });

    test('5 capsules → 3+2 and still large on early-level space', () {
      final m = computeCapsuleBoardLayout(
        capsuleCount: 5,
        maxWidth: phoneTall.width,
        maxHeight: phoneTall.height,
      );
      expect(m.split.topCount, 3);
      expect(m.split.bottomCount, 2);
      expect(m.capsuleWidth, greaterThanOrEqualTo(56));
    });

    test('6 capsules → 3+3', () {
      final m = computeCapsuleBoardLayout(
        capsuleCount: 6,
        maxWidth: phoneNarrow.width,
        maxHeight: phoneNarrow.height,
      );
      expect(m.split.topCount, 3);
      expect(m.split.bottomCount, 3);
      _assertFits(m, phoneNarrow);
    });

    test('max level count (10) shrinks but keeps min tap width', () {
      final gen = LevelGenerator();
      final maxCount = gen.capsuleCountForLevel(100);
      expect(maxCount, 10);

      final m = computeCapsuleBoardLayout(
        capsuleCount: maxCount,
        maxWidth: phoneNarrow.width,
        maxHeight: phoneNarrow.height,
      );
      expect(m.split.topCount, 5);
      expect(m.split.bottomCount, 5);
      expect(m.capsuleWidth, greaterThanOrEqualTo(36));
      expect(m.capsuleWidth, lessThanOrEqualTo(78));
      _assertFits(m, phoneNarrow);
    });

    test('scales smoothly across screen sizes for densest board', () {
      final narrow = computeCapsuleBoardLayout(
        capsuleCount: 10,
        maxWidth: phoneNarrow.width,
        maxHeight: phoneNarrow.height,
      );
      final wide = computeCapsuleBoardLayout(
        capsuleCount: 10,
        maxWidth: tabletWide.width,
        maxHeight: tabletWide.height,
      );
      expect(wide.capsuleWidth, greaterThanOrEqualTo(narrow.capsuleWidth));
      expect(wide.characterSize, greaterThanOrEqualTo(narrow.characterSize));
      _assertFits(narrow, phoneNarrow);
      _assertFits(wide, tabletWide);
    });

    test('rows never exceed available width/height budgets', () {
      for (final size in [phoneNarrow, phoneTall, tabletWide]) {
        for (final count in [4, 5, 6, 7, 8, 10, 11]) {
          final m = computeCapsuleBoardLayout(
            capsuleCount: count,
            maxWidth: size.width,
            maxHeight: size.height,
          );
          _assertFits(m, size);
        }
      }
    });
  });
}

(int, int) _pair(int count) {
  final s = CapsuleRowSplit.forCount(count);
  return (s.topCount, s.bottomCount);
}

class SizeLike {
  const SizeLike(this.width, this.height);
  final double width;
  final double height;
}

void _assertFits(CapsuleBoardMetrics m, SizeLike size) {
  final cols = m.split.widestRowCount;
  final rows = m.split.rowCount;
  final totalW = m.capsuleWidth * cols + m.gap * (cols - 1);
  final totalH = m.capsuleHeight * rows + m.gap * (rows - 1);
  // Allow tiny float slack.
  expect(totalW, lessThanOrEqualTo(size.width + 0.75));
  expect(totalH, lessThanOrEqualTo(size.height + 0.75));
}
