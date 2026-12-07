/// A single pour from [from] capsule index to [to] capsule index.
class Move {
  final int from;
  final int to;

  const Move(this.from, this.to);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Move && from == other.from && to == other.to;

  @override
  int get hashCode => Object.hash(from, to);

  @override
  String toString() => 'Move($from → $to)';
}
