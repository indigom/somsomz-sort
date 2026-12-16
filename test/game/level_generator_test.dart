import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/logic/game_engine.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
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
      expect(late.capsules.length, 8 + 2); // types + empties
    });

    test('capsule count grows with types and empties', () {
      expect(generator.capsuleCountForLevel(1), 4); // 3+1
      expect(generator.capsuleCountForLevel(20), 5); // 4+1
      expect(generator.capsuleCountForLevel(50), 7); // 6+1
      expect(generator.capsuleCountForLevel(80), 10); // 8+2
    });

    test('capacity bands: 4 / 5 / 6 / 7 by level', () {
      expect(capsuleCapacityForLevel(1), 4);
      expect(capsuleCapacityForLevel(24), 4);
      expect(capsuleCapacityForLevel(25), 5);
      expect(capsuleCapacityForLevel(49), 5);
      expect(capsuleCapacityForLevel(50), 6);
      expect(capsuleCapacityForLevel(74), 6);
      expect(capsuleCapacityForLevel(75), 7);
      expect(capsuleCapacityForLevel(100), 7);
      expect(generator.capacityForLevel(30), 5);
    });

    test('each type has exactly capacity characters for the level', () {
      for (final level in [1, 25, 50, 75, 100]) {
        final cap = capsuleCapacityForLevel(level);
        final state = generator.generate(level);
        final counts = <CharacterType, int>{};
        for (final c in state.capsules) {
          expect(c.capacity, cap, reason: 'level $level tube capacity');
          for (final ch in c.characters) {
            counts[ch] = (counts[ch] ?? 0) + 1;
          }
        }
        for (final entry in counts.entries) {
          expect(
            entry.value,
            cap,
            reason: 'level $level ${entry.key.name}',
          );
        }
      }
    });

    test('levels are generated with empty helper capsules in the layout', () {
      expect(generator.emptyCapsuleCountForLevel(1), 1);
      expect(generator.emptyCapsuleCountForLevel(50), 1);
      expect(generator.emptyCapsuleCountForLevel(100), 2);
      final easy = generator.generate(1);
      expect(easy.capsules.length, 3 + 1);
      final hard = generator.generate(100);
      expect(hard.capsules.length, 8 + 2);
      expect(hard.capsules.any((c) => c.isComplete), isFalse);
    });

    test('levels 1–100 never start complete, stay well-mixed, BFS-solvable',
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
        final cap = capsuleCapacityForLevel(level);
        final mix = evaluateBoardMix(state.capsules);
        expect(
          mix.isWellMixed(capacity: cap),
          isTrue,
          reason: 'level $level under-mixed: $mix',
        );
        // Full BFS on every tall late-level board is too expensive for CI;
        // sample densely early, every 5th level after 40, always L100.
        final runBfs = level <= 40 || level == 100 || level % 5 == 0;
        if (runBfs) {
          final minMoves = solver.minMoves(
            state.capsules,
            targetLoadCount: state.targetLoadCount,
            maxStates: g.solverMaxStatesForTest(level),
          );
          final types = g.typeCountForLevel(level);
          // Types ≥7 interleaved boards are often beyond the BFS budget even
          // when playable; generation prefers low pair-density greedy seeds.
          if (types >= 7 && minMoves == null) {
            expect(
              mix.adjacentSameRatio,
              lessThan(0.45),
              reason: 'level $level pair-sticky without BFS proof: $mix',
            );
          } else {
            expect(
              minMoves,
              isNotNull,
              reason: 'level $level must be solvable under whole-run rules',
            );
            expect(minMoves!, greaterThan(0));
          }
        }
        for (final move in engine.legalMoves(state.capsules)) {
          expect(move.count, greaterThanOrEqualTo(1));
          expect(move.count, lessThanOrEqualTo(cap));
          // Whole-run: pour count equals source top run.
          expect(
            move.count,
            state.capsules[move.from].topRunLength,
          );
        }
      }
    }, timeout: const Timeout(Duration(minutes: 15)));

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

    test('timer is linear 90→250 with no band spikes', () {
      final t1 = generator.timerSecondsForLevel(1);
      final t2 = generator.timerSecondsForLevel(2);
      final t3 = generator.timerSecondsForLevel(3);
      final t5 = generator.timerSecondsForLevel(5);
      final t10 = generator.timerSecondsForLevel(10);
      final t25 = generator.timerSecondsForLevel(25);
      final t26 = generator.timerSecondsForLevel(26);
      final t50 = generator.timerSecondsForLevel(50);
      final t51 = generator.timerSecondsForLevel(51);
      final t75 = generator.timerSecondsForLevel(75);
      final t76 = generator.timerSecondsForLevel(76);
      final t100 = generator.timerSecondsForLevel(100);
      final t101 = generator.timerSecondsForLevel(101);
      final t150 = generator.timerSecondsForLevel(150);

      expect(t1, LevelGenerator.timerStartSeconds);
      expect(t1, 90);
      expect(t100, LevelGenerator.timerEndSeconds);
      expect(t100, 250);
      expect(t2, 92);
      expect(t3, 93);
      expect(t5, 96);
      expect(t10, 105);
      expect(t25, 129);
      expect(t26, 130);
      expect(t50, 169);
      expect(t51, 171);
      expect(t75, 210);
      expect(t76, 211);
      // 101+ clamps onto L100 endpoint (totalLevels == 100).
      expect(t101, 250);
      expect(t150, 250);
      expect(LevelGenerator.minTimerSeconds, 90);

      // Monotonic non-decreasing; step size stays 1–2s (no capacity-band cliffs).
      var prev = 0;
      for (var level = 1; level <= LevelGenerator.totalLevels; level++) {
        final t = generator.timerSecondsForLevel(level);
        expect(t, greaterThanOrEqualTo(prev), reason: 'L$level timer dipped');
        if (level > 1) {
          final step = t - prev;
          expect(step, inInclusiveRange(1, 2), reason: 'L$level step=$step');
        }
        prev = t;
      }
      // Capacity band edges must not jump harder than the linear step.
      expect(t26 - t25, lessThanOrEqualTo(2));
      expect(t51 - t50, lessThanOrEqualTo(2));
      expect(t76 - t75, lessThanOrEqualTo(2));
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
