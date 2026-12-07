import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/models/move.dart';

GameState _state(List<Capsule> capsules, {int target = 2}) {
  return GameState(
    level: 1,
    capsules: capsules,
    timerSecondsRemaining: 60,
    timerSecondsTotal: 60,
    loadedCount: 0,
    targetLoadCount: target,
    undoAvailable: true,
  );
}

void main() {
  const engine = GameEngine();

  group('canMove', () {
    test('allows move onto empty capsule', () {
      final capsules = [
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(),
      ];
      expect(engine.canMove(capsules, 0, 1), isTrue);
    });

    test('allows move onto same type top', () {
      final capsules = [
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(characters: [CharacterType.aqua]),
      ];
      expect(engine.canMove(capsules, 0, 1), isTrue);
    });

    test('rejects move onto different type', () {
      final capsules = [
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(characters: [CharacterType.coral]),
      ];
      expect(engine.canMove(capsules, 0, 1), isFalse);
    });

    test('rejects move onto full capsule', () {
      final capsules = [
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(
          characters: [
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
          ],
        ),
      ];
      // Full same-type is still full → cannot move onto it before load step.
      expect(engine.canMove(capsules, 0, 1), isFalse);
    });

    test('rejects empty source', () {
      final capsules = [
        const Capsule(),
        const Capsule(characters: [CharacterType.aqua]),
      ];
      expect(engine.canMove(capsules, 0, 1), isFalse);
    });
  });

  group('applyMove', () {
    test('pours one character and updates stacks', () {
      final state = _state([
        const Capsule(characters: [CharacterType.coral, CharacterType.aqua]),
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(),
      ]);
      final next = engine.applyMove(state, const Move(0, 1))!;
      expect(next.capsules[0].characters, [CharacterType.coral]);
      expect(next.capsules[1].characters, [
        CharacterType.aqua,
        CharacterType.aqua,
      ]);
      expect(next.outcome, LevelOutcome.playing);
    });

    test('loads completed capsule onto rocket', () {
      final state = _state([
        const Capsule(
          characters: [
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
          ],
        ),
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(
          characters: [
            CharacterType.coral,
            CharacterType.coral,
            CharacterType.coral,
            CharacterType.coral,
          ],
        ),
      ], target: 2);

      // Completing coral first via generator-style board: mark coral already complete
      // by applying a move that fills aqua.
      // Start with coral already needing load detection on apply of aqua fill:
      var current = state;
      // Manually complete coral by re-building with almost-full coral moved:
      current = _state([
        const Capsule(
          characters: [
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.aqua,
          ],
        ),
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(
          characters: [
            CharacterType.coral,
            CharacterType.coral,
            CharacterType.coral,
          ],
        ),
        const Capsule(characters: [CharacterType.coral]),
      ], target: 2);

      final afterCoral = engine.applyMove(current, const Move(3, 2))!;
      expect(afterCoral.capsules[2].loaded, isTrue);
      expect(afterCoral.loadedCount, 1);
      expect(afterCoral.outcome, LevelOutcome.playing);

      final afterAqua = engine.applyMove(afterCoral, const Move(1, 0))!;
      expect(afterAqua.capsules[0].loaded, isTrue);
      expect(afterAqua.loadedCount, 2);
      expect(afterAqua.outcome, LevelOutcome.won);
    });

    test('detects dead-end with no legal moves', () {
      // Two single different tops, both non-empty, no empties, neither full match.
      final state = _state([
        const Capsule(
          characters: [
            CharacterType.aqua,
            CharacterType.coral,
          ],
        ),
        const Capsule(
          characters: [
            CharacterType.coral,
            CharacterType.aqua,
          ],
        ),
      ], target: 2);

      // No legal moves from the start.
      expect(engine.hasLegalMoves(state.capsules), isFalse);

      // Force a "move attempt" path: tick doesn't set dead-end; selection won't move.
      // Dead-end is flagged after a successful move leaves no options.
      // Construct a board that becomes dead after one pour:
      final playable = _state([
        const Capsule(characters: [CharacterType.aqua, CharacterType.coral]),
        const Capsule(),
        const Capsule(characters: [CharacterType.lime]),
      ], target: 3);

      final next = engine.applyMove(playable, const Move(0, 1))!;
      // After moving coral to empty: aqua alone, coral alone, lime alone — still
      // can move any onto empties? empty was filled. All different tops, no empty.
      // Capsules: [aqua], [coral], [lime] → no legal moves, remaining chars → fail.
      expect(engine.hasLegalMoves(next.capsules), isFalse);
      expect(next.outcome, LevelOutcome.failedDeadEnd);
    });
  });

  group('tickTimer', () {
    test('fails when time reaches zero', () {
      final state = _state([
        const Capsule(characters: [CharacterType.aqua]),
      ]).copyWith(timerSecondsRemaining: 1);
      final next = engine.tickTimer(state);
      expect(next.timerSecondsRemaining, 0);
      expect(next.outcome, LevelOutcome.failedTimeout);
    });
  });

  group('selectCapsule', () {
    test('select then target performs move', () {
      var state = _state([
        const Capsule(characters: [CharacterType.aqua]),
        const Capsule(),
      ]);
      state = engine.selectCapsule(state, 0);
      expect(state.selectedIndex, 0);
      state = engine.selectCapsule(state, 1);
      expect(state.capsules[1].characters, [CharacterType.aqua]);
      expect(state.selectedIndex, isNull);
    });
  });
}
