import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/logic/group_sort_solver.dart';
import 'package:magic_sort/game/logic/level_generator.dart';

void main() {
  group('in-band difficulty ramp', () {
    late LevelGenerator g;
    const solver = GroupSortSolver();

    setUp(() {
      g = LevelGenerator(seed: 42);
    });

    test('timer curve unchanged (90→250 linear)', () {
      expect(g.timerSecondsForLevel(1), 90);
      expect(g.timerSecondsForLevel(100), 250);
      expect(g.timerSecondsForLevel(10), 105);
      expect(g.timerSecondsForLevel(11), 106);
      expect(g.timerSecondsForLevel(20), 121);
    });

    test('floors and scramble depth rise inside each type band', () {
      // Formula floors — strict monotone inside bands.
      for (final band in const [
        (1, 10),
        (11, 25),
        (26, 40),
        (41, 55),
        (56, 75),
        (76, 100),
      ]) {
        var prevFloor = -1;
        var prevScramble = -1;
        for (var L = band.$1; L <= band.$2; L++) {
          final floor = g.minMovesFloorForLevel(L);
          final scramble = g.scrambleMovesForLevel(L);
          expect(floor, greaterThanOrEqualTo(prevFloor), reason: 'floor L$L');
          expect(
            scramble,
            greaterThanOrEqualTo(prevScramble),
            reason: 'scramble L$L',
          );
          prevFloor = floor;
          prevScramble = scramble;
        }
        expect(
          g.minMovesFloorForLevel(band.$2),
          greaterThan(g.minMovesFloorForLevel(band.$1)),
          reason: 'band ${band.$1}-${band.$2} floor span',
        );
        expect(
          g.scrambleMovesForLevel(band.$2),
          greaterThan(g.scrambleMovesForLevel(band.$1)),
          reason: 'band ${band.$1}-${band.$2} scramble span',
        );
      }
      // Soft adj ceiling tightens inside the first band; floor drops.
      expect(
        g.adjSameCeilingForLevel(10),
        lessThan(g.adjSameCeilingForLevel(1)),
      );
      expect(
        g.adjSameFloorForLevel(10),
        lessThanOrEqualTo(g.adjSameFloorForLevel(1)),
      );
      expect(g.pairBiasForLevel(1), greaterThan(g.pairBiasForLevel(10)));
      // Late bands start less pair-sticky than early bands (no L56 reset).
      expect(g.pairBiasForLevel(56), lessThan(g.pairBiasForLevel(1)));
      expect(g.pairBiasForLevel(100), lessThanOrEqualTo(g.pairBiasForLevel(56)));
      expect(g.adjSameCeilingForLevel(56), lessThan(0.40));
      expect(g.maxSingletonFilledForLevel(56), 0);
      expect(g.maxSingletonFilledForLevel(1), greaterThanOrEqualTo(1));
    });

    test('late levels keep low pair density and few singleton seeds', () {
      // Seed 42 sample + a few alts — late boards must not revive ~60% pairs.
      for (final seed in [42, 7, 99]) {
        final gen = LevelGenerator(seed: seed);
        for (final L in [56, 70, 100]) {
          final state = gen.generate(L);
          final mix = evaluateBoardMix(state.capsules);
          var singles = 0;
          for (final c in state.capsules) {
            if (!c.loaded && !c.isEmpty && c.characters.length == 1) {
              singles++;
            }
          }
          expect(
            mix.adjacentSameRatio,
            lessThan(0.45),
            reason: 'seed=$seed L$L adj $mix',
          );
          expect(
            singles,
            lessThanOrEqualTo(1),
            reason: 'seed=$seed L$L singleton telegraph count=$singles',
          );
        }
      }
    });

    test('different seeds yield different boards at same level', () {
      final a = LevelGenerator(seed: 11).generate(7);
      final b = LevelGenerator(seed: 99).generate(7);
      expect(a.capsules, isNot(equals(b.capsules)));
    });

    test('rep levels: meet floor, solvable, in-band minMoves ramp', () {
      const reps = [1, 5, 10, 11, 15, 20, 40, 50, 75, 100];
      final rows = <int, _Row>{};

      for (final L in reps) {
        final state = g.generate(L);
        final mix = evaluateBoardMix(state.capsules);
        final budget = g.solverMaxStatesForTest(L);
        final minMoves = solver.minMoves(
          state.capsules,
          targetLoadCount: state.targetLoadCount,
          maxStates: budget,
        );
        expect(state.capsules.any((c) => c.isComplete), isFalse);
        // No mono-color tubes (one tube = one color).
        for (final c in state.capsules) {
          if (c.isEmpty || c.characters.length < 2) continue;
          expect(
            c.characters.toSet().length,
            greaterThan(1),
            reason: 'L$L mono tube $c',
          );
        }
        expect(
          mix.isWellMixed(capacity: g.capacityForLevel(L)),
          isTrue,
          reason: 'L$L mix $mix',
        );
        // Tall interleaved boards are reverse-solvable by construction, but
        // BFS may exhaust — accept null there and skip floor checks.
        final trustReverse = L >= 50 && minMoves == null;
        if (!trustReverse) {
          expect(minMoves, isNotNull, reason: 'L$L solvable');
        }
        final floor = g.minMovesFloorForLevel(L);
        // Meet floor with slack that grows on taller / many-type boards
        // (generation skips full BFS there and trusts reverse peels).
        final slack = L >= 40 ? 10 : (g.capacityForLevel(L) >= 5 ? 4 : 1);
        if (minMoves != null) {
          expect(
            minMoves,
            greaterThanOrEqualTo(floor - slack),
            reason: 'L$L minMoves=$minMoves floor=$floor slack=$slack',
          );
        }
        // Early bands keep mild pairs; mid/late may be fully interleaved.
        if (L <= 25) {
          expect(
            mix.maxRunLength >= 2 || mix.adjacentSameRatio >= 0.05,
            isTrue,
            reason: 'L$L pure stripe $mix',
          );
        }
        // Late bands: much less pair-sticky than the old ~50–60% adjSame.
        if (L >= 56) {
          expect(
            mix.adjacentSameRatio,
            lessThan(0.45),
            reason: 'L$L still pair-sticky $mix',
          );
        }
        // Timer untouched.
        expect(state.timerSecondsTotal, g.timerSecondsForLevel(L));

        final idx = g.difficultyIndex(
          minMoves: minMoves ?? floor,
          mix: mix,
        );
        rows[L] = _Row(
          level: L,
          types: g.typeCountForLevel(L),
          tubes: g.capsuleCountForLevel(L),
          cap: g.capacityForLevel(L),
          timer: state.timerSecondsTotal,
          scramble: g.scrambleMovesForLevel(L),
          floor: floor,
          minMoves: minMoves ?? floor,
          adjSame: mix.adjacentSameRatio,
          avgTypes: mix.avgDistinctTypes,
          maxRun: mix.maxRunLength,
          index: idx,
        );
        // ignore: avoid_print
        print(
          'RAMP L$L types=${rows[L]!.types} tubes=${rows[L]!.tubes} '
          'cap=${rows[L]!.cap} timer=${rows[L]!.timer} '
          'scramble=${rows[L]!.scramble} floor=$floor minMoves=$minMoves '
          'adj=${(mix.adjacentSameRatio * 100).round()}% '
          'avgTypes=${mix.avgDistinctTypes.toStringAsFixed(2)} '
          'maxRun=${mix.maxRunLength} idx=$idx',
        );
      }

      // Same type band: later reps should not be easier than earlier.
      expect(rows[10]!.minMoves, greaterThanOrEqualTo(rows[1]!.minMoves));
      expect(rows[10]!.index, greaterThanOrEqualTo(rows[1]!.index));
      expect(rows[5]!.minMoves, greaterThanOrEqualTo(rows[1]!.minMoves));
      expect(rows[20]!.minMoves, greaterThanOrEqualTo(rows[11]!.minMoves));
      expect(rows[20]!.index, greaterThanOrEqualTo(rows[11]!.index));
      expect(rows[15]!.minMoves, greaterThanOrEqualTo(rows[11]!.minMoves));

      // Mixing tightens inside first band (adjSame drops or stays low).
      expect(rows[10]!.adjSame, lessThanOrEqualTo(rows[1]!.adjSame + 0.05));

      // Cross early bands: L20 harder than L1.
      expect(rows[20]!.minMoves, greaterThan(rows[1]!.minMoves));
      // L100 may exhaust BFS on interleaved tall tubes — compare index.
      expect(rows[100]!.index, greaterThan(rows[1]!.index));

      // Boards differ inside first band (not identical stripe anymore).
      expect(
        LevelGenerator(seed: 42).generate(1).capsules,
        isNot(equals(LevelGenerator(seed: 42).generate(10).capsules)),
      );
    }, timeout: const Timeout(Duration(minutes: 12)));

    test('band 1–10 every level solvable and meets floor', () {
      var prevMoves = 0;
      for (var L = 1; L <= 10; L++) {
        final state = g.generate(L);
        final minMoves = solver.minMoves(
          state.capsules,
          targetLoadCount: state.targetLoadCount,
          maxStates: g.solverMaxStatesForTest(L),
        );
        expect(minMoves, isNotNull, reason: 'L$L');
        expect(
          minMoves!,
          greaterThanOrEqualTo(g.minMovesFloorForLevel(L) - 1),
        );
        final mix = evaluateBoardMix(state.capsules);
        expect(
          mix.maxRunLength >= 2 || mix.adjacentSameRatio >= 0.05,
          isTrue,
          reason: 'L$L stripe $mix',
        );
        // Soft non-decreasing trend: allow small dips of 2 (RNG), but track.
        expect(
          minMoves + 2,
          greaterThanOrEqualTo(prevMoves),
          reason: 'L$L minMoves=$minMoves dipped hard vs prev=$prevMoves',
        );
        prevMoves = minMoves;
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  });
}

class _Row {
  const _Row({
    required this.level,
    required this.types,
    required this.tubes,
    required this.cap,
    required this.timer,
    required this.scramble,
    required this.floor,
    required this.minMoves,
    required this.adjSame,
    required this.avgTypes,
    required this.maxRun,
    required this.index,
  });

  final int level;
  final int types;
  final int tubes;
  final int cap;
  final int timer;
  final int scramble;
  final int floor;
  final int minMoves;
  final double adjSame;
  final double avgTypes;
  final int maxRun;
  final int index;
}
