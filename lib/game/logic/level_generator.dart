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

/// Builds solvable, well-mixed levels.
///
/// Prefers a constructive mixed deal (stripe / greedy) proven by
/// [GroupSortSolver]. Falls back to reverse-shuffling from a solved state
/// (exact undos of legal **whole-run** forward pours). Rejects boards that
/// start completed, fail [BoardMixMetrics.isWellMixed] (when
/// [enforceMixGates] is true), or that the solver cannot clear.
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

  /// Pre-scale floor on the 72% budget curve (before [timerPackScale]).
  ///
  /// Was 30s under the 60% curve; scaled ×1.2 with the 72% budget → 36s.
  static const int baseMinTimerSeconds = 36;

  /// Fraction of the full difficulty budget before the pack scale.
  static const double timerBudgetFactor = 0.72;

  /// Pack target for level 1 after enlarging the whole curve.
  ///
  /// Scale is `target / base(L1)` (= 90/40 = 2.25). Floor and every level
  /// use the same factor so the shape stays monotonic with no L1 exception.
  static const int timerPackTargetSeconds = 90;

  /// Pre-scale L1 result of [_baseTimerSecondsForLevel]; documents the pack
  /// denominator (`timerPackTargetSeconds / baseLevelOneSeconds`).
  static const int baseLevelOneSeconds = 40;

  /// Enlarges the 72% curve + floor so level 1 is [timerPackTargetSeconds].
  static const double timerPackScale =
      timerPackTargetSeconds / baseLevelOneSeconds;

  /// Scaled playable floor (= round(36 × 2.25) → 81s).
  static int get minTimerSeconds =>
      (baseMinTimerSeconds * timerPackScale).round();

  /// Unscaled 72% curve (legacy units) used only to build the pack scale.
  int _baseTimerSecondsForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    final full = 50 +
        (types - 3) * 25 +
        (L * 1.6).round() +
        (scrambleMovesForLevel(L) / 4).round();
    return max(baseMinTimerSeconds, (full * timerBudgetFactor).round());
  }

  /// Single timer curve: types + scramble budget × 0.72, floor, then pack scale.
  ///
  /// Level 1 is exactly [timerPackTargetSeconds]; later levels follow the same
  /// proportional enlarge (no per-level override). Capacity bands / scramble
  /// rules are unchanged.
  int timerSecondsForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final base = _baseTimerSecondsForLevel(L);
    // Scale after the base round so L1 lands on exactly 90 (40 × 2.25).
    return max(minTimerSeconds, (base * timerPackScale).round());
  }

  /// How many reverse pours to scramble the solved board.
  int scrambleMovesForLevel(int level) {
    final L = level.clamp(1, totalLevels);
    final types = typeCountForLevel(L);
    // Gentle early, deeper late — not linear with L so L100 isn't absurd.
    final bandBonus = switch (types) {
      3 => 0,
      4 => 8,
      5 => 16,
      6 => 24,
      7 => 32,
      _ => 40,
    };
    return 14 + bandBonus + (L ~/ 5);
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
    final cap = capacityForLevel(clamped);

    List<Capsule>? best;
    int? bestMinMoves;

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

    // Path A: constructive well-mixed deal + BFS proof (fast when solvable).
    if (enforceMixGates) {
      final built = _tryConstructiveMixed(
        level: clamped,
        types: types,
        empties: empties,
        capacity: cap,
      );
      if (built != null) return wrap(built);
    }

    // Path B: reverse-scramble retries until: no completed start, well mixed,
    // legal forward move, and BFS-solvable under whole-run rules.
    for (var attempt = 0; attempt < 24; attempt++) {
      final rng = rngForLevel(clamped, attempt: attempt);
      final start = solvedStart();

      final capsules = _scramble(
        start,
        baseMoves + attempt * 6,
        rng,
        capacity: capacityForLevel(clamped),
      );

      final noComplete = !_hasCompletedCapsule(capsules);
      final playable = _engine.hasLegalMoves(capsules);
      if (!noComplete || !playable) continue;
      final mix = evaluateBoardMix(capsules);
      if (enforceMixGates &&
          !mix.isWellMixed(capacity: capacityForLevel(clamped))) {
        continue;
      }

      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: _maxStatesForLevel(clamped),
      );
      // Reverse-only scramble is solvable by construction; accept on solver
      // timeout after enough attempts so generation never hangs.
      if (minMoves == null && attempt < 32) continue;

      return GameState(
        level: clamped,
        capsules: capsules,
        timerSecondsRemaining: timer,
        timerSecondsTotal: timer,
        loadedCount: 0,
        targetLoadCount: typeCount,
        undoAvailable: true,
      );
    }

    // Last resort: deeper reverse-only scramble, still solver-gated.
    for (var attempt = 0; attempt < 16; attempt++) {
      final rng = rngForLevel(clamped, attempt: 100 + attempt);
      final start = solvedStart();
      final capsules = _scramble(
        start,
        baseMoves + 40 + attempt * 8,
        rng,
        capacity: capacityForLevel(clamped),
      );
      if (_hasCompletedCapsule(capsules)) continue;
      if (!_engine.hasLegalMoves(capsules)) continue;
      if (enforceMixGates &&
          !evaluateBoardMix(capsules)
              .isWellMixed(capacity: capacityForLevel(clamped))) {
        continue;
      }
      final minMoves = _solver.minMoves(
        capsules,
        targetLoadCount: typeCount,
        maxStates: _maxStatesForLevel(clamped) * 2,
      );
      if (minMoves == null) continue;
      if (best == null || minMoves < (bestMinMoves ?? 1 << 30)) {
        best = capsules;
        bestMinMoves = minMoves;
      }
      return GameState(
        level: clamped,
        capsules: capsules,
        timerSecondsRemaining: timer,
        timerSecondsTotal: timer,
        loadedCount: 0,
        targetLoadCount: typeCount,
        undoAvailable: true,
      );
    }

    // Last-ditch: keep reverse-scrambling until hard + mix constraints hold.
    List<Capsule>? bestMixBoard;
    var bestMixScore = 1 << 30;
    for (var attempt = 0; attempt < 16; attempt++) {
      final rng = rngForLevel(clamped, attempt: 500 + attempt);
      final start = solvedStart();
      final capsules = _scramble(
        start,
        baseMoves + 60 + attempt * 8,
        rng,
        capacity: cap,
      );
      if (_hasCompletedCapsule(capsules)) continue;
      if (!_engine.hasLegalMoves(capsules)) continue;
      final mix = evaluateBoardMix(capsules);
      final score = _mixPenalty(mix, cap);
      if (score < bestMixScore) {
        bestMixScore = score;
        bestMixBoard = capsules;
      }
      if (enforceMixGates && !mix.isWellMixed(capacity: cap)) continue;
      return GameState(
        level: clamped,
        capsules: capsules,
        timerSecondsRemaining: timer,
        timerSecondsTotal: timer,
        loadedCount: 0,
        targetLoadCount: typeCount,
        undoAvailable: true,
      );
    }

    final fallback = best ??
        bestMixBoard ??
        _emergencyBoard(
          clamped,
          types,
          empties,
          rngForLevel(clamped, attempt: 999),
        );
    assert(
      !_hasCompletedCapsule(fallback),
      'level $clamped emergency board still has a completed capsule',
    );

    return GameState(
      level: clamped,
      capsules: fallback,
      timerSecondsRemaining: timer,
      timerSecondsTotal: timer,
      loadedCount: 0,
      targetLoadCount: typeCount,
      undoAvailable: true,
    );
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
  }) {
    final maxStates = _maxStatesForLevel(level);
    // Tall / many-type boards: rainbow (maxRun=1) is usually unsolvable under
    // whole-run rules and each miss burns a full BFS — prefer pair stripes.
    final preferPairs = types.length >= 7 || capacity >= 7;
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
  }) {
    var capsules = start.map((c) => c.copyWith()).toList();
    var applied = 0;
    var guard = 0;
    final maxGuard = moveCount * 60;

    while (applied < moveCount && guard < maxGuard) {
      guard++;
      // Prefer undoing completed tubes so scramble does not re-seal stacks.
      var moves = _hasCompletedCapsule(capsules)
          ? _reverseMovesFromCompleted(capsules)
          : const <Move>[];
      if (moves.isEmpty) {
        // Bias toward count=1 peels so stacks interleave instead of
        // transplanting long monochrome chunks.
        final all = _reverseLegalMoves(capsules);
        final singles = [for (final m in all) if (m.count == 1) m];
        moves = singles.isNotEmpty ? singles : all;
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

    // Soft → hard: hill-climb until mix gates pass (or budget exhausted).
    capsules = _forceMix(capsules, rng, capacity: capacity);

    capsules = _breakCompletedCapsules(capsules, rng);

    return capsules;
  }

  /// Lower is better. Zero means [BoardMixMetrics.isWellMixed] would pass.
  int _mixPenalty(BoardMixMetrics mix, int capacity) {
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
    return runPen + adjPen + distPen;
  }

  /// Hill-climb reverse peels until mix gates pass (or step budget ends).
  List<Capsule> _forceMix(
    List<Capsule> start,
    Random rng, {
    required int capacity,
  }) {
    var capsules = start;
    var best = capsules;
    var bestScore = _mixPenalty(evaluateBoardMix(capsules), capacity);
    if (bestScore == 0) return capsules;

    for (var step = 0; step < 500; step++) {
      final mix = evaluateBoardMix(capsules);
      final score = _mixPenalty(mix, capacity);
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
        final nextScore = _mixPenalty(evaluateBoardMix(next), capacity);
        // Greedy improve, or occasional sideways move to escape plateaus.
        if (nextScore < score || (nextScore == score && rng.nextInt(5) == 0)) {
          capsules = next;
          progressed = true;
          break;
        }
      }
      if (!progressed) {
        // Forced exploration: apply a random single peel.
        final any = [
          for (final m in _reverseLegalMoves(capsules))
            if (m.count == 1) m,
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

    final finalScore = _mixPenalty(evaluateBoardMix(capsules), capacity);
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
