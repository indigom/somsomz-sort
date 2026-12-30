import { ALLOWED, BLOCKED, BLOCKED_ALONE } from "./blocked-words.js";
import { HttpError } from "./http.js";

/** Shown in place of a registered name that the filter now blocks. */
export const HIDDEN_NICKNAME = "익명";

const ALLOWED_CHARACTERS = /^[\p{L}\p{N}][\p{L}\p{N} _-]*$/u;
// Unicode counts these blank Hangul fillers as letters.
const INVISIBLE = /[\u115f\u1160\u3164\uffa0]/;

/** The cleaned-up nickname, or an error the player can act on. */
export function parseNickname(value) {
  if (typeof value !== "string") throw new HttpError(400, "invalid_nickname");
  const nickname = value.normalize("NFC").trim().replace(/\s+/g, " ");
  const length = [...nickname].length;
  if (length < 2 || length > 12 || !ALLOWED_CHARACTERS.test(nickname) || INVISIBLE.test(nickname)) {
    throw new HttpError(400, "invalid_nickname");
  }
  if (isBlockedNickname(nickname)) throw new HttpError(400, "blocked_nickname");
  return nickname;
}

/** Two nicknames with the same key count as the same name. */
export function nicknameKey(nickname) {
  return fold(nickname).replace(/[\s_-]/g, "");
}

export function publicNickname(nickname) {
  return isBlockedNickname(nickname) ? HIDDEN_NICKNAME : nickname;
}

export function isBlockedNickname(nickname) {
  const words = fold(nickname).split(/[\s_-]+/).filter(Boolean);
  const merged = words.map(mergeLooseFinals);
  const readings = [
    words.map(asPart),
    merged.map(asPart),
    merged.map((word) => keepOnly(word, /[\uac00-\ud7a3\u1100-\u11ff]/)),
    words.map((word) => keepOnly(word, /[a-z]/)),
    words.map((word) => keepOnly(readDigitsAsLetters(word), /[a-z]/)),
  ];
  return readings.some(readsAsBlocked);
}

/**
 * NFKC also joins loose jamo, so "ㅅㅣ발" reads as "시발". Lists go through
 * the same step, which keeps "ㅅㅂ" comparable.
 */
function fold(text) {
  return text.normalize("NFKC").toLowerCase();
}

const blocked = BLOCKED.map(fold);
const blockedAlone = new Set(BLOCKED_ALONE.map(fold));
const allowed = ALLOWED.map(fold);

function readsAsBlocked(parts) {
  const texts = parts.map(({ text }) => squeeze(text));
  if (blockedAlone.has(texts.join(""))) return true;

  let name = "";
  const wordStarts = new Set();
  const breaks = [];
  texts.forEach((text, index) => {
    if (parts[index].startsWord) wordStarts.add(name.length);
    breaks.push(name.length);
    name += allowed.reduce((rest, word) => rest.replaceAll(word, "\n"), text);
  });

  return blocked.some((word) => {
    for (let at = name.indexOf(word); at >= 0; at = name.indexOf(word, at + 1)) {
      const crossesBreak = breaks.some((b) => b > at && b < at + word.length);
      // "시 발" is a disguise, "다시 발사" and "push it" are not: across a
      // space, the match has to begin where a word begins.
      if (!crossesBreak || wordStarts.has(at)) return true;
    }
    return false;
  });
}

function asPart(text) {
  return { text, startsWord: true };
}

/** Drops filler such as the 1 in "시1발". */
function keepOnly(word, pattern) {
  const characters = [...word];
  return {
    text: characters.filter((c) => pattern.test(c)).join(""),
    startsWord: pattern.test(characters[0]),
  };
}

/** "fuuuuck" → "fuck" */
function squeeze(text) {
  return text.replace(/(.)\1{2,}/gu, "$1");
}

const DIGIT_LETTERS = { 0: "o", 1: "i", 3: "e", 4: "a", 5: "s", 7: "t" };

/** "sh1t" → "shit". Trailing digits stay, or "fish17" would match too. */
function readDigitsAsLetters(word) {
  return word.replace(/\d(?=.*[a-z])/g, (digit) => DIGIT_LETTERS[digit] ?? digit);
}

// Final-consonant index for each initial consonant ㄱ…ㅎ; 0 where none exists.
const FINALS = [1, 2, 4, 7, 0, 8, 16, 17, 0, 19, 20, 21, 22, 0, 23, 24, 25, 26, 27];

/** "씨바ㄹ" → "씨발" */
function mergeLooseFinals(word) {
  return word.replace(/([\uac00-\ud7a3])([\u1100-\u1112])/g, (pair, syllable, consonant) => {
    const code = syllable.charCodeAt(0);
    const final = FINALS[consonant.charCodeAt(0) - 0x1100];
    const isOpen = (code - 0xac00) % 28 === 0;
    return isOpen && final > 0 ? String.fromCharCode(code + final) : pair;
  });
}
