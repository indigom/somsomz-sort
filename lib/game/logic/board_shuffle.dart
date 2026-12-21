import 'dart:math';

import '../models/capsule.dart';
import '../models/character_type.dart';
import '../models/game_state.dart';
import 'game_engine.dart';
import 'group_sort_solver.dart';

/// Reassigns characters across the current tubes without changing tube
/// structure: same capsule count, capacity, and fill height per tube.
///
/// Loaded tubes stay empty. The multiset of characters still on the board is
/// unchanged. Completed tubes are never created by the shuffle.
///
/// Small boards are redealt at random and kept only when the solver proves
/// the new layout. Tall or many-type boards skip that search — the same BFS
/// gate level generation uses — and instead recolor and reorder stacks of
/// equal height, which keeps the position solvable.
class BoardShuffle {
  BoardShuffle({
    Random? random,
    GameEngine? engine,
    GroupSortSolver? solver,
    this.maxAttempts = 240,
    this.maxStates = 80000,
  })  : _random = random ?? Random(),
        _engine = engine ?? const GameEngine(),
        _solver = solver ?? const GroupSortSolver();

  final Random _random;
  final GameEngine _engine;
  final GroupSortSolver _solver;
  final int maxAttempts;
  final int maxStates;

  /// Returns a shuffled copy, or `null` when no different playable layout
  /// was found.
  GameState? shuffle(GameState state) {
    if (!state.isPlaying) return null;
    if (state.capsules.any((c) => c.isComplete)) return null;

    final movable = <CharacterType>[];
    for (final capsule in state.capsules) {
      if (capsule.loaded) continue;
      movable.addAll(capsule.characters);
    }
    if (movable.length < 2) return null;

    final nextCapsules = _canProveSolvable(state)
        ? _randomSolvableDeal(state, movable) ?? _isomorphicDeal(state)
        : _isomorphicDeal(state);
    if (nextCapsules == null) return null;

    return state.copyWith(
      capsules: nextCapsules,
      clearSelection: true,
      clearLastMove: true,
      undoAvailable: true,
      outcome: LevelOutcome.playing,
    );
  }

  /// BFS stays cheap below the tall / many-type bands.
  bool _canProveSolvable(GameState state) {
    final types = <CharacterType>{};
    var capacity = 0;
    for (final capsule in state.capsules) {
      if (capsule.capacity > capacity) capacity = capsule.capacity;
      if (capsule.loaded) continue;
      types.addAll(capsule.characters);
    }
    return types.length < 7 && capacity < 7;
  }

  List<Capsule>? _randomSolvableDeal(
    GameState state,
    List<CharacterType> movable,
  ) {
    final before = _fingerprint(state.capsules);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final pool = List<CharacterType>.from(movable)..shuffle(_random);
      var cursor = 0;
      final next = <Capsule>[];
      for (final capsule in state.capsules) {
        if (capsule.loaded) {
          next.add(capsule.copyWith());
          continue;
        }
        final count = capsule.characters.length;
        next.add(
          capsule.copyWith(
            characters: pool.sublist(cursor, cursor + count),
          ),
        );
        cursor += count;
      }

      if (!_isAcceptable(next, before)) continue;
      if (!_solver.isSolvable(
        next,
        targetLoadCount: state.targetLoadCount,
        maxStates: maxStates,
      )) {
        continue;
      }
      return next;
    }
    return null;
  }

  /// Recolor types and swap stacks that share a fill height.
  ///
  /// Both steps are isomorphisms of the current puzzle, so a solvable board
  /// stays solvable and fill heights stay put.
  List<Capsule>? _isomorphicDeal(GameState state) {
    final before = _fingerprint(state.capsules);
    for (var attempt = 0; attempt < 24; attempt++) {
      final stacks = [
        for (final capsule in state.capsules)
          List<CharacterType>.from(capsule.characters),
      ];
      final groups = <String, List<int>>{};
      for (var i = 0; i < state.capsules.length; i++) {
        final capsule = state.capsules[i];
        if (capsule.loaded) continue;
        final key = '${capsule.capacity}:${capsule.characters.length}';
        groups.putIfAbsent(key, () => <int>[]).add(i);
      }
      for (final indexes in groups.values) {
        if (indexes.length < 2) continue;
        final groupStacks = [for (final i in indexes) stacks[i]];
        groupStacks.shuffle(_random);
        for (var n = 0; n < indexes.length; n++) {
          stacks[indexes[n]] = groupStacks[n];
        }
      }

      final types = <CharacterType>{
        for (final stack in stacks) ...stack,
      }.toList();
      final recolored = List<CharacterType>.from(types)..shuffle(_random);
      if (types.length >= 2 && _sameTypes(types, recolored)) {
        final first = recolored.removeAt(0);
        recolored.add(first);
      }
      final colorMap = <CharacterType, CharacterType>{
        for (var i = 0; i < types.length; i++) types[i]: recolored[i],
      };

      final next = <Capsule>[
        for (var i = 0; i < state.capsules.length; i++)
          state.capsules[i].loaded
              ? state.capsules[i].copyWith()
              : state.capsules[i].copyWith(
                  characters: [
                    for (final type in stacks[i]) colorMap[type]!,
                  ],
                ),
      ];
      if (_isAcceptable(next, before)) return next;
    }
    return null;
  }

  bool _isAcceptable(List<Capsule> capsules, String before) {
    if (_fingerprint(capsules) == before) return false;
    if (capsules.any((c) => c.isComplete)) return false;
    if (!_engine.hasLegalMoves(capsules)) return false;
    return true;
  }

  bool _sameTypes(List<CharacterType> a, List<CharacterType> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  String _fingerprint(List<Capsule> capsules) {
    return capsules
        .map(
          (c) =>
              '${c.loaded ? 1 : 0}:${c.capacity}:${c.characters.map((t) => t.index).join(',')}',
        )
        .join('|');
  }
}
