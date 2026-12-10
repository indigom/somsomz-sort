import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';

void main() {
  group('LevelGenerator', () {
    late LevelGenerator generator;
    const engine = GameEngine();

    setUp(() {
      generator = LevelGenerator(seed: 42);
    });

    test('exposes 100 total levels', () {
      expect(LevelConfig.totalLevels, 100);
      expect(LevelGenerator.totalLevels, 100);
    });

    test('level 1 starts with 3 character types', () {
      expect(generator.typeCountForLevel(1), 3);
      final state = generator.generate(1);
      expect(state.targetLoadCount, 3);
      expect(state.activeTypes.length, 3);
      expect(state.capsules.length, generator.capsuleCountForLevel(1));
    });

    test('type count ramps across bands and caps at 8', () {
      expect(generator.typeCountForLevel(10), 3);
      expect(generator.typeCountForLevel(11), 4);
      expect(generator.typeCountForLevel(26), 5);
      expect(generator.typeCountForLevel(41), 6);
      expect(generator.typeCountForLevel(56), 7);
      expect(generator.typeCountForLevel(76), 8);
      expect(generator.typeCountForLevel(100), CharacterType.maxTypes);
      expect(generator.typeCountForLevel(999), CharacterType.maxTypes);

      final late = generator.generate(100);
      expect(late.activeTypes.length, CharacterType.maxTypes);
      expect(late.targetLoadCount, CharacterType.maxTypes);
      expect(late.capsules.length, 8 + 3); // types + empties
    });

    test('capsule count grows with types and empties', () {
      expect(generator.capsuleCountForLevel(1), 5); // 3+2
      expect(generator.capsuleCountForLevel(20), 6); // 4+2
      expect(generator.capsuleCountForLevel(50), 8); // 6+2
      expect(generator.capsuleCountForLevel(80), 11); // 8+3
    });

    test('each type has exactly 4 characters', () {
      for (final level in [1, 25, 50, 100]) {
        final state = generator.generate(level);
        final counts = <CharacterType, int>{};
        for (final c in state.capsules) {
          for (final ch in c.characters) {
            counts[ch] = (counts[ch] ?? 0) + 1;
          }
        }
        for (final entry in counts.entries) {
          expect(
            entry.value,
            Capsule.capacity,
            reason: 'level $level ${entry.key.name}',
          );
        }
      }
    });

    test('levels are generated with empty helper capsules in the layout', () {
      expect(generator.emptyCapsuleCountForLevel(1), 2);
      expect(generator.emptyCapsuleCountForLevel(100), 3);
      // Layout always includes helper slots; scramble may fill them.
      final easy = generator.generate(1);
      expect(easy.capsules.length, 3 + 2);
      final hard = generator.generate(100);
      expect(hard.capsules.length, 8 + 3);
      expect(generator.isPlayable(hard), isTrue);
      expect(hard.capsules.any((c) => c.isComplete), isFalse);
    });

    test('sample of generated levels across 1–100 is playable', () {
      final samples = <int>[
        1, 5, 10, 11, 25, 26, 40, 41, 55, 56, 75, 76, 90, 100,
      ];
      for (final level in samples) {
        final g = LevelGenerator(seed: level * 17);
        final state = g.generate(level);
        expect(
          engine.hasLegalMoves(state.capsules),
          isTrue,
          reason: 'level $level should have a legal move',
        );
        expect(g.isPlayable(state), isTrue);
      }
    });

    test('levels 1–100 never start with a completed capsule and stay solvable',
        () {
      final g = LevelGenerator(seed: 42);
      for (var level = 1; level <= LevelConfig.totalLevels; level++) {
        final state = g.generate(level);
        for (final capsule in state.capsules) {
          expect(
            capsule.isComplete,
            isFalse,
            reason: 'level $level has a completed starting capsule: $capsule',
          );
        }
        expect(
          engine.hasLegalMoves(state.capsules),
          isTrue,
          reason: 'level $level should have a legal forward move',
        );
        expect(
          g.isPlayable(state),
          isTrue,
          reason: 'level $level must remain playable (reverse-scramble)',
        );
      }
    });

    test('generate(level) is deterministic for a fixed seed', () {
      final a = LevelGenerator(seed: 99).generate(37);
      final b = LevelGenerator(seed: 99).generate(37);
      expect(a.capsules, b.capsules);
      expect(a.timerSecondsTotal, b.timerSecondsTotal);
      // Order-independent: generating another level first does not change L37.
      final g = LevelGenerator(seed: 99);
      g.generate(1);
      final c = g.generate(37);
      expect(c.capsules, a.capsules);
    });

    test('timer is half the legacy budget (rounded) and scales with level', () {
      final t1 = generator.timerSecondsForLevel(1);
      final t10 = generator.timerSecondsForLevel(10);
      final t30 = generator.timerSecondsForLevel(30);
      final t50 = generator.timerSecondsForLevel(50);
      final t100 = generator.timerSecondsForLevel(100);
      expect(t1, 28);
      expect(t10, 35);
      expect(t30, 79);
      expect(t50, 109);
      expect(t100, 177);
      expect(t50, greaterThan(t1));
      expect(t100, greaterThan(t50));
    });

    test('scramble depth increases into late bands', () {
      expect(
        generator.scrambleMovesForLevel(100),
        greaterThan(generator.scrambleMovesForLevel(1)),
      );
    });

    test('undo starts available', () {
      final state = generator.generate(2);
      expect(state.undoAvailable, isTrue);
    });
  });
}
