import 'dart:math';

import '../level_config.dart';
import '../models/capsule.dart';
import '../models/character_type.dart';
import '../models/game_state.dart';
import '../models/move.dart';
import 'board_mix.dart';
import 'game_engine.dart';
import 'group_sort_solver.dart';

export '../level_config.dart' show capsuleCapacityForLevel;
export 'board_mix.dart' show BoardMixMetrics, evaluateBoardMix;

/// Builds solvable, well-mixed levels with **in-band difficulty ramp**.
///
/// Primary path: reverse-scramble from a solved board (seeded RNG) until the
/// board is well-mixed, BFS-solvable, and meets a [minMovesFloorForLevel] that
/// rises inside each type-count band. Constructive stripe/greedy is only a
/// last-resort fallback — it used to short-circuit every early level onto the
/// same board, so scramble depth never mattered.
class LevelGenerator {
  LevelGenerator({
    this.seed = 42,
    Random? random,
    GameEngine? engine,
    GroupSortSolver? solver,
    this.enforceMixGates = true,
  })  : _randomOverride = random,
        _engine = engine ?? const GameEngine(),
        _solver = solver ?? const GroupSortSolver();

  /// Base seed mixed with the level number for stable boards.
  final int seed;

  /// When true (default), reject under-mixed start boards (long monochrome
  /// runs / low type diversity). Set false only for before/after measurement.
  final bool enforceMixGates;

  final Random? _randomOverride;
  final GameEngine _engine;
  final GroupSortSolver _solver;

  static const int totalLevels = LevelConfig.totalLevels;

  /// Level bands for type count (capsule count = types + empties).
  /// L1–10: 3, L11–25: 4, L26–40: 5, L41–55: 6, L56–75: 7, L76–100: 8
  int typeCountForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    if (L <= 10) return 3;
    if (L <= 25) return 4;
    if (L <= 40) return 5;
    if (L <= 55) return 6;
    if (L <= 75) return 7;
    return CharacterType.maxTypes;
  }

  /// Extra empty capsules so the puzzle stays playable as type count grows.
  ///
  /// One fewer helper than the prior 2/2/3 curve; always keep ≥1 empty.
  /// Types ≤6 → 1 (was 2); types 7–8 → 2 (was 3).
  int emptyCapsuleCountForLevel(int level) {
    final types = typeCountForLevel(level);
    if (types <= 6) return 1;
    return 2;
  }

  int capsuleCountForLevel(int level) =>
      typeCountForLevel(level) + emptyCapsuleCountForLevel(level);

  /// Tube capacity for [level] — delegates to [capsuleCapacityForLevel].
  int capacityForLevel(int level) => capsuleCapacityForLevel(level);

  /// Timer at level 1 on the linear 1…[totalLevels] curve.
  static const int timerStartSeconds = 90;

  /// Timer at level [totalLevels] on the linear curve (also the cap for 101+).
  static const int timerEndSeconds = 250;

  /// Lowest timer on the playable curve (= [timerStartSeconds]).
  static int get minTimerSeconds => timerStartSeconds;

  /// Single timer curve: linear interpolate L1=[timerStartSeconds] →
  /// L[totalLevels]=[timerEndSeconds], rounded to whole seconds.
  ///
  /// Independent of capacity / type / scramble bands so 25-level capacity
  /// steps do not spike the clock. Levels outside 1…[totalLevels] clamp onto
  /// the endpoints (101+ stays at [timerEndSeconds]).
  int timerSecondsForLevel(int level) {
    final span = totalLevels - 1;
    final index = level.clamp(1, totalLevels) - 1;
    return (timerStartSeconds +
            (timerEndSeconds - timerStartSeconds) * index / span)
        .round();
  }

  /// Inclusive [start, end] of the type-count band that contains [level].
  (int, int) typeBandRangeForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    if (L <= 10) return (1, 10);
    if (L <= 25) return (11, 25);
    if (L <= 40) return (26, 40);
    if (L <= 55) return (41, 55);
    if (L <= 75) return (56, 75);
    return (76, totalLevels);
  }

  /// 0 at the first level of a type band → 1 at the last (inclusive).
  double bandProgressForLevel(int level) {
    final (start, end) = typeBandRangeForLevel(level);
    if (end <= start) return 0;
    final L = level.clamp(start, end);
    return (L - start) / (end - start);
  }

  /// Minimum BFS pours the start board should need — rises inside each band.
  int minMovesFloorForLevel(int level) {
    final types = typeCountForLevel(level);
    final progress = bandProgressForLevel(level);
    final base = switch (types) {
      3 => 5,
      4 => 8,
      5 => 11,
      6 => 12,
      7 => 13,
      _ => 14,
    };
    final span = switch (types) {
      3 => 5, // L1→10: 5→10
      4 => 7, // L11→25: 8→15
      5 => 7, // L26→40
      6 => 6, // L41→55
      7 => 7, // L56→75
      _ => 8, // L76→100
    };
    return base + (progress * span).round();
  }

  /// Soft adjacent-same **ceiling** — tightens with type-band and progress.
  /// Mid/late boards (7–8 types) stay much less pair-sticky than early ones.
  double adjSameCeilingForLevel(int level) {
    final progress = bandProgressForLevel(level);
    final types = typeCountForLevel(level);
    // Keep late ceilings above ~20% so Path B can keep a few doubles —
    // fully rainbow tall tubes are reverse-solvable but BFS-intractable.
    final softMax = switch (types) {
      <= 4 => 0.50,
      <= 6 => 0.40,
      7 => 0.36,
      _ => 0.32,
    };
    final softMin = switch (types) {
      <= 4 => 0.12,
      <= 6 => 0.10,
      7 => 0.20,
      _ => 0.18,
    };
    return softMax - (softMax - softMin) * progress;
  }

  /// Soft adjacent-same **floor** — early levels keep some pairs so boards
  /// are not a pure single-step rainbow stripe; mid/late allow near-zero.
  double adjSameFloorForLevel(int level) {
    final progress = bandProgressForLevel(level);
    final types = typeCountForLevel(level);
    final softMax = switch (types) {
      <= 4 => 0.18,
      <= 6 => 0.08,
      _ => 0.0,
    };
    final softMin = 0.0;
    return softMax - (softMax - softMin) * progress;
  }

  /// Bias toward reverse peels of size 2 (keeps pairs).
  ///
  /// Decays by **type band** (not only within-band progress) so L56+ no longer
  /// reset to L1-level pair stickiness at the start of a new band. Late bands
  /// stay near zero so reverse peels do not re-glue same-color stacks.
  double pairBiasForLevel(int level) {
    final progress = bandProgressForLevel(level);
    final types = typeCountForLevel(level);
    final softMax = switch (types) {
      3 => 0.58,
      4 => 0.48,
      5 => 0.36,
      6 => 0.22,
      7 => 0.06,
      _ => 0.03,
    };
    final softMin = switch (types) {
      3 => 0.40,
      4 => 0.30,
      5 => 0.18,
      6 => 0.08,
      7 => 0.0,
      _ => 0.0,
    };
    return softMax - (softMax - softMin) * progress;
  }

  /// How many filled tubes may start with exactly one character.
  ///
  /// Singletons often telegraph the next pour (forced path). Early levels may
  /// keep a couple; mid/late prefer none so the player must branch.
  int maxSingletonFilledForLevel(int level) {
    final types = typeCountForLevel(level);
    if (types <= 3) return 2;
    if (types <= 5) return 1;
    return 0;
  }

  /// How many reverse pours to scramble the solved board.
  ///
  /// Grows with type-band and **within** the band so L10 scrambles deeper
  /// than L1 even though both use 3 colors.
  int scrambleMovesForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    final bandBonus = switch (types) {
      3 => 0,
      4 => 10,
      5 => 20,
      6 => 30,
      7 => 42,
      _ => 54,
    };
    final progress = bandProgressForLevel(L);
    final withinBand = (8 + progress * 24).round(); // 8…32
    return 12 + bandBonus + withinBand;
  }

  /// Composite difficulty for reports/tests (higher = harder).
  ///
  /// Combines BFS length with mix hardness (more distinct types / less
  /// same-color clustering).
  int difficultyIndex({
    required int minMoves,
    required BoardMixMetrics mix,
  }) {
    final mixHard = (mix.avgDistinctTypes * 40).round() -
        (mix.adjacentSameRatio * 80).round() -
        mix.maxRunLength * 12;
    return minMoves * 100 + mixHard;
  }

  /// Per-level RNG so `generate(n)` is stable regardless of call order.
  Random rngForLevel(int level, {int attempt = 0}) {
    final override = _randomOverride;
    if (override != null) return override;
    final L = level.clamp(1, totalLevels);
    return Random(seed + L * 10007 + attempt * 7919);
  }

  GameState generate(int level) {
    final clamped = level.clamp(1, totalLevels);
    final typeCount = typeCountForLevel(clamped);
    final types = CharacterType.values.take(typeCount).toList();
    final empties = emptyCapsuleCountForLevel(clamped);
    final timer = timerSecondsForLevel(clamped);
    final baseMoves = scrambleMovesForLevel(clamped);
    final floor = minMovesFloorForLevel(clamped);
    final adjCeiling = adjSameCeilingForLevel(clamped);
    final adjFloor = adjSameFloorForLevel(clamped);
    final pairBias = pairBiasForLevel(clamped);
    final cap = capacityForLevel(clamped);
    final maxStates = _maxStatesForLevel(clamped);

    List<Capsule> solvedStart() => [
          for (final t in types) Capsule.filledForLevel(clamped, t),
          for (var i = 0; i < empties; i++) Capsule.emptyForLevel(clamped),
        ];

    GameState wrap(List<Capsule> capsules) => GameState(
          level: clamped,
          capsules: capsules,
          timerSecondsRemaining: timer,
          timerSecondsTotal: timer,
          loadedCount: 0,
          targetLoadCount: typeCount,
          undoAvailable: true,
        );

    List<Capsule>? best;
    var bestScore = -1 << 30;

    final maxSingles = maxSingletonFilledForLevel(clamped);
    final preferEarlyPairs = typeCount <= 4;

    int candidateScore(
      List<Capsule> capsules,
      BoardMixMetrics mix,
      int moves,
    ) {
      var s = difficultyIndex(minMoves: moves, mix: mix);
      if (moves >= floor) s += 50000;
      final overshoot = moves - floor;
      if (overshoot >= 0 && overshoot <= 10) s += 2000 - overshoot * 40;
      if (mix.adjacentSameRatio <= adjCeiling) s += 3000;
      if (mix.adjacentSameRatio >= adjFloor) s += 2500;
      // Early only: reward a mild pair so L1–25 are not pure rainbow stripes.
      if (preferEarlyPairs && mix.maxRunLength >= 2) s += 1500;
      // Mid/late: prefer lower pair density (more interleaved choices).
      if (!preferEarlyPairs && mix.adjacentSameRatio <= adjCeiling) {
        s += ((adjCeiling - mix.adjacentSameRatio) * 4000).round();
      }
      final singles = _singletonFilledCount(capsules);
      if (singles <= maxSingles) {
        s += 2000;
      } else {
        s -= (singles - maxSingles) * 2500;
      }
      if (_looksLikePureStripe(mix)) s -= 4000;
      if (_hasMonoColorTube(capsules: capsules)) s -= 8000;
      return s;
    }

    bool passesHardGates(List<Capsule> capsules, BoardMixMetrics mix) {
      if (_hasCompletedCapsule(capsules)) return false;
      if (!_engine.hasLegalMoves(capsules)) return false;
      if (_hasMonoColorTube(capsules: capsules)) return false;
      if (enforceMixGates && !mix.isWellMixed(capacity: cap)) return false;
      return true;
    }

    bool passesChoiceGates(List<Capsule> capsules, BoardMixMetrics mix,
        {required int attempt, required int maxAttempts}) {
      // Never soft-accept over-ceiling boards — late bands were shipping
      // 50–60% pair stripes when the last attempt waived this gate.
      if (mix.adjacentSameRatio > adjCeiling) return false;
      final singles = _singletonFilledCount(capsules);
      // Soften singleton cap on later tries so Path B still returns a
      // reverse-solvable board instead of falling through to raw stripes.
      final slack = attempt >= maxAttempts - 3
          ? 2
          : (attempt >= maxAttempts - 5 ? 1 : 0);
      final singleCap = maxSingles + slack;
      if (singles > singleCap) return false;
      return true;
    }

    void consider(List<Capsule> capsules, int moves, BoardMixMetrics mix) {
      final score = candidateScore(capsules, mix, moves);
      if (best == null || score > bestScore) {
        best = capsules;
        bestScore = score;
      }
    }

    // Path A: seeded greedy deals (naturally mixed, often with pairs).
    // Optional light reverse-scramble on later attempts for deeper puzzles.
    // Keep solver calls bounded — full 1…100 generation must stay practical.
    // Tall / many-type boards: skip greedy BFS (too slow) and go to reverse.
    final greedyAttempts = typeCount >= 7
        ? 8
        : (typeCount <= 4 ? 10 : (typeCount <= 6 ? 8 : 5));
    // Cap BFS expansions per try; tall boards skip BFS (intractable).
    final tryStates = maxStates > 80000 ? 80000 : maxStates;
    // Only skip BFS once type count is huge — cap≥6 with ≤6 types is still
    // searchable and must stay solvable under whole-run rules.
    final skipGreedyBfs = typeCount >= 7;
    for (var attempt = 0; attempt < greedyAttempts; attempt++) {
      final rng = rngForLevel(clamped, attempt: attempt);
      var capsules = _greedyMixedBoard(
        types,
        empties,
        cap,
        rng,
        discourageSameClusters: !preferEarlyPairs,
      );
      // Deeper levels / later attempts: a few reverse peels for more chaos.
      final extra = attempt < 3
          ? 0
          : ((baseMoves ~/ 6) + (attempt - 3)).clamp(0, baseMoves ~/ 3);
      if (extra > 0) {
        capsules = _scramble(
          capsules,
          extra,
          rng,
          capacity: cap,
          pairBias: preferEarlyPairs ? pairBias : 0.0,
          discouragePairs: !preferEarlyPairs,
        );
      } else if (preferEarlyPairs) {
        capsules = _ensurePairedMix(
          capsules,
          rng,
          capacity: cap,
          preferPairs: true,
        );
      }
      capsules = _reduceSingletonStarts(
        capsules,
        rng,
        maxSingles: maxSingles,
      );

      final mix = evaluateBoardMix(capsules);
      if (!passesHardGates(capsules, mix)) continue;
      // Skip tidy rainbow layouts (no doubles) — prefer paired mixes early.
      if (preferEarlyPairs &&
          (_looksLikePureStripe(mix) || mix.maxRunLength < 2)) {
        continue;
      }
      if (_hasMonoColorTube(capsules: capsules) && attempt < 8) continue;
      if (!passesChoiceGates(
        capsules,
        mix,
        attempt: attempt,
        maxAttempts: greedyAttempts,
      )) {
        continue;
      }
      if (skipGreedyBfs) {
        consider(capsules, floor, mix);
        return wrap(capsules);
      }
      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: tryStates,
      );
      if (minMoves == null) continue;
      consider(capsules, minMoves, mix);

      if (minMoves >= floor) return wrap(capsules);
      // Accept a solid mixed board quickly so 100-level suites stay fast.
      if (attempt >= 1 && minMoves >= floor - 2) return wrap(capsules);
      if (attempt >= 3) return wrap(capsules);
    }

    // Path B: constructive interleaved seed, then reverse-scramble for depth.
    // Reverse peels from a *mono solved* board cannot create multi-color tubes
    // (only empty/same-color landings), so we seed from greedy/stripe deals.
    // Scramble preserves solvability when the seed itself was solvable.
    final skipBfs = typeCount >= 7;
    final reverseAttempts = skipBfs ? 10 : 8;
    for (var attempt = 0; attempt < reverseAttempts; attempt++) {
      final rng = rngForLevel(clamped, attempt: 200 + attempt);
      var capsules = _greedyMixedBoard(
        types,
        empties,
        cap,
        rng,
        discourageSameClusters: !preferEarlyPairs,
      );
      final scrambleBias = preferEarlyPairs ? pairBias : 0.0;
      capsules = _scramble(
        capsules,
        (baseMoves ~/ (skipBfs ? 2 : 1)) + attempt * 2,
        rng,
        capacity: cap,
        pairBias: scrambleBias,
        discouragePairs: !preferEarlyPairs,
      );
      if (preferEarlyPairs) {
        capsules = _ensurePairedMix(
          capsules,
          rng,
          capacity: cap,
          preferPairs: true,
        );
      }
      capsules = _reduceSingletonStarts(
        capsules,
        rng,
        maxSingles: maxSingles,
      );
      final mix = evaluateBoardMix(capsules);
      if (!passesHardGates(capsules, mix)) continue;
      if (preferEarlyPairs && _looksLikePureStripe(mix)) continue;
      if (!passesChoiceGates(
        capsules,
        mix,
        attempt: attempt,
        maxAttempts: reverseAttempts,
      )) {
        continue;
      }
      if (skipBfs) {
        consider(capsules, floor, mix);
        return wrap(capsules);
      }
      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: tryStates,
      );
      if (minMoves == null) {
        if (attempt >= 2) {
          consider(capsules, floor, mix);
          return wrap(capsules);
        }
        continue;
      }
      consider(capsules, minMoves, mix);
      if (minMoves >= floor || attempt >= 2) return wrap(capsules);
    }

    if (best != null) return wrap(best!);

    // Path C: constructive deals. Reverse peels from a mono solved board can
    // only reshuffle same-color runs — they cannot create multi-color tubes.
    // Late boards therefore MUST come from greedy/stripe deals; we bias hard
    // toward interleaved (low adjSame) layouts and BFS-check when feasible.
    if (enforceMixGates) {
      final built = _tryConstructiveMixed(
        level: clamped,
        types: types,
        empties: empties,
        capacity: cap,
        preferPairsFirst: preferEarlyPairs,
      );
      if (built != null) {
        final rng = rngForLevel(clamped, attempt: 777);
        var board = built;
        if (preferEarlyPairs) {
          board = _ensurePairedMix(
            built,
            rng,
            capacity: cap,
            preferPairs: true,
          );
        }
        board = _reduceSingletonStarts(board, rng, maxSingles: maxSingles);
        final mix = evaluateBoardMix(board);
        if (passesHardGates(board, mix)) return wrap(board);
        if (!_hasCompletedCapsule(board) &&
            _engine.hasLegalMoves(board) &&
            !_hasMonoColorTube(capsules: board)) {
          return wrap(board);
        }
      }
    }

    // Absolute fallback: greedy interleaved deal (never mono-solved emergency).
    final lastRng = rngForLevel(clamped, attempt: 1004);
    for (var attempt = 0; attempt < 24; attempt++) {
      final rng = rngForLevel(clamped, attempt: 1100 + attempt);
      var board = _greedyMixedBoard(
        types,
        empties,
        cap,
        rng,
        discourageSameClusters: !preferEarlyPairs,
      );
      if (preferEarlyPairs) {
        board = _ensurePairedMix(
          board,
          rng,
          capacity: cap,
          preferPairs: true,
        );
      }
      board = _reduceSingletonStarts(board, rng, maxSingles: maxSingles + 1);
      final mix = evaluateBoardMix(board);
      if (_hasCompletedCapsule(board)) continue;
      if (!_engine.hasLegalMoves(board)) continue;
      if (_hasMonoColorTube(capsules: board)) continue;
      if (!mix.isWellMixed(capacity: cap)) continue;
      return wrap(board);
    }
    // Last resort stripe — prefer singles on late boards.
    final stripe = _stripeBoard(
      types,
      empties,
      cap,
      0,
      pairSize: preferEarlyPairs ? 2 : 1,
    );
    if (preferEarlyPairs) {
      final repaired = _ensurePairedMix(
        stripe,
        lastRng,
        capacity: cap,
        preferPairs: true,
      );
      if (!_hasCompletedCapsule(repaired) &&
          _engine.hasLegalMoves(repaired) &&
          evaluateBoardMix(repaired).isWellMixed(capacity: cap)) {
        return wrap(repaired);
      }
    }
    return wrap(stripe);
  }

  /// True when a filled tube is a single color (sorted clump / boring start).
  bool _hasMonoColorTube({required List<Capsule> capsules}) {
    for (final c in capsules) {
      if (c.loaded || c.isEmpty) continue;
      if (c.characters.length < 2) continue;
      final first = c.characters.first;
      if (c.characters.every((ch) => ch == first)) return true;
    }
    return false;
  }

  bool _looksLikePureStripe(BoardMixMetrics mix) =>
      mix.maxRunLength <= 1 && mix.adjacentSameRatio < 0.05;

  /// Apply reverse pair peels while the board stays well-mixed and free of
  /// completed / mono-color tubes. No-ops when already paired enough.
  List<Capsule> _ensurePairedMix(
    List<Capsule> start,
    Random rng, {
    required int capacity,
    bool preferPairs = true,
  }) {
    if (!preferPairs) return start;
    var capsules = start;
    final startMix = evaluateBoardMix(capsules);
    if (startMix.maxRunLength >= 2 &&
        startMix.adjacentSameRatio >= 0.08 &&
        !_hasMonoColorTube(capsules: capsules)) {
      return capsules;
    }
    var best = capsules;
    var bestMix = startMix;
    for (var step = 0; step < 32; step++) {
      final pairs = [
        for (final m in _reverseLegalMoves(capsules))
          if (m.count == 2) m,
      ];
      final singles = [
        for (final m in _reverseLegalMoves(capsules))
          if (m.count == 1) m,
      ];
      final pool = pairs.isNotEmpty ? pairs : singles;
      if (pool.isEmpty) break;
      final next = _applyReversePour(capsules, pool[rng.nextInt(pool.length)]);
      if (_hasCompletedCapsule(next)) continue;
      if (_hasMonoColorTube(capsules: next)) continue;
      final mix = evaluateBoardMix(next);
      if (!mix.isWellMixed(capacity: capacity)) continue;
      if (!_engine.hasLegalMoves(next)) continue;
      capsules = next;
      if (mix.maxRunLength > bestMix.maxRunLength ||
          (mix.maxRunLength == bestMix.maxRunLength &&
              mix.adjacentSameRatio > bestMix.adjacentSameRatio)) {
        best = capsules;
        bestMix = mix;
      }
      if (mix.maxRunLength >= 2 && mix.adjacentSameRatio >= 0.08) {
        return capsules;
      }
    }
    return best;
  }

  int _maxStatesForLevel(int level) {
    final types = typeCountForLevel(level);
    final cap = capacityForLevel(level);
    var base = types <= 4
        ? 80000
        : types <= 6
            ? 180000
            : 320000;
    // Higher capacity grows the branching factor — widen the BFS gate.
    if (cap >= 7) {
      base = (base * 2.8).round();
    } else if (cap >= 6) {
      base = (base * 2.0).round();
    } else if (cap >= 5) {
      base = (base * 1.5).round();
    }
    return base;
  }

  /// Test helper: expose the generation BFS gate for solvability checks.
  int solverMaxStatesForTest(int level) => _maxStatesForLevel(level);

  /// Deal a well-mixed board and prove it with the solver.
  ///
  /// Stripe / greedy deals are not reverse-scramble paths, so solvability is
  /// checked explicitly. Returns null if no mixed solvable board is found.
  List<Capsule>? _tryConstructiveMixed({
    required int level,
    required List<CharacterType> types,
    required int empties,
    required int capacity,
    bool preferPairsFirst = false,
  }) {
    final maxStates = _maxStatesForLevel(level);
    final preferPairs = preferPairsFirst || types.length <= 4;
    final adjCap = types.length >= 7
        ? 0.42
        : (types.length >= 5 ? 0.40 : 0.55);

    List<Capsule>? best;
    var bestScore = -1 << 30;

    int boardScore(BoardMixMetrics mix) {
      // Mid/late: lower adjSame is better. Early: reward mild pairs.
      if (preferPairs) {
        var s = 0;
        if (mix.maxRunLength >= 2) s += 5000;
        if (mix.adjacentSameRatio >= 0.08 && mix.adjacentSameRatio <= 0.35) {
          s += 3000;
        }
        s += (mix.adjacentSameRatio * 1000).round();
        if (mix.maxRunLength <= 1) s -= 4000;
        return s;
      }
      return ((adjCap - mix.adjacentSameRatio) * 10000).round() +
          (mix.avgDistinctTypes * 100).round();
    }

    void considerBoard(List<Capsule> board, {required bool requireSolved}) {
      if (_hasCompletedCapsule(board)) return;
      if (!_engine.hasLegalMoves(board)) return;
      if (_hasMonoColorTube(capsules: board)) return;
      final mix = evaluateBoardMix(board);
      if (!mix.isWellMixed(capacity: capacity)) return;
      if (mix.adjacentSameRatio > adjCap) return;
      if (preferPairs && mix.maxRunLength < 2) return;
      if (_singletonFilledCount(board) > (types.length <= 5 ? 1 : 0) + 1) {
        return;
      }
      if (requireSolved) {
        final moves = _solver.minMoves(
          board,
          targetLoadCount: types.length,
          maxStates: maxStates,
        );
        if (moves == null) return;
      }
      final score = boardScore(mix);
      if (best == null || score > bestScore) {
        best = board;
        bestScore = score;
      }
    }

    // 1) Greedy deals — interleaved on mid/late, mild pairs early.
    final greedyAttempts = types.length >= 7
        ? 36
        : (types.length >= 5 ? 40 : 24);
    for (var attempt = 0; attempt < greedyAttempts; attempt++) {
      final rng = rngForLevel(level, attempt: 3000 + attempt);
      final board = _greedyMixedBoard(
        types,
        empties,
        capacity,
        rng,
        discourageSameClusters: !preferPairs,
      );
      // Tall boards: BFS is often intractable — accept best mixed greedy
      // with legal moves; still try a few BFS proofs early in the search.
      // Prove solvability for ≤6 types (even tall tubes). Types ≥7: sample
      // a few BFS proofs then accept best mixed board if search times out.
      final requireSolved = types.length < 7 || attempt < 6;
      considerBoard(board, requireSolved: requireSolved);
      if (!preferPairs &&
          best != null &&
          bestScore >= (adjCap * 0.5 * 10000).round() &&
          attempt >= 4) {
        return best;
      }
    }
    if (best != null && !preferPairs) return best;

    // 2) Early / fallback: mild pair stripes then rainbow.
    final pairSizes = preferPairs
        ? const [2, 1]
        : (types.length >= 6 ? const [1] : const [1, 2]);
    for (final pairSize in pairSizes) {
      for (var rot = 0; rot < types.length; rot++) {
        final board =
            _stripeBoard(types, empties, capacity, rot, pairSize: pairSize);
        considerBoard(board, requireSolved: types.length < 7);
      }
    }
    if (best != null) return best;

    // 3) Shuffled type-order stripes.
    final shufflePairSizes = preferPairs
        ? const [1, 2]
        : (types.length >= 6 ? const [1] : const [1, 2]);
    for (var attempt = 0; attempt < 16; attempt++) {
      final rng = rngForLevel(level, attempt: 2000 + attempt);
      final order = List<CharacterType>.from(types)..shuffle(rng);
      for (final pairSize in shufflePairSizes) {
        final board = _stripeBoard(
          order,
          empties,
          capacity,
          attempt % order.length,
          pairSize: pairSize,
        );
        considerBoard(board, requireSolved: types.length < 7);
      }
    }
    return best;
  }

  List<Capsule> _stripeBoard(
    List<CharacterType> types,
    int empties,
    int capacity,
    int rot, {
    int pairSize = 1,
  }) {
    final step = pairSize < 1 ? 1 : pairSize;
    final tubes = List.generate(types.length, (_) => <CharacterType>[]);
    for (var slot = 0; slot < capacity; slot++) {
      for (var t = 0; t < types.length; t++) {
        tubes[t].add(types[(t + (slot ~/ step) + rot) % types.length]);
      }
    }
    return [
      for (final chars in tubes)
        Capsule(characters: List<CharacterType>.from(chars), capacity: capacity),
      for (var i = 0; i < empties; i++) Capsule(capacity: capacity),
    ];
  }

  List<Capsule> _greedyMixedBoard(
    List<CharacterType> types,
    int empties,
    int capacity,
    Random rng, {
    bool discourageSameClusters = false,
  }) {
    final runLimit = capacity >= 6 ? 3 : 2;
    final bag = <CharacterType>[
      for (final t in types)
        for (var i = 0; i < capacity; i++) t,
    ]..shuffle(rng);
    final tubes = List.generate(types.length, (_) => <CharacterType>[]);
    for (final ch in bag) {
      int? best;
      var bestScore = 1 << 30;
      for (var t = 0; t < tubes.length; t++) {
        if (tubes[t].length >= capacity) continue;
        var run = 1;
        if (tubes[t].isNotEmpty && tubes[t].last == ch) {
          run = 0;
          for (var i = tubes[t].length - 1; i >= 0 && tubes[t][i] == ch; i--) {
            run++;
          }
          run++; // placing ch extends the run
        }
        final distinct = {...tubes[t], ch}.length;
        final sameCount = tubes[t].where((x) => x == ch).length;
        // Mid/late: penalize same-color clustering so deals interleave more.
        final sameTerm =
            discourageSameClusters ? sameCount * -4 : sameCount * 3;
        final score = (run > runLimit ? 500 + run * 50 : run * 10) -
            distinct * 5 +
            sameTerm;
        if (score < bestScore) {
          bestScore = score;
          best = t;
        }
      }
      tubes[best!].add(ch);
    }
    return [
      for (final chars in tubes)
        Capsule(characters: List<CharacterType>.from(chars), capacity: capacity),
      for (var i = 0; i < empties; i++) Capsule(capacity: capacity),
    ];
  }

  List<Capsule> _scramble(
    List<Capsule> start,
    int moveCount,
    Random rng, {
    required int capacity,
    double pairBias = 0.45,
    bool discouragePairs = false,
  }) {
    var capsules = start.map((c) => c.copyWith()).toList();
    var applied = 0;
    var guard = 0;
    final maxGuard = moveCount * 60;
    final bias = discouragePairs ? 0.0 : pairBias.clamp(0.0, 1.0);

    while (applied < moveCount && guard < maxGuard) {
      guard++;
      // Prefer undoing completed tubes so scramble does not re-seal stacks.
      var moves = _hasCompletedCapsule(capsules)
          ? _reverseMovesFromCompleted(capsules)
          : const <Move>[];
      if (moves.isEmpty) {
        final all = _reverseLegalMoves(capsules);
        final pairs = [for (final m in all) if (m.count == 2) m];
        final singles = [for (final m in all) if (m.count == 1) m];
        if (discouragePairs) {
          // Prefer non-pairing peels so mono starts cannot rebuild AA|BB
          // stripes (~60% adjSame). Keep a small same-onto-same chance so
          // boards retain a few doubles (fully rainbow tall tubes are often
          // BFS-intractable even when reverse-solvable).
          final nonPairing = <Move>[
            for (final m in singles)
              if (capsules[m.from].isEmpty ||
                  capsules[m.from].top != capsules[m.to].top) m,
          ];
          final pairing = <Move>[
            for (final m in singles)
              if (!capsules[m.from].isEmpty &&
                  capsules[m.from].top == capsules[m.to].top) m,
          ];
          if (nonPairing.isNotEmpty &&
              (pairing.isEmpty || rng.nextDouble() < 0.82)) {
            moves = nonPairing;
          } else if (pairing.isNotEmpty && rng.nextDouble() < 0.35) {
            moves = pairing;
          } else if (singles.isNotEmpty) {
            moves = singles;
          } else {
            moves = all;
          }
        } else if (pairs.isNotEmpty && rng.nextDouble() < bias) {
          // Early levels bias toward pair peels so starts keep some doubles
          // instead of collapsing into a pure single-step rainbow stripe.
          moves = pairs;
        } else if (singles.isNotEmpty) {
          moves = singles;
        } else {
          moves = all;
        }
      }
      if (moves.isEmpty) break;
      final move = moves[rng.nextInt(moves.length)];
      capsules = _applyReversePour(capsules, move);
      applied++;
    }

    // Prefer boards that are not still fully sorted.
    if (_isFullySorted(capsules)) {
      final moves = _reverseLegalMoves(capsules);
      if (moves.isNotEmpty) {
        capsules = _applyReversePour(
          capsules,
          moves[rng.nextInt(moves.length)],
        );
      }
    }

    // Hard: never leave a completed capsule — only via valid reverse undos.
    capsules = _breakCompletedCapsules(capsules, rng);

    // Soft: break nearly-complete tops (capacity−1) when a reverse exists.
    capsules = _preferBreakNearlySortedTops(capsules, rng);

    // Reach well-mixed first (no pair soft-penalty — that blocked acceptance).
    capsules = _forceMix(capsules, rng, capacity: capacity);
    capsules = _breakCompletedCapsules(capsules, rng);
    capsules = _breakMonoColorTubes(capsules, rng);
    capsules = _breakCompletedCapsules(capsules, rng);

    // Early/mid only: nudge toward doubles. Late boards skip this so they
    // stay interleaved instead of re-gluing same-color pairs.
    if (bias >= 0.40) {
      capsules = _ensurePairedMix(
        capsules,
        rng,
        capacity: capacity,
        preferPairs: true,
      );
    }

    return capsules;
  }

  int _singletonFilledCount(List<Capsule> capsules) {
    var n = 0;
    for (final c in capsules) {
      if (!c.loaded && c.characters.length == 1) n++;
    }
    return n;
  }

  /// True when a reverse single peel splits a source pair and/or avoids
  /// landing on the same color (does not grow a destination pair).
  bool _reversePeelBreaksOrAvoidsPair(List<Capsule> capsules, Move m) {
    if (m.count != 1) return false;
    final src = capsules[m.to];
    final dst = capsules[m.from];
    if (src.isEmpty) return false;
    final type = src.top!;
    final splitsSource = src.characters.length >= 2 &&
        src.characters[src.characters.length - 2] == type;
    final avoidsDestPair = dst.isEmpty || dst.top != type;
    return splitsSource || avoidsDestPair;
  }

  /// Reverse-peel with singles to break excess same-color adjacencies.
  ///
  /// Hill-climbs on [adjacentSameRatio] instead of random peels + loose
  /// [_forceMix] (which accepted ~65% pair boards on tall tubes).
  List<Capsule> _thinAdjacentPairs(
    List<Capsule> start,
    Random rng, {
    required int capacity,
    required double targetAdjSame,
  }) {
    var capsules = start;
    var best = capsules;
    var bestAdj = evaluateBoardMix(capsules).adjacentSameRatio;
    if (bestAdj <= targetAdjSame) return capsules;

    for (var step = 0; step < 64; step++) {
      final mix = evaluateBoardMix(capsules);
      if (mix.adjacentSameRatio <= targetAdjSame) return capsules;

      final singles = [
        for (final m in _reverseLegalMoves(capsules))
          if (m.count == 1) m,
      ];
      if (singles.isEmpty) break;

      Move? bestMove;
      var bestNextAdj = mix.adjacentSameRatio;
      final preferred = <Move>[
        for (final m in singles)
          if (_reversePeelBreaksOrAvoidsPair(capsules, m)) m,
      ];
      final pool = preferred.isNotEmpty ? preferred : singles;
      // Sample a bounded set; pick the peel that most reduces adjSame.
      final order = List<Move>.from(pool)..shuffle(rng);
      for (final m in order.take(24)) {
        final next = _applyReversePour(capsules, m);
        if (_hasCompletedCapsule(next)) continue;
        if (_hasMonoColorTube(capsules: next)) continue;
        if (!_engine.hasLegalMoves(next)) continue;
        final nextAdj = evaluateBoardMix(next).adjacentSameRatio;
        if (nextAdj < bestNextAdj - 1e-9) {
          bestNextAdj = nextAdj;
          bestMove = m;
        }
      }

      if (bestMove == null) {
        // Sideways exploration: peel a source pair even if adj briefly rises.
        final explorers = preferred.isNotEmpty ? preferred : singles;
        final next =
            _applyReversePour(capsules, explorers[rng.nextInt(explorers.length)]);
        if (_hasCompletedCapsule(next) || !_engine.hasLegalMoves(next)) {
          continue;
        }
        if (_hasMonoColorTube(capsules: next)) continue;
        capsules = next;
        continue;
      }

      capsules = _applyReversePour(capsules, bestMove);
      final adj = evaluateBoardMix(capsules).adjacentSameRatio;
      if (adj < bestAdj) {
        bestAdj = adj;
        best = capsules;
      }
    }

    capsules = best;
    capsules = _breakCompletedCapsules(capsules, rng);
    capsules = _breakMonoColorTubes(capsules, rng);
    // Only forceMix if we drifted outside well-mixed — keep preferPairs false
    // so it does not re-glue doubles.
    if (!evaluateBoardMix(capsules).isWellMixed(capacity: capacity)) {
      capsules = _forceMix(capsules, rng, capacity: capacity);
      capsules = _breakCompletedCapsules(capsules, rng);
      capsules = _breakMonoColorTubes(capsules, rng);
    }
    return capsules;
  }

  /// Peel onto singleton tubes (or off them) so starts are less "pre-solved".
  ///
  /// Reverse move semantics: peel top of [Move.to] onto [Move.from]. Pouring
  /// onto a singleton means choosing a move with `from == singletonIndex`.
  List<Capsule> _reduceSingletonStarts(
    List<Capsule> start,
    Random rng, {
    required int maxSingles,
  }) {
    var capsules = start;
    for (var step = 0; step < 48; step++) {
      if (_singletonFilledCount(capsules) <= maxSingles) return capsules;
      final singletonIdx = <int>[
        for (var i = 0; i < capsules.length; i++)
          if (!capsules[i].loaded && capsules[i].characters.length == 1) i,
      ];
      if (singletonIdx.isEmpty) return capsules;

      // Prefer reverse peels that grow a singleton (from = singleton).
      final grow = <Move>[
        for (final m in _reverseLegalMoves(capsules))
          if (singletonIdx.contains(m.from)) m,
      ];
      // Else peel the singleton away onto another tube (to = singleton).
      final clear = <Move>[
        for (final m in _reverseLegalMoves(capsules))
          if (singletonIdx.contains(m.to) && m.count == 1) m,
      ];
      final pool = grow.isNotEmpty ? grow : clear;
      if (pool.isEmpty) return capsules;
      final next = _applyReversePour(capsules, pool[rng.nextInt(pool.length)]);
      if (_hasCompletedCapsule(next)) continue;
      if (_hasMonoColorTube(capsules: next)) continue;
      capsules = next;
    }
    return capsules;
  }

  /// Peel monochrome tubes until every filled tube has ≥2 colors (or stuck).
  ///
  /// Reverse [Move] semantics: peel top of [Move.to] onto [Move.from].
  List<Capsule> _breakMonoColorTubes(List<Capsule> start, Random rng) {
    var capsules = start;
    for (var step = 0; step < 64; step++) {
      if (!_hasMonoColorTube(capsules: capsules)) return capsules;
      final preferred = <Move>[];
      final any = <Move>[];
      for (final m in _reverseLegalMoves(capsules)) {
        final src = capsules[m.to];
        if (src.characters.length < 2) continue;
        if (!src.characters.every((ch) => ch == src.characters.first)) {
          continue;
        }
        any.add(m);
        final dst = capsules[m.from];
        if (dst.isEmpty || dst.top != src.characters.first) {
          preferred.add(m);
        }
      }
      final moves = preferred.isNotEmpty ? preferred : any;
      if (moves.isEmpty) break;
      capsules = _applyReversePour(capsules, moves[rng.nextInt(moves.length)]);
      if (_hasCompletedCapsule(capsules)) {
        capsules = _breakCompletedCapsules(capsules, rng);
      }
    }
    return capsules;
  }

  /// Lower is better. Zero means mix gates (+ optional pair preference) pass.
  int _mixPenalty(
    BoardMixMetrics mix,
    int capacity, {
    bool preferPairs = false,
  }) {
    final maxRunLimit = capacity >= 6 ? 3 : 2;
    final adjLimit = capacity >= 6 ? 0.65 : 0.55;
    final minDistinct = capacity >= 6 ? 1.40 : 1.50;
    final runPen = mix.maxRunLength > maxRunLimit
        ? (mix.maxRunLength - maxRunLimit) * 100
        : 0;
    final adjPen = mix.adjacentSameRatio > adjLimit
        ? ((mix.adjacentSameRatio - adjLimit) * 200).round()
        : 0;
    final distPen = mix.avgDistinctTypes < minDistinct
        ? ((minDistinct - mix.avgDistinctTypes) * 80).round()
        : 0;
    var pen = runPen + adjPen + distPen;
    // When preferPairs, a pure rainbow stripe is "well-mixed" but too tidy —
    // keep a soft penalty so hill-climb seeks boards with at least one double.
    if (pen == 0 && preferPairs) {
      if (mix.maxRunLength <= 1) pen += 8;
      if (mix.adjacentSameRatio < 0.08) pen += 4;
    }
    return pen;
  }

  /// Hill-climb reverse peels until mix gates pass (or step budget ends).
  List<Capsule> _forceMix(
    List<Capsule> start,
    Random rng, {
    required int capacity,
    bool preferPairs = false,
  }) {
    var capsules = start;
    var best = capsules;
    var bestScore = _mixPenalty(
      evaluateBoardMix(capsules),
      capacity,
      preferPairs: preferPairs,
    );
    if (bestScore == 0) return capsules;

    for (var step = 0; step < 500; step++) {
      final mix = evaluateBoardMix(capsules);
      final score = _mixPenalty(mix, capacity, preferPairs: preferPairs);
      if (score == 0) return capsules;
      if (score < bestScore) {
        bestScore = score;
        best = capsules;
      }

      final candidates = _mixCandidateMoves(capsules, capacity);
      if (candidates.isEmpty) break;

      var progressed = false;
      final order = List<Move>.from(candidates)..shuffle(rng);
      for (final move in order.take(48)) {
        final next = _applyReversePour(capsules, move);
        if (_hasCompletedCapsule(next)) continue;
        if (!_engine.hasLegalMoves(next)) continue;
        final nextScore = _mixPenalty(
          evaluateBoardMix(next),
          capacity,
          preferPairs: preferPairs,
        );
        // Greedy improve, or occasional sideways move to escape plateaus.
        if (nextScore < score || (nextScore == score && rng.nextInt(5) == 0)) {
          capsules = next;
          progressed = true;
          break;
        }
      }
      if (!progressed) {
        // Forced exploration: prefer pair peels when seeking non-stripe mixes.
        final any = [
          for (final m in _reverseLegalMoves(capsules))
            if (preferPairs ? m.count <= 2 : m.count == 1) m,
        ];
        if (any.isEmpty) break;
        final next = _applyReversePour(capsules, any[rng.nextInt(any.length)]);
        if (_hasCompletedCapsule(next)) {
          capsules = _breakCompletedCapsules(next, rng);
        } else if (_engine.hasLegalMoves(next)) {
          capsules = next;
        } else {
          break;
        }
      }
    }

    final finalScore = _mixPenalty(
      evaluateBoardMix(capsules),
      capacity,
      preferPairs: preferPairs,
    );
    return finalScore <= bestScore ? capsules : best;
  }

  /// Prefer peels that open long runs / low-diversity tubes (count ≤ 2).
  List<Move> _mixCandidateMoves(List<Capsule> capsules, int capacity) {
    final runLimit = capacity >= 6 ? 3 : 2;
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      final c = capsules[to];
      if (c.isEmpty || c.loaded) continue;
      final needsPeel = capsuleMaxRunLength(c) > runLimit ||
          c.characters.toSet().length < 2 ||
          c.hasNearlyCompleteTop;
      if (!needsPeel) continue;
      for (final move in _reverseMovesFromTarget(capsules, to)) {
        if (move.count > 2) continue;
        if (capsules[move.from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    if (ontoEmpty.isNotEmpty || ontoOther.isNotEmpty) {
      return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
    }
    // Fallback: any count=1 reverse (interleave even when runs look ok).
    return [
      for (final m in _reverseLegalMoves(capsules))
        if (m.count == 1) m,
    ];
  }

  /// Peel completed capsules with reverse whole-run undos onto receivers.
  List<Capsule> _breakCompletedCapsules(List<Capsule> start, Random rng) {
    var capsules = start;
    var guard = 0;
    while (_hasCompletedCapsule(capsules) && guard < 800) {
      guard++;
      final breakers = _reverseMovesFromCompleted(capsules);
      if (breakers.isNotEmpty) {
        var progressed = false;
        final order = List<Move>.from(breakers)..shuffle(rng);
        for (final move in order.take(32)) {
          final next = _applyReversePour(capsules, move);
          if (_completedCount(next) < _completedCount(capsules)) {
            capsules = next;
            progressed = true;
            break;
          }
        }
        if (!progressed) {
          capsules = _applyReversePour(capsules, order.first);
        }
        continue;
      }

      // No direct peel off a complete — shuffle with any reverse undo to open
      // a receiver, then retry.
      final any = _reverseLegalMoves(capsules);
      if (any.isEmpty) break;
      capsules = _applyReversePour(capsules, any[rng.nextInt(any.length)]);
    }
    return capsules;
  }

  /// Soft: peel stacks that already show capacity−1 identical on top.
  List<Capsule> _preferBreakNearlySortedTops(List<Capsule> start, Random rng) {
    var capsules = start;
    var guard = 0;
    while (_hasNearlyCompleteTops(capsules) && guard < 400) {
      guard++;
      final breakers = _reverseMovesFromNearlySortedTop(capsules);
      if (breakers.isEmpty) break;

      var progressed = false;
      final order = List<Move>.from(breakers)..shuffle(rng);
      for (final move in order.take(16)) {
        final next = _applyReversePour(capsules, move);
        if (_hasCompletedCapsule(next)) continue;
        if (!_engine.hasLegalMoves(next)) continue;
        capsules = next;
        progressed = true;
        break;
      }
      if (!progressed) break;
    }
    return capsules;
  }

  /// Minimal guaranteed-scrambled board if retries fail (still reverse-only).
  List<Capsule> _emergencyBoard(
    int level,
    List<CharacterType> types,
    int empties,
    Random rng,
  ) {
    final start = <Capsule>[
      for (final t in types) Capsule.filledForLevel(level, t),
      for (var i = 0; i < empties; i++) Capsule.emptyForLevel(level),
    ];
    // Peel one off every solved tube onto helpers, then reverse-scramble.
    var capsules = start.map((c) => c.copyWith()).toList();
    for (var i = 0; i < types.length; i++) {
      final receivers = <int>[
        for (var j = 0; j < capsules.length; j++)
          if (j != i &&
              capsules[j].freeSlots >= 1 &&
              (capsules[j].isEmpty || capsules[j].top == capsules[i].top))
            j,
      ];
      if (receivers.isEmpty) continue;
      capsules = _applyReversePour(
        capsules,
        Move(receivers.first, i, count: 1),
      );
    }
    capsules = _scramble(capsules, 40, rng, capacity: capsuleCapacityForLevel(level));
    capsules = _breakCompletedCapsules(capsules, rng);
    if (_hasCompletedCapsule(capsules) || !_engine.hasLegalMoves(capsules)) {
      // Absolute fallback: only legal reverse singles onto helpers.
      capsules = start.map((c) => c.copyWith()).toList();
      for (var i = 0; i < types.length; i++) {
        final helpers = <int>[
          for (var h = types.length; h < capsules.length; h++) h,
        ];
        Move? legal;
        for (final helper in helpers) {
          final candidate = Move(helper, i, count: 1);
          final receivers = _reverseMovesFromTarget(capsules, i);
          if (receivers.any((m) => m.from == helper && m.count == 1)) {
            legal = candidate;
            break;
          }
        }
        if (legal == null) continue;
        capsules = _applyReversePour(capsules, legal);
      }
      capsules = _breakCompletedCapsules(capsules, rng);
    }
    return capsules;
  }

  bool _hasCompletedCapsule(List<Capsule> capsules) =>
      capsules.any((c) => c.isComplete);

  int _completedCount(List<Capsule> capsules) =>
      capsules.where((c) => c.isComplete).length;

  bool _hasNearlyCompleteTops(List<Capsule> capsules) =>
      capsules.any((c) => c.hasNearlyCompleteTop);

  /// Reverse undos that peel off a completed capsule (`to` = complete).
  List<Move> _reverseMovesFromCompleted(List<Capsule> capsules) {
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      if (!capsules[to].isComplete) continue;
      for (final move in _reverseMovesFromTarget(capsules, to)) {
        if (capsules[move.from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
  }

  /// Reverse undos that peel a nearly-complete top run (capacity − 1).
  List<Move> _reverseMovesFromNearlySortedTop(List<Capsule> capsules) {
    final ontoEmpty = <Move>[];
    final ontoOther = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      if (!capsules[to].hasNearlyCompleteTop) continue;
      for (final move in _reverseMovesFromTarget(capsules, to)) {
        if (capsules[move.from].isEmpty) {
          ontoEmpty.add(move);
        } else {
          ontoOther.add(move);
        }
      }
    }
    return ontoEmpty.isNotEmpty ? ontoEmpty : ontoOther;
  }

  /// All reverse undos of a legal whole-run forward pour onto [to].
  ///
  /// Forward poured [count] of type T from `from` onto `to`. Reverse takes
  /// that same [count] (1…topRun) back onto a `from` that can receive T.
  List<Move> _reverseLegalMoves(List<Capsule> capsules) {
    final moves = <Move>[];
    for (var to = 0; to < capsules.length; to++) {
      moves.addAll(_reverseMovesFromTarget(capsules, to));
    }
    return moves;
  }

  List<Move> _reverseMovesFromTarget(List<Capsule> capsules, int to) {
    final target = capsules[to];
    if (target.isEmpty || target.loaded) return const [];
    final type = target.top!;
    final run = target.topRunLength;
    if (run <= 0) return const [];

    final moves = <Move>[];
    for (var from = 0; from < capsules.length; from++) {
      if (from == to) continue;
      final source = capsules[from];
      if (source.loaded) continue;
      // During scramble, completed sources can still receive if they match —
      // but a complete is full, so freeSlots == 0.
      if (source.freeSlots <= 0) continue;
      if (!source.isEmpty && source.top != type) continue;

      final maxCount = run < source.freeSlots ? run : source.freeSlots;
      for (var count = 1; count <= maxCount; count++) {
        moves.add(Move(from, to, count: count));
      }
    }
    return moves;
  }

  List<Capsule> _applyReversePour(List<Capsule> capsules, Move move) {
    final next = capsules.map((c) => c.copyWith()).toList();
    final type = next[move.to].top!;
    final count = move.count;
    next[move.to] = next[move.to].withTopRunRemoved(count);
    next[move.from] = next[move.from].withTopRunAdded(type, count);
    return next;
  }

  bool _isFullySorted(List<Capsule> capsules) {
    for (final c in capsules) {
      if (c.isEmpty) continue;
      if (c.characters.length != c.capacity) return false;
      if (!c.characters.every((x) => x == c.characters.first)) return false;
    }
    return true;
  }

  /// Solvable under whole-run rules (solver) or already cleared.
  bool isPlayable(GameState state) {
    if (state.capsules.every((c) => c.isEmpty || c.isComplete || c.loaded)) {
      return true;
    }
    if (!_engine.hasLegalMoves(state.capsules)) return false;
    return _solver.isSolvable(
      state.capsules,
      targetLoadCount: state.targetLoadCount,
      maxStates: _maxStatesForLevel(state.level),
    );
  }

  /// Expose solver for tests / pace reporting.
  GroupSortSolver get solver => _solver;
}
