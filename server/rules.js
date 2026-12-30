// Mirrors LevelGenerator in lib/game/logic/level_generator.dart.
// test/ranking/server_rules_parity_test.dart fails when the two drift apart.
export const TOTAL_LEVELS = 100;

const TIMER_START_SECONDS = 90;
const TIMER_END_SECONDS = 250;

/** Time limit of `level`, in whole seconds. */
export function timeLimitSeconds(level) {
  const span = TOTAL_LEVELS - 1;
  return Math.round(TIMER_START_SECONDS + ((TIMER_END_SECONDS - TIMER_START_SECONDS) * (level - 1)) / span);
}

function typeCount(level) {
  if (level <= 10) return 3;
  if (level <= 25) return 4;
  if (level <= 40) return 5;
  if (level <= 55) return 6;
  if (level <= 75) return 7;
  return 8;
}

/**
 * Fastest clear the game can produce. The crane hauls one capsule at a time
 * (about 2.58 s each) and the clock runs until it grabs the last one.
 */
export function minClearSeconds(level) {
  return Math.floor((typeCount(level) - 1) * 2.5) - 1;
}

export function isValidLevel(level) {
  return Number.isInteger(level) && level >= 1 && level <= TOTAL_LEVELS;
}

export function isPlausibleClear(level, seconds) {
  return (
    isValidLevel(level) &&
    Number.isInteger(seconds) &&
    seconds >= minClearSeconds(level) &&
    seconds <= timeLimitSeconds(level)
  );
}

/**
 * Highest cleared level, plus the summed best time of every level up to it.
 *
 * Clears from before times were recorded are only visible as unlocked levels:
 * having level N open means N-1 was cleared. A level with no record counts as
 * its full time limit, so a missing time is never an advantage.
 */
export function scoreOf(bestByLevel, unlockedLevel) {
  const topLevel = Math.max(unlockedLevel - 1, ...bestByLevel.keys());
  let totalSeconds = 0;
  for (let level = 1; level <= topLevel; level++) {
    totalSeconds += bestByLevel.get(level) ?? timeLimitSeconds(level);
  }
  return { topLevel, totalSeconds };
}
