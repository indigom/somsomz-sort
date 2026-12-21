import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/board_shuffle.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';

GameState _board(List<Capsule> capsules, {int target = 2}) {
  return GameState(
    level: 1,
    capsules: capsules,
    timerSecondsRemaining: 40,
    timerSecondsTotal: 90,
    loadedCount: capsules.where((c) => c.loaded).length,
    targetLoadCount: target,
    undoAvailable: false,
  );
}

void main() {
  test('shuffle keeps tube fill heights and the character multiset', () {
    final state = _board(const [
      Capsule(
        characters: [
          CharacterType.aqua,
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.coral,
        ],
      ),
      Capsule(
        characters: [
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.coral,
          CharacterType.aqua,
        ],
      ),
      Capsule(),
    ]);

    final next = BoardShuffle(random: Random(7)).shuffle(state);
    expect(next, isNotNull);
    expect(next!.capsules, hasLength(3));
    expect(
      next.capsules.map((c) => c.characters.length).toList(),
      [4, 4, 0],
    );
    expect(next.capsules.map((c) => c.capacity).toList(), [4, 4, 4]);

    List<CharacterType> bag(GameState s) => [
          for (final c in s.capsules) ...c.characters,
        ]..sort((a, b) => a.index.compareTo(b.index));
    expect(bag(next), bag(state));
    expect(next.timerSecondsRemaining, 40);
    expect(next.capsules, isNot(equals(state.capsules)));
    expect(next.capsules.any((c) => c.isComplete), isFalse);
  });

  test('shuffle changes a generated level and keeps fill heights', () {
    final generated = LevelGenerator(seed: 4).generate(1);
    final next = BoardShuffle(random: Random(11)).shuffle(generated);
    expect(next, isNotNull);
    expect(
      next!.capsules.map((c) => c.characters.length).toList(),
      generated.capsules.map((c) => c.characters.length).toList(),
    );
    expect(next.capsules.any((c) => c.isComplete), isFalse);
    expect(
      next.capsules.map((c) => c.characters.join(',')).join('|'),
      isNot(generated.capsules.map((c) => c.characters.join(',')).join('|')),
    );
  });

  test('tall boards shuffle without a solver search', () {
    final generated = LevelGenerator(seed: 9).generate(75);
    final sw = Stopwatch()..start();
    final next = BoardShuffle(random: Random(2)).shuffle(generated);
    sw.stop();
    expect(next, isNotNull);
    expect(sw.elapsedMilliseconds, lessThan(500));
    expect(
      next!.capsules.map((c) => c.characters.length).toList(),
      generated.capsules.map((c) => c.characters.length).toList(),
    );
    expect(next.capsules.any((c) => c.isComplete), isFalse);

    List<CharacterType> bag(GameState s) => [
          for (final c in s.capsules) ...c.characters,
        ]..sort((a, b) => a.index.compareTo(b.index));
    expect(bag(next), bag(generated));
  });

  test('shuffle leaves loaded tubes empty', () {
    final state = _board(
      const [
        Capsule(characters: [], loaded: true),
        Capsule(
          characters: [
            CharacterType.lime,
            CharacterType.rose,
            CharacterType.lime,
            CharacterType.rose,
          ],
        ),
        Capsule(
          characters: [
            CharacterType.rose,
            CharacterType.lime,
            CharacterType.rose,
            CharacterType.lime,
          ],
        ),
        Capsule(),
      ],
      target: 3,
    );

    final next = BoardShuffle(random: Random(3)).shuffle(state);
    expect(next, isNotNull);
    expect(next!.capsules[0].loaded, isTrue);
    expect(next.capsules[0].characters, isEmpty);
    expect(next.loadedCount, 1);
  });
}
