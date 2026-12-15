import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/fx/character_land.dart';

void main() {
  group('CharacterLandTiming', () {
    test('settle window is short and soft (300–450ms)', () {
      final ms = CharacterLandTiming.duration.inMilliseconds;
      expect(ms, greaterThanOrEqualTo(300));
      expect(ms, lessThanOrEqualTo(450));
    });
  });

  group('characterLandDeform', () {
    test('starts squashed on impact then settles to identity', () {
      final impact = characterLandDeform(0);
      expect(impact.scaleY, lessThan(1));
      expect(impact.scaleX, greaterThan(1));

      final mid = characterLandDeform(0.28);
      // Rebound stretch after the first squash.
      expect(mid.scaleY, greaterThan(impact.scaleY));

      final end = characterLandDeform(1);
      expect(end.scaleX, closeTo(1, 0.02));
      expect(end.scaleY, closeTo(1, 0.02));
      expect(end.dyNorm.abs(), lessThan(0.02));
    });

    test('amplitude stays subtle', () {
      for (var i = 0; i <= 20; i++) {
        final d = characterLandDeform(i / 20);
        expect(d.scaleY, inInclusiveRange(0.82, 1.18));
        expect(d.scaleX, inInclusiveRange(0.82, 1.18));
      }
    });
  });
}
