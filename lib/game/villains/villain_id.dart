/// Stable villain identity for roster / art slots (walk frames later).
///
/// Numbers match design docs: villain 1…5. Final boss is [v5].
enum VillainId {
  v1(1),
  v2(2),
  v3(3),
  v4(4),
  v5(5);

  const VillainId(this.number);

  /// 1-based roster number.
  final int number;

  static VillainId? tryFromNumber(int n) {
    for (final id in VillainId.values) {
      if (id.number == n) return id;
    }
    return null;
  }

  static VillainId fromNumber(int n) {
    final id = tryFromNumber(n);
    if (id == null) {
      throw ArgumentError.value(n, 'n', 'VillainId must be 1…5');
    }
    return id;
  }
}
