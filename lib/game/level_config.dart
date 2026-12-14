/// Shared level-count constant used by UI and tests.
class LevelConfig {
  static const int totalLevels = 100;
}

/// Capsule tube capacity by level band.
///
/// L1–24 → 4, L25–49 → 5, L50–74 → 6, L75–100 → 7.
/// Single source of truth — use everywhere (generator, engine, UI).
int capsuleCapacityForLevel(int level) {
  final L = level.clamp(1, LevelConfig.totalLevels);
  if (L <= 24) return 4;
  if (L <= 49) return 5;
  if (L <= 74) return 6;
  return 7;
}
