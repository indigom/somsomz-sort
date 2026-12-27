// Words nicknames may not contain. Adding one here also hides matching names
// that are already registered, from the next publish on.
// Matching rules are in nickname.js.

export const BLOCKED = [
  // Korean
  "시발", "씨발", "씨이발", "시팔", "씨팔", "쉬발", "슈발", "씌발", "쓰발", "씨벌", "시벌놈", "씨부랄", "씨브랄",
  "병신", "븅신", "빙신", "지랄", "좆", "좃까", "좃같", "존나", "썅",
  "개새끼", "개새기", "개색끼", "개색기", "개세끼", "개쉐이", "씹새", "십새끼", "이새끼", "미친새끼", "호로새끼", "호로자식",
  "씹년", "씹놈", "씹창", "씹할", "미친년", "미친놈", "개년", "쌍년", "쌍놈", "썅년", "창녀", "창년", "화냥년", "걸레년",
  "느금마", "느금", "느그엄마", "느그애미", "니애미", "니에미", "니애비", "느개비", "엠창", "앰창",
  "섹스", "쎅스", "섹파", "강간", "봊", "포르노", "짱깨", "쪽바리", "깜둥이",
  "ㅅㅂ", "ㅆㅂ", "ㅂㅅ", "ㅄ", "ㅈㄹ", "ㅈㄴ", "ㅅㄲ", "ㄴㄱㅁ",
  // Korean typed on an English keyboard, or romanized
  "tlqkf", "qudtls", "sibal", "ssibal", "byungsin",
  // English
  "fuck", "fvck", "fck", "shit", "bitch", "cunt", "pussy", "nigger", "nigga", "faggot", "whore", "slut",
  "bastard", "asshole", "penis", "vagina", "porn", "jizz", "retard", "hitler",
];

/** Blocked only as the whole name: these sit inside too many ordinary words. */
export const BLOCKED_ALONE = [
  "보지", "자지", "자위", "새끼",
  "sex", "dick", "cock", "rape", "anal", "cum", "fag", "ass", "nazi", "kike", "chink",
];

/** Ordinary words that happen to contain a blocked one. */
export const ALLOWED = [
  "시발점", "시발역", "다시발견", "다시발표", "다시발사", "다시발전", "다시발레", "다시팔",
  "아저씨발", "아가씨발", "솜씨발휘", "글씨발", "아저씨팔", "질병신고", "건강간식", "건강간호", "에섹스",
  "scunthorpe", "pussycat", "ashita", "matsushita", "yamashita", "kinoshita", "morishita", "miyashita",
];
