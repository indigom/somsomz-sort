import 'dart:collection';

import '../models/capsule.dart';
import '../models/character_type.dart';
import '../models/move.dart';
import 'game_engine.dart';

/// BFS solver for whole-run (no partial pour) ball-sort boards.
///
/// Completed capsules are treated as immediately loaded so search mirrors
/// post-FX play without celebrate/haul delays.
class GroupSortSolver {
  const GroupSortSolver({GameEngine? engine}) : _engine = engine ?? const GameEngine();

  final GameEngine _engine;

  /// Minimum legal whole-run pours to clear the board, or `null` if unsolvable
  /// within [maxStates] expansions.
  int? minMoves(
    List<Capsule> start, {
    int? targetLoadCount,
    int maxStates = 250000,
  }) {
    final target = targetLoadCount ?? _inferTarget(start);
    final collapsed = _collapseCompletes(start);
    var loaded = collapsed.where((c) => c.loaded).length;
    if (loaded >= target) return 0;

    final startKey = _fingerprint(collapsed);
    final visited = <String>{startKey};
    final queue = Queue<_Node>()
      ..add(_Node(capsules: collapsed, loaded: loaded, depth: 0));

    var expansions = 0;
    while (queue.isNotEmpty) {
      final node = queue.removeFirst();
      expansions++;
      if (expansions > maxStates) return null;

      final moves = _engine.legalMoves(node.capsules);
      for (final move in moves) {
        final nextCaps = _applyPour(node.capsules, move);
        final after = _collapseCompletes(nextCaps);
        final nextLoaded = after.where((c) => c.loaded).length;
        if (nextLoaded >= target) return node.depth + 1;

        final key = _fingerprint(after);
        if (!visited.add(key)) continue;
        queue.add(
          _Node(capsules: after, loaded: nextLoaded, depth: node.depth + 1),
        );
      }
    }
    return null;
  }

  bool isSolvable(
    List<Capsule> start, {
    int? targetLoadCount,
    int maxStates = 250000,
  }) =>
      minMoves(
        start,
        targetLoadCount: targetLoadCount,
        maxStates: maxStates,
      ) !=
      null;

  int _inferTarget(List<Capsule> capsules) {
    final types = <CharacterType>{};
    var loaded = 0;
    for (final c in capsules) {
      if (c.loaded) {
        loaded++;
        continue;
      }
      for (final ch in c.characters) {
        types.add(ch);
      }
    }
    return types.length + loaded;
  }

  List<Capsule> _collapseCompletes(List<Capsule> capsules) {
    return [
      for (final c in capsules)
        if (c.isComplete) c.markLoaded() else c.copyWith(),
    ];
  }

  List<Capsule> _applyPour(List<Capsule> capsules, Move move) {
    final next = capsules.map((c) => c.copyWith()).toList();
    final type = next[move.from].top!;
    final count = move.count;
    next[move.from] = next[move.from].withTopRunRemoved(count);
    next[move.to] = next[move.to].withTopRunAdded(type, count);
    return next;
  }

  String _fingerprint(List<Capsule> capsules) {
    final buf = StringBuffer();
    for (final c in capsules) {
      if (c.loaded) {
        buf.write('L${c.capacity};');
        continue;
      }
      buf.write('c${c.capacity}:');
      for (final ch in c.characters) {
        buf.write(ch.index);
      }
      buf.write(';');
    }
    return buf.toString();
  }
}

class _Node {
  const _Node({
    required this.capsules,
    required this.loaded,
    required this.depth,
  });

  final List<Capsule> capsules;
  final int loaded;
  final int depth;
}
