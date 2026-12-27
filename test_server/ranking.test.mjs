import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";
import { GET as getMe } from "../api/me.js";
import { POST as postPlayer } from "../api/players.js";
import { GET as getRanking } from "../api/ranking.js";
import { POST as postRecords } from "../api/records.js";
import { sql } from "../server/db.js";
import { MAX_NEW_PLAYERS_PER_HOUR } from "../server/players.js";
import { minClearSeconds, timeLimitSeconds } from "../server/rules.js";

const post = (handler, body, code) =>
  handler(
    new Request("http://localhost/api", {
      method: "POST",
      headers: { "content-type": "application/json", ...(code ? { "x-player-code": code } : {}) },
      body: JSON.stringify(body),
    }),
  );
const me = (code) => getMe(new Request("http://localhost/api", { headers: code ? { "x-player-code": code } : {} }));
let codes = 0;
const newCode = () => `TEST-CDEF-${String(codes++).padStart(4, "0").replace(/[01]/g, (d) => (d === "0" ? "X" : "Y"))}`;
const register = async (nickname) => {
  const code = newCode();
  const response = await post(postPlayer, { nickname, code });
  assert.equal(response.status, 200);
  return { ...(await response.json()), code };
};
const submit = async (code, records, unlockedLevel) =>
  (await post(postRecords, { records, unlockedLevel }, code)).json();
const ranking = async () => (await (await getRanking(new Request("http://localhost/api"))).json()).players;

beforeEach(async () => {
  await sql("delete from players");
});

test("ranks by level first, then by the shorter total time", async () => {
  const slow = await register("느린이");
  const fast = await register("빠른이");
  const high = await register("고레벨");
  await submit(slow.code, [{ level: 1, seconds: 40 }, { level: 2, seconds: 40 }]);
  await submit(fast.code, [{ level: 1, seconds: 20 }, { level: 2, seconds: 30 }]);
  const mine = await submit(high.code, [1, 2, 3].map((level) => ({ level, seconds: 80 })));
  assert.equal(mine.rank, 1);
  assert.deepEqual(await ranking(), [
    { rank: 1, nickname: "고레벨", topLevel: 3, totalSeconds: 240 },
    { rank: 2, nickname: "빠른이", topLevel: 2, totalSeconds: 50 },
    { rank: 3, nickname: "느린이", topLevel: 2, totalSeconds: 80 },
  ]);
});

test("a level with no record counts as its full time limit", async () => {
  const { code } = await register("기존유저");
  const mine = await submit(code, [{ level: 3, seconds: 30 }]);
  assert.equal(mine.topLevel, 3);
  assert.equal(mine.totalSeconds, timeLimitSeconds(1) + timeLimitSeconds(2) + 30);
});

test("keeps the best time and never lowers the unlocked level", async () => {
  const { code } = await register("기록왕");
  await submit(code, [{ level: 1, seconds: 30 }], 12);
  const mine = await submit(code, [{ level: 1, seconds: 50 }], 2);
  assert.deepEqual(mine.records, [{ level: 1, seconds: 30 }]);
  assert.equal(mine.unlockedLevel, 12);
});

test("an exact tie goes to whoever got there first, and resubmitting keeps the place", async () => {
  const first = await register("먼저");
  const second = await register("나중");
  await submit(first.code, [{ level: 1, seconds: 30 }]);
  await submit(second.code, [{ level: 1, seconds: 30 }]);
  assert.equal((await submit(first.code, [{ level: 1, seconds: 30 }])).rank, 1);
  assert.equal((await (await me(second.code)).json()).rank, 2);
});

test("a nickname belongs to one player, however it is spelled", async () => {
  await register("Moon Cat");
  for (const nickname of ["Moon Cat", "moon_cat", "MOONCAT", "ｍｏｏｎ-cat"]) {
    const response = await post(postPlayer, { nickname, code: newCode() });
    assert.equal(response.status, 409, nickname);
    assert.equal((await response.json()).error, "nickname_taken");
  }
  assert.equal((await post(postPlayer, { nickname: "Moon Cat 2", code: newCode() })).status, 200);
});

test("only one of several simultaneous registrations gets the nickname", async () => {
  const responses = await Promise.all(
    Array.from({ length: 5 }, () => post(postPlayer, { nickname: "동시에", code: newCode() })),
  );
  assert.deepEqual(responses.map((r) => r.status).sort(), [200, 409, 409, 409, 409]);
});

test("repeating a registration with the same code returns the same player", async () => {
  const first = await register("재시도");
  const again = await (await post(postPlayer, { nickname: "재시도", code: first.code })).json();
  assert.equal(again.id, first.id);
});

test("registration needs a well-formed code", async () => {
  for (const code of [undefined, "", "1234", "OOOO-OOOO-OOOO", 12]) {
    assert.equal((await post(postPlayer, { nickname: "코드", code })).status, 400, String(code));
  }
});

test("a registered name that the filter blocks later is hidden", async () => {
  const { code } = await register("나중금지");
  await submit(code, [{ level: 1, seconds: 30 }]);
  await sql("update players set nickname = '시발'");
  assert.equal((await ranking())[0].nickname, "익명");
  assert.equal((await (await me(code)).json()).nickname, "익명");
});

test("the recovery code is stored only as a hash and restores loosely typed input", async () => {
  const { code, id } = await register("복구");
  const stored = JSON.stringify(await sql("select * from players"));
  assert.ok(!stored.includes(code) && !stored.includes(code.replaceAll("-", "")));
  const restored = await (await me(` ${code.toLowerCase().replaceAll("-", " ")} `.trim())).json();
  assert.equal(restored.id, id);
});

test("the ranking exposes no ids or codes", async () => {
  const { code } = await register("공개");
  await submit(code, [{ level: 1, seconds: 30 }]);
  assert.deepEqual(Object.keys((await ranking())[0]).sort(), ["nickname", "rank", "topLevel", "totalSeconds"]);
});

test("rejects unknown or missing codes", async () => {
  assert.equal((await me("AAAA-BBBB-CCCC")).status, 401);
  assert.equal((await me()).status, 401);
  assert.equal((await post(postRecords, { records: [] }, "AAAA-BBBB-CCCC")).status, 401);
});

test("levels cleared before times were recorded still count", async () => {
  const { code } = await register("기존유저");
  const mine = await submit(code, [], 5);
  assert.equal(mine.topLevel, 4);
  assert.equal(mine.totalSeconds, [1, 2, 3, 4].reduce((sum, level) => sum + timeLimitSeconds(level), 0));
  assert.equal(mine.rank, 1);
});

test("a player with nothing cleared is not ranked", async () => {
  const { code } = await register("새내기");
  assert.equal((await submit(code, [], 1)).rank, null);
  assert.deepEqual(await ranking(), []);
});

test("ignores impossible records and keeps the valid ones", async () => {
  const { code } = await register("조작");
  const bad = [
    { level: 0, seconds: 30 },
    { level: 101, seconds: 30 },
    { level: 1.5, seconds: 30 },
    { level: 1, seconds: minClearSeconds(1) - 1 },
    { level: 1, seconds: timeLimitSeconds(1) + 1 },
    { level: 1, seconds: "30" },
    null,
  ];
  for (const record of bad) {
    const mine = await submit(code, [{ level: 2, seconds: 30 }, record]);
    assert.deepEqual(mine.records, [{ level: 2, seconds: 30 }], JSON.stringify(record));
  }
  for (const body of [{ records: "x" }, { records: Array(101).fill({}) }, { unlockedLevel: 101 }]) {
    assert.equal((await post(postRecords, body, code)).status, 400);
  }
});

test("validates nicknames", async () => {
  for (const nickname of ["", "a", "a".repeat(13), "<b>x</b>", "줄\u0000바꿈", "\u3164\u3164", 12, undefined]) {
    assert.equal((await post(postPlayer, { nickname, code: newCode() })).status, 400, String(nickname));
  }
  assert.equal((await register("  별  토끼 ")).nickname, "별 토끼");
});

test("caps how many players can be created per hour", async () => {
  await sql(
    `insert into players (id, nickname, nickname_key, code_hash)
     select gen_random_uuid(), 'x', n::text, n::text from generate_series(1, $1::int) n`,
    [MAX_NEW_PLAYERS_PER_HOUR],
  );
  assert.equal((await post(postPlayer, { nickname: "초과", code: newCode() })).status, 429);
});
