/// A pour from [from] capsule index to [to] capsule index.
///
/// [count] is how many top-run characters actually moved (1…4). Legal-move
/// enumeration only cares about from/to; [count] is filled by [GameEngine.applyMove].
class Move {
  final int from;
  final int to;

  /// Characters poured in this move (same type). Defaults to 1 for legacy calls.
  final int count;

  const Move(this.from, this.to, {this.count = 1});

  Move withCount(int n) => Move(from, to, count: n);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Move && from == other.from && to == other.to && count == other.count;

  @override
  int get hashCode => Object.hash(from, to, count);

  @override
  String toString() => 'Move($from → $to ×$count)';
}
