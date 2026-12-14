import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/fx/character_jump.dart';

void main() {
  group('CapsuleLoadFxTiming', () {
    test('celebrate window is 0.8–1.2s', () {
      final ms = CapsuleLoadFxTiming.celebrate.inMilliseconds;
      expect(ms, greaterThanOrEqualTo(800));
      expect(ms, lessThanOrEqualTo(1200));
    });

    test('haul uses crane timeline', () {
      expect(CapsuleLoadFxTiming.haul, CraneTimeline.total);
    });
  });

  group('CharacterJumpTiming', () {
    test('jump is short', () {
      expect(
        CharacterJumpTiming.duration.inMilliseconds,
        lessThanOrEqualTo(400),
      );
      expect(
        CharacterJumpTiming.duration.inMilliseconds,
        greaterThanOrEqualTo(180),
      );
    });

    test('arc peaks near mid-flight', () {
      expect(characterJumpArc(0), 0);
      expect(characterJumpArc(1), 0);
      expect(characterJumpArc(0.5), closeTo(1, 0.01));
    });
  });
}
