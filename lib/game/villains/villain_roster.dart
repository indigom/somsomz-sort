import 'villain_id.dart';

export 'villain_id.dart';

/// Which villains appear on the rocket approach track for [level].
///
/// Single source of truth for the L1…100 roster. Order is paint/lead order
/// (first entry is visually leading / top of the pack). Final boss [VillainId.v5]
/// leads from L90 onward.
///
/// Full band table: Project store `docs/villain-level-roster.md`.
List<VillainId> villainsForLevel(int level) {
  final L = level < 1 ? 1 : level;

  if (L >= 100) {
    return const [
      VillainId.v5,
      VillainId.v1,
      VillainId.v2,
      VillainId.v3,
      VillainId.v4,
    ];
  }

  // L90–99: boss appears, then other villains join in succession.
  if (L >= 90) {
    return switch (L) {
      90 => const [VillainId.v5],
      91 => const [VillainId.v5, VillainId.v1],
      92 => const [VillainId.v5, VillainId.v1, VillainId.v2],
      93 => const [VillainId.v5, VillainId.v1, VillainId.v2, VillainId.v3],
      _ => const [
          VillainId.v5,
          VillainId.v1,
          VillainId.v2,
          VillainId.v3,
          VillainId.v4,
        ], // 94–99
    };
  }

  // L1–89: 5-level bands (L86–89 is a short tail of the last mid band).
  final band = (L - 1) ~/ 5; // 0…17 for L1–89
  return switch (band) {
    // Early: single, then rotating pairs (user-specified through L21–25).
    0 => const [VillainId.v1], // L1–5
    1 => const [VillainId.v1, VillainId.v2], // L6–10
    2 => const [VillainId.v2, VillainId.v3], // L11–15
    3 => const [VillainId.v3, VillainId.v4], // L16–20
    4 => const [VillainId.v1, VillainId.v3], // L21–25
    5 => const [VillainId.v2, VillainId.v4], // L26–30
    6 => const [VillainId.v1, VillainId.v4], // L31–35
    // Mid: grow to triples, rotate membership.
    7 => const [VillainId.v1, VillainId.v2, VillainId.v3], // L36–40
    8 => const [VillainId.v2, VillainId.v3, VillainId.v4], // L41–45
    9 => const [VillainId.v1, VillainId.v3, VillainId.v4], // L46–50
    10 => const [VillainId.v1, VillainId.v2, VillainId.v4], // L51–55
    // Late mid: full 1–4 roster (no boss yet).
    _ => const [
        VillainId.v1,
        VillainId.v2,
        VillainId.v3,
        VillainId.v4,
      ], // L56–89
  };
}
