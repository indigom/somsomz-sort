import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';

void main() {
  group('LevelGenerator', () {
    late LevelGenerator generator;
    const engine = GameEngine();

    setUp(() {
      generator = LevelGenerator(random: Random(42));
    });

    test('level 1 starts with 3 character types', () {
      expect(generator.typeCountForLevel(1), 3);
      final state = generator.generate(1);
      expect(state.targetLoadCount, 3);
      expect(state.activeTypes.length, 3);
    });

    test('type count grows and caps at 8', () {
      expect(generator.typeCountForLevel(6), 8);
      expect(generator.typeCountForLevel(99), CharacterType.maxTypes);
      final state = generator.generate(10);
      expect(state.activeTypes.length, CharacterType.maxTypes);
      expect(state.targetLoadCount, CharacterType.maxTypes);
    });

    test('each type has exactly 4 characters', () {
      final state = generator.generate(4);
      final counts = <CharacterType, int>{};
      for (final c in state.capsules) {
        for (final ch in c.characters) {
          counts[ch] = (counts[ch] ?? 0) + 1;
        }
      }
      for (final entry in counts.entries) {
        expect(entry.value, Capsule.capacity, reason: entry.key.name);
      }
    });

    test('includes empty capsules', () {
      final state = generator.generate(1);
      expect(state.capsules.any((c) => c.isEmpty), isTrue);
    });

    test('generated level is playable (has a legal move)', () {
      for (var level = 1; level <= 8; level++) {
        final g = LevelGenerator(random: Random(level * 17));
        final state = g.generate(level);
        expect(
          engine.hasLegalMoves(state.capsules),
          isTrue,
          reason: 'level $level should have a legal move',
        );
        expect(g.isPlayable(state), isTrue);
      }
    });

    test('timer scales with level', () {
      final t1 = generator.timerSecondsForLevel(1);
      final t5 = generator.timerSecondsForLevel(5);
      expect(t5, greaterThan(t1));
      expect(t1, greaterThan(0));
    });

    test('undo starts available', () {
      final state = generator.generate(2);
      expect(state.undoAvailable, isTrue);
    });
  });
}
