import { createHash, randomUUID } from "node:crypto";
import { sql, transaction } from "./db.js";
import { HttpError } from "./http.js";
import { nicknameKey, parseNickname, publicNickname } from "./nickname.js";
import { TOTAL_LEVELS, isPlausibleClear, isValidLevel, scoreOf } from "./rules.js";

export const RANKING_LIMIT = 100;
export const MAX_NEW_PLAYERS_PER_HOUR = 1000;

// No 0/O, 1/I/L or U, so a handwritten code reads back unambiguously.
// RankingController in lib/ranking/ makes the codes.
const CODE = /^[2-9A-HJKMNP-TV-Z]{12}$/;
function hashCode(code, invalid = new HttpError(401, "unknown_code")) {
  const compact = String(code ?? "").toUpperCase().replace(/[\s-]/g, "");
  if (!CODE.test(compact)) throw invalid;
  return createHash("sha256").update(compact).digest("hex");
}

/**
 * Creates a player who will be recognised by `code`.
 *
 * The client makes the code so that a retry after a lost response is
 * recognised, instead of finding its own nickname taken.
 */
export async function registerPlayer(body) {
  const nickname = parseNickname(body?.nickname);
  const key = nicknameKey(nickname);
  const codeHash = hashCode(body?.code, new HttpError(400, "invalid_code"));
  const [{ count }] = await sql(
    "select count(*)::int as count from players where created_at > now() - interval '1 hour'",
  );
  if (count >= MAX_NEW_PLAYERS_PER_HOUR) throw new HttpError(429, "too_many_players");

  await sql(
    `insert into players (id, nickname, nickname_key, code_hash) values ($1, $2, $3, $4)
     on conflict do nothing`,
    [randomUUID(), nickname, key, codeHash],
  );
  const [player] = await sql(
    "select id, nickname from players where nickname_key = $1 and code_hash = $2",
    [key, codeHash],
  );
  if (!player) throw new HttpError(409, "nickname_taken");
  return player;
}

/** The caller's own profile, records and rank. */
export async function readMe(code) {
  const [player] = await sql("select * from players where code_hash = $1", [hashCode(code)]);
  if (!player) throw new HttpError(401, "unknown_code");
  const records = await sql(
    "select level, best_seconds as seconds from level_records where player_id = $1 order by level",
    [player.id],
  );
  return {
    id: player.id,
    nickname: publicNickname(player.nickname),
    unlockedLevel: player.unlocked_level,
    records,
    topLevel: player.top_level,
    totalSeconds: player.total_seconds,
    rank: await rankOf(player),
  };
}

async function rankOf(player) {
  if (player.top_level === 0) return null;
  const [{ ahead }] = await sql(
    `select count(*)::int as ahead
       from players p, (select * from players where id = $1) me
      where p.top_level > me.top_level
         or (p.top_level = me.top_level
             and (p.total_seconds, p.ranked_at, p.id) < (me.total_seconds, me.ranked_at, me.id))`,
    [player.id],
  );
  return ahead + 1;
}

/** Merge best times into the caller's records. Slower times are ignored. */
export async function submitRecords(code, body) {
  const codeHash = hashCode(code);
  const records = body?.records ?? [];
  if (!Array.isArray(records) || records.length > TOTAL_LEVELS) throw new HttpError(400, "invalid_records");
  const submittedLevel = body?.unlockedLevel ?? 1;
  if (!isValidLevel(submittedLevel)) throw new HttpError(400, "invalid_level");
  // Skipped rather than refused: the client resends all its records each time,
  // so one bad entry would otherwise block every later upload.
  const plausible = records.filter((record) => isPlausibleClear(record?.level, record?.seconds));

  await transaction(async (query) => {
    const [player] = await query("select * from players where code_hash = $1 for update", [codeHash]);
    if (!player) throw new HttpError(401, "unknown_code");

    const best = new Map(
      (await query("select level, best_seconds from level_records where player_id = $1", [player.id])).map((row) => [
        row.level,
        row.best_seconds,
      ]),
    );
    const improved = new Set();
    for (const { level, seconds } of plausible) {
      if (seconds >= (best.get(level) ?? Infinity)) continue;
      best.set(level, seconds);
      improved.add(level);
    }
    if (improved.size > 0) {
      const levels = [...improved];
      await query(
        `insert into level_records (player_id, level, best_seconds)
         select $1, * from unnest($2::int[], $3::int[])
         on conflict (player_id, level)
         do update set best_seconds = excluded.best_seconds, updated_at = now()`,
        [player.id, levels, levels.map((level) => best.get(level))],
      );
    }

    const unlockedLevel = Math.max(player.unlocked_level, submittedLevel);
    const { topLevel, totalSeconds } = scoreOf(best, unlockedLevel);
    // ranked_at breaks exact ties in favour of whoever got there first.
    await query(
      `update players
          set unlocked_level = $2,
              ranked_at = case when top_level = $3 and total_seconds = $4 then ranked_at else now() end,
              top_level = $3,
              total_seconds = $4
        where id = $1`,
      [player.id, unlockedLevel, topLevel, totalSeconds],
    );
  });
  return readMe(code);
}

export async function readRanking() {
  const rows = await sql(
    `select nickname, top_level, total_seconds from players
      where top_level > 0
      order by top_level desc, total_seconds, ranked_at, id
      limit $1`,
    [RANKING_LIMIT],
  );
  return rows.map((row, index) => ({
    rank: index + 1,
    nickname: publicNickname(row.nickname),
    topLevel: row.top_level,
    totalSeconds: row.total_seconds,
  }));
}
