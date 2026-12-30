import assert from "node:assert/strict";
import { test } from "node:test";
import { isBlockedNickname, parseNickname } from "../server/nickname.js";

test("blocks profanity and common disguises", () => {
  const names = [
    "시발", "개씨발놈", "시 발", "시_발", "시1발", "시x발", "ㅅㅣ발", "씨바ㄹ", "ㅅㅂ", "나는ㅅㅂ", "ㅅ1ㅂ",
    "병신", "개새끼", "보지", "보지123",
    "fuck", "FUCK", "ｆｕｃｋ", "f u c k", "fu ck you", "fuuuuck", "sh1t", "a55hole", "tlqkf", "sex69", "s3x",
  ];
  for (const name of names) assert.ok(isBlockedNickname(name), name);
  assert.throws(() => parseNickname("시발"), { code: "blocked_nickname" });
});

test("lets ordinary names through", () => {
  const names = [
    "솜솜이", "우주토끼", "별 고양이", "moon_cat", "ㅋㅋㅋ", "시바견", "시발점", "다시 발사", "다시발사", "1시 발사",
    "보지마", "자지마세요", "아기새끼양", "건강간식", "미니미니", "팔등신", "아저씨 발냄새",
    "push it", "cash item", "fish17", "grape", "cocktail", "Essex", "Dickens", "ashita", "class", "assassin", "peacock",
  ];
  for (const name of names) assert.ok(!isBlockedNickname(name), name);
});
