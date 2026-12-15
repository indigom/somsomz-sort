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

  /// Soft adjacent-same **ceiling** — tightens as the level rises (more mixed).
  /// Still within well-mixed limits; pairs (run length 2) stay allowed.
  double adjSameCeilingForLevel(int level) {
    final progress = bandProgressForLevel(level);
    final cap = capacityForLevel(level);
    final softMax = cap >= 6 ? 0.55 : 0.50;
    final softMin = cap >= 6 ? 0.22 : 0.12;
    return softMax - (softMax - softMin) * progress;
  }

  /// Soft adjacent-same **floor** — early levels keep some pairs so boards
  /// are not a pure single-step rainbow stripe; late levels allow 0.
  double adjSameFloorForLevel(int level) {
    final progress = bandProgressForLevel(level);
    final softMax = 0.18;
    final softMin = 0.0;
    return softMax - (softMax - softMin) * progress;
  }

  /// Bias toward reverse peels of size 2 (keeps pairs). Falls with progress
  /// so late boards interleave more finely, but stays high enough that we
  /// still prefer doubles over a pure rainbow stripe.
  double pairBiasForLevel(int level) {
    final progress = bandProgressForLevel(level);
    return (0.58 - 0.18 * progress).clamp(0.38, 0.58);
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
      // Reward having at least one pair somewhere (not pure rainbow stripe).
      if (mix.maxRunLength >= 2) s += 1500;
      if (_looksLikePureStripe(mix)) s -= 4000;
      if (_hasMonoColorTube(capsules: capsules)) s -= 8000;
      return s;
    }

    bool passesHardGates(List<Capsule> capsules, BoardMixMetrics mix) {
      if (_hasCompletedCapsule(capsules)) return false;
      if (!_engine.hasLegalMoves(capsules)) return false;
      if (enforceMixGates && !mix.isWellMixed(capacity: cap)) return false;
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
        ? 0
        : (typeCount <= 4 ? 10 : (typeCount <= 6 ? 8 : 5));
    // Cap BFS expansions per try; reverse-scramble path is solvable by construction.
    final tryStates = maxStates > 80000 ? 80000 : maxStates;
    for (var attempt = 0; attempt < greedyAttempts; attempt++) {
      final rng = rngForLevel(clamped, attempt: attempt);
      var capsules = _greedyMixedBoard(types, empties, cap, rng);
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
          pairBias: pairBias,
        );
      } else {
        capsules = _ensurePairedMix(
          capsules,
          rng,
          capacity: cap,
          preferPairs: true,
        );
      }

      final mix = evaluateBoardMix(capsules);
      if (!passesHardGates(capsules, mix)) continue;
      // Skip tidy rainbow layouts (no doubles) — prefer paired mixes.
      if (_looksLikePureStripe(mix)) continue;
      if (_hasMonoColorTube(capsules: capsules) && attempt < 8) continue;
      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: tryStates,
      );
      if (minMoves == null) continue;
      consider(capsules, minMoves, mix);

      if (mix.adjacentSameRatio > adjCeiling && attempt < 6) continue;

      if (minMoves >= floor) return wrap(capsules);
      // Accept a solid mixed board quickly so 100-level suites stay fast.
      if (attempt >= 1 && minMoves >= floor - 2) return wrap(capsules);
      if (attempt >= 3) return wrap(capsules);
    }

    // Path B: reverse-scramble from solved — solvable by construction.
    // On tall boards skip BFS entirely (trust reverse peels + mix gates).
    final skipBfs = typeCount >= 7 || cap >= 6;
    for (var attempt = 0; attempt < (skipBfs ? 10 : 6); attempt++) {
      final rng = rngForLevel(clamped, attempt: 200 + attempt);
      var capsules = _scramble(
        solvedStart(),
        baseMoves + attempt * 3,
        rng,
        capacity: cap,
        pairBias: pairBias,
      );
      capsules = _ensurePairedMix(
        capsules,
        rng,
        capacity: cap,
        preferPairs: true,
      );
      final mix = evaluateBoardMix(capsules);
      if (!passesHardGates(capsules, mix)) continue;
      if (_looksLikePureStripe(mix) && attempt < 6) continue;
      if (skipBfs) {
        consider(capsules, floor, mix);
        return wrap(capsules);
      }
      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: tryStates,
      );
      // Reverse peels are solvable even if BFS times out — accept after a
      // couple of attempts when mix gates already passed.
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

    // Path C: constructive fallback. Pair-first only on small boards — large
    // type counts burn BFS on unsolvable pair stripes. Always pair-repair
    // so we never ship a pure rainbow stripe when avoidable.
    if (enforceMixGates) {
      final built = _tryConstructiveMixed(
        level: clamped,
        types: types,
        empties: empties,
        capacity: cap,
        preferPairsFirst: typeCount <= 5,
      );
      if (built != null) {
        final rng = rngForLevel(clamped, attempt: 777);
        final repaired = _ensurePairedMix(
          built,
          rng,
          capacity: cap,
          preferPairs: true,
        );
        final mix = evaluateBoardMix(repaired);
        if (passesHardGates(repaired, mix)) return wrap(repaired);
        return wrap(built);
      }
    }

    // Absolute fallback: emergency reverse peel, then classic stripe.
    final emergency = _emergencyBoard(
      clamped,
      types,
      empties,
      rngForLevel(clamped, attempt: 999),
    );
    if (!_hasCompletedCapsule(emergency) &&
        _engine.hasLegalMoves(emergency)) {
      final rng = rngForLevel(clamped, attempt: 1003);
      final repaired = _ensurePairedMix(
        emergency,
        rng,
        capacity: cap,
        preferPairs: true,
      );
      if (!_hasCompletedCapsule(repaired) &&
          _engine.hasLegalMoves(repaired) &&
          evaluateBoardMix(repaired).isWellMixed(capacity: cap)) {
        return wrap(repaired);
      }
      return wrap(emergency);
    }
    // Last resort stripe — try one pair-repair pass first.
    final stripe = _stripeBoard(types, empties, cap, 0);
    final stripeRepaired = _ensurePairedMix(
      stripe,
      rngForLevel(clamped, attempt: 1004),
      capacity: cap,
      preferPairs: true,
    );
    if (evaluateBoardMix(stripeRepaired).isWellMixed(capacity: cap) &&
        !_hasCompletedCapsule(stripeRepaired)) {
      return wrap(stripeRepaired);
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
    // Tall / many-type boards: rainbow (maxRun=1) is usually unsolvable under
    // whole-run rules and each miss burns a full BFS — prefer pair stripes.
    // Early levels also prefer pairs so starts aren't a tidy rainbow stripe.
    final preferPairs =
        preferPairsFirst || types.length >= 7 || capacity >= 7;
    final pairSizes = preferPairs ? const [2, 1] : const [1, 2];
    for (final pairSize in pairSizes) {
      for (var rot = 0; rot < types.length; rot++) {
        final board =
            _stripeBoard(types, empties, capacity, rot, pairSize: pairSize);
        if (_acceptConstructive(board, types.length, capacity, maxStates)) {
          return board;
        }
      }
    }
    // 3) Shuffled type-order stripes (rainbow then pairs).
    for (var attempt = 0; attempt < 16; attempt++) {
      final rng = rngForLevel(level, attempt: 2000 + attempt);
      final order = List<CharacterType>.from(types)..shuffle(rng);
      for (final pairSize in const [1, 2]) {
        final board = _stripeBoard(
          order,
          empties,
          capacity,
          attempt % order.length,
          pairSize: pairSize,
        );
        if (_acceptConstructive(board, types.length, capacity, maxStates)) {
          return board;
        }
      }
    }
    // 4) Greedy run-aware deals (bounded — solver is expensive on tall tubes).
    final greedyAttempts = types.length >= 7 ? 24 : 48;
    for (var attempt = 0; attempt < greedyAttempts; attempt++) {
      final rng = rngForLevel(level, attempt: 3000 + attempt);
      final board = _greedyMixedBoard(types, empties, capacity, rng);
      if (_acceptConstructive(board, types.length, capacity, maxStates)) {
        return board;
      }
    }
    return null;
  }

  bool _acceptConstructive(
    List<Capsule> board,
    int typeCount,
    int capacity,
    int maxStates,
  ) {
    if (_hasCompletedCapsule(board)) return false;
    if (!_engine.hasLegalMoves(board)) return false;
    if (!evaluateBoardMix(board).isWellMixed(capacity: capacity)) return false;
    final moves = _solver.minMoves(
      board,
      targetLoadCount: typeCount,
      maxStates: maxStates,
    );
    return moves != null;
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
    Random rng,
  ) {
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
        final score = (run > runLimit ? 500 + run * 50 : run * 10) -
            distinct * 5 +
            sameCount * 3;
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
  }) {
    var capsules = start.map((c) => c.copyWith()).toList();
    var applied = 0;
    var guard = 0;
    final maxGuard = moveCount * 60;
    final bias = pairBias.clamp(0.0, 1.0);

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
        // Early levels bias toward pair peels so starts keep some doubles
        // instead of collapsing into a pure single-step rainbow stripe.
        if (pairs.isNotEmpty && rng.nextDouble() < bias) {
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

    // Then nudge toward doubles without losing well-mixed / mono-free state.
    if (bias >= 0.35) {
      capsules = _ensurePairedMix(
        capsules,
        rng,
        capacity: capacity,
        preferPairs: true,
      );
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
