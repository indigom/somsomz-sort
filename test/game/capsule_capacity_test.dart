import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/models/move.dart';

void main() {
  group('capsuleCapacityForLevel', () {
    test('bands match L1–24=4, 25–49=5, 50–74=6, 75–100=7', () {
      for (var L = 1; L <= 24; L++) {
        expect(capsuleCapacityForLevel(L), 4);
      }
      for (var L = 25; L <= 49; L++) {
        expect(capsuleCapacityForLevel(L), 5);
      }
      for (var L = 50; L <= 74; L++) {
        expect(capsuleCapacityForLevel(L), 6);
      }
      for (var L = 75; L <= 100; L++) {
        expect(capsuleCapacityForLevel(L), 7);
      }
    });
  });

  group('capacity-aware rules', () {
    const engine = GameEngine();

    test('whole-run rejected when dest freeSlots < run (cap 5)', () {
      final capsules = [
        const Capsule(
          capacity: 5,
          characters: [
            CharacterType.coral,
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
          ],
        ),
        const Capsule(
          capacity: 5,
          characters: [
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
          ],
        ),
      ];
      // Dest has 1 free slot; aqua run is 3 → illegal.
      expect(engine.canMove(capsules, 0, 1), isFalse);
    });

    test('complete requires capacity fill of same type', () {
      const almost = Capsule(
        capacity: 5,
        characters: [
          CharacterType.aqua,
          CharacterType.aqua,
          CharacterType.aqua,
          CharacterType.aqua,
        ],
      );
      expect(almost.isComplete, isFalse);
      final full = Capsule.filledForLevel(25, CharacterType.aqua);
      expect(full.capacity, 5);
      expect(full.isComplete, isTrue);
    });

    test('applyMove seals capacity-6 complete', () {
      final state = GameState(
        level: 50,
        capsules: [
          const Capsule(
            capacity: 6,
            characters: [
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          const Capsule(
            capacity: 6,
            characters: [CharacterType.aqua],
          ),
          Capsule.emptyForLevel(50),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      );
      final next = engine.applyMove(state, const Move(1, 0, count: 1));
      expect(next, isNotNull);
      expect(next!.capsules[0].isComplete, isTrue);
      expect(next.capsules[0].characters, hasLength(6));
    });
  });
}
