import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';

void main() {
  const solver = GroupSortSolver();
  const engine = GameEngine();

  test('already solved board needs 0 moves', () {
    final capsules = [
      Capsule(characters: List.filled(4, CharacterType.coral)),
      Capsule(characters: List.filled(4, CharacterType.aqua)),
      const Capsule(),
    ];
    expect(solver.minMoves(capsules, targetLoadCount: 2), 0);
  });

  test('simple one-pour completion is solvable', () {
    final capsules = [
      const Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.coral,
        ],
      ),
      const Capsule(characters: [CharacterType.coral]),
      const Capsule(),
    ];
    expect(engine.pourCount(capsules, 1, 0), 1);
    expect(solver.minMoves(capsules, targetLoadCount: 1), 1);
  });

  test('rejects board with no legal whole-run moves', () {
    final capsules = [
      const Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.aqua,
        ],
      ),
      const Capsule(
        characters: [
          CharacterType.lime,
          CharacterType.aqua,
          CharacterType.aqua,
        ],
      ),
      const Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.lime,
        ],
      ),
    ];
    expect(engine.hasLegalMoves(capsules), isFalse);
    expect(solver.minMoves(capsules, targetLoadCount: 3), isNull);
  });

  test('whole-run merge across empty is solvable', () {
    // Valid 4-of-each inventory: aqua×4, coral×4, lime×4.
    final capsules = [
      const Capsule(
        characters: [
          CharacterType.lime,
          CharacterType.aqua,
          CharacterType.aqua,
        ],
      ),
      const Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.aqua,
        ],
      ),
      const Capsule(
        characters: [
          CharacterType.lime,
          CharacterType.lime,
          CharacterType.lime,
        ],
      ),
      const Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.coral,
        ],
      ),
      const Capsule(),
      const Capsule(),
    ];
    final moves = solver.minMoves(capsules, targetLoadCount: 3);
    expect(moves, isNotNull);
    expect(moves!, greaterThan(0));
  });
}
