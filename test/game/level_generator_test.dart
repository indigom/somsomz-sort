import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';

void main() {
  group('LevelGenerator', () {
    late LevelGenerator generator;
    const engine = GameEngine();
    const solver = GroupSortSolver();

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
      final easy = generator.generate(1);
      expect(easy.capsules.length, 3 + 2);
      final hard = generator.generate(100);
      expect(hard.capsules.length, 8 + 3);
      expect(hard.capsules.any((c) => c.isComplete), isFalse);
    });

    test('levels 1–100 never start complete and are BFS-solvable', () {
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
        final minMoves = solver.minMoves(
          state.capsules,
          targetLoadCount: state.targetLoadCount,
          maxStates: level <= 40
              ? 120000
              : level <= 75
                  ? 250000
                  : 400000,
        );
        expect(
          minMoves,
          isNotNull,
          reason: 'level $level must be solvable under whole-run rules',
        );
        expect(minMoves!, greaterThan(0));
        for (final move in engine.legalMoves(state.capsules)) {
          expect(move.count, greaterThanOrEqualTo(1));
          expect(move.count, lessThanOrEqualTo(Capsule.capacity));
          // Whole-run: pour count equals source top run.
          expect(
            move.count,
            state.capsules[move.from].topRunLength,
          );
        }
      }
    }, timeout: const Timeout(Duration(minutes: 8)));

    test('generate(level) is deterministic for a fixed seed', () {
      final a = LevelGenerator(seed: 99).generate(37);
      final b = LevelGenerator(seed: 99).generate(37);
      expect(a.capsules, b.capsules);
      expect(a.timerSecondsTotal, b.timerSecondsTotal);
      final g = LevelGenerator(seed: 99);
      g.generate(1);
      final c = g.generate(37);
      expect(c.capsules, a.capsules);
    });

    test('timer scales fairly with level and stays positive', () {
      final t1 = generator.timerSecondsForLevel(1);
      final t50 = generator.timerSecondsForLevel(50);
      final t100 = generator.timerSecondsForLevel(100);
      expect(t1, greaterThanOrEqualTo(50));
      expect(t50, greaterThan(t1));
      expect(t100, greaterThan(t50));
      expect(t100, lessThan(8 * 60));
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
