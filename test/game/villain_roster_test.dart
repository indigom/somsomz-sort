import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/villains/villain_roster.dart';

void main() {
  group('villainsForLevel', () {
    List<int> nums(int level) =>
        villainsForLevel(level).map((v) => v.number).toList();

    test('user-specified early bands', () {
      expect(nums(1), [1]);
      expect(nums(5), [1]);
      expect(nums(6), [1, 2]);
      expect(nums(10), [1, 2]);
      expect(nums(11), [2, 3]);
      expect(nums(15), [2, 3]);
      expect(nums(16), [3, 4]);
      expect(nums(20), [3, 4]);
      expect(nums(21), [1, 3]);
      expect(nums(25), [1, 3]);
    });

    test('mid growth and plateau through L89', () {
      expect(nums(26), [2, 4]);
      expect(nums(31), [1, 4]);
      expect(nums(36), [1, 2, 3]);
      expect(nums(41), [2, 3, 4]);
      expect(nums(51), [1, 2, 4]);
      expect(nums(56), [1, 2, 3, 4]);
      expect(nums(89), [1, 2, 3, 4]);
      expect(nums(89), isNot(contains(5)));
    });

    test('L90–99 boss progressive then L100 all with boss leading', () {
      expect(nums(90), [5]);
      expect(nums(91), [5, 1]);
      expect(nums(92), [5, 1, 2]);
      expect(nums(93), [5, 1, 2, 3]);
      expect(nums(94), [5, 1, 2, 3, 4]);
      expect(nums(99), [5, 1, 2, 3, 4]);
      expect(nums(100), [5, 1, 2, 3, 4]);
      expect(villainsForLevel(100).first, VillainId.v5);
    });

    test('every level 1–100 returns a non-empty roster of unique ids', () {
      for (var L = 1; L <= 100; L++) {
        final roster = villainsForLevel(L);
        expect(roster, isNotEmpty, reason: 'L$L');
        expect(roster.toSet().length, roster.length, reason: 'L$L dupes');
        for (final id in roster) {
          expect(id.number, inInclusiveRange(1, 5), reason: 'L$L $id');
        }
      }
    });
  });
}
