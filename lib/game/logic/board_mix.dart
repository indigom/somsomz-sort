import '../models/capsule.dart';
import '../models/character_type.dart';

/// Start-board mixing metrics for scramble quality gates.
class BoardMixMetrics {
  const BoardMixMetrics({
    required this.maxRunLength,
    required this.avgDistinctTypes,
    required this.adjacentSameRatio,
    required this.filledCapsuleCount,
    required this.adjacentPairCount,
  });

  /// Longest contiguous same-type run across filled tubes.
  final int maxRunLength;

  /// Mean distinct character types per filled tube.
  final double avgDistinctTypes;

  /// Fraction of vertical adjacent pairs that share a type (0…1).
  final double adjacentSameRatio;

  final int filledCapsuleCount;
  final int adjacentPairCount;

  /// Mixing gates. Slightly looser for tall tubes (cap ≥ 6).
  bool isWellMixed({int capacity = 4}) {
    if (filledCapsuleCount <= 0) return false;
    final maxRunLimit = capacity >= 6 ? 3 : 2;
    final adjLimit = capacity >= 6 ? 0.65 : 0.55;
    final minDistinct = capacity >= 6 ? 1.40 : 1.50;
    if (maxRunLength > maxRunLimit) return false;
    if (avgDistinctTypes < minDistinct) return false;
    if (adjacentSameRatio > adjLimit) return false;
    return true;
  }

  @override
  String toString() =>
      'mix(maxRun=$maxRunLength, avgTypes=${avgDistinctTypes.toStringAsFixed(2)}, '
      'adjSame=${(adjacentSameRatio * 100).toStringAsFixed(0)}%)';
}

/// Evaluate mixing on a scrambled board (skips empty / loaded tubes).
BoardMixMetrics evaluateBoardMix(List<Capsule> capsules) {
  var maxRun = 0;
  var distinctSum = 0;
  var filled = 0;
  var adjPairs = 0;
  var adjSame = 0;

  for (final c in capsules) {
    if (c.loaded || c.isEmpty) continue;
    filled++;
    final types = <CharacterType>{};
    for (final ch in c.characters) {
      types.add(ch);
    }
    distinctSum += types.length;

    var run = 1;
    if (c.characters.isNotEmpty) maxRun = maxRun < 1 ? 1 : maxRun;
    for (var i = 1; i < c.characters.length; i++) {
      adjPairs++;
      if (c.characters[i] == c.characters[i - 1]) {
        adjSame++;
        run++;
        if (run > maxRun) maxRun = run;
      } else {
        run = 1;
      }
    }
  }

  return BoardMixMetrics(
    maxRunLength: maxRun,
    avgDistinctTypes: filled == 0 ? 0 : distinctSum / filled,
    adjacentSameRatio: adjPairs == 0 ? 0 : adjSame / adjPairs,
    filledCapsuleCount: filled,
    adjacentPairCount: adjPairs,
  );
}

/// Longest contiguous run inside one tube.
int capsuleMaxRunLength(Capsule c) {
  if (c.characters.isEmpty) return 0;
  var run = 1;
  var best = 1;
  for (var i = 1; i < c.characters.length; i++) {
    if (c.characters[i] == c.characters[i - 1]) {
      run++;
      if (run > best) best = run;
    } else {
      run = 1;
    }
  }
  return best;
}
