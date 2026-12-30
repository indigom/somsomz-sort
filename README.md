# Magic Sort

Flutter ball-sort puzzle (Android + iOS + Web). Astronauts/aliens crash-landed on Earth — sort them into capsules and load the rocket before villains arrive.

## Run

```bash
export PATH="$HOME/flutter/bin:$PATH"   # if needed
cd /home/ubuntu/workspace/magic_sort
flutter pub get
flutter run                 # device / emulator
flutter run -d chrome       # web
flutter test
flutter analyze
```

## Features

- Ball-sort moves (tap source → target); capsule capacity 4
- Completed capsules auto-load onto the rocket; clear when all are loaded
- Countdown timer; villains approach the rocket as time runs out
- Fail on timeout or dead-end (no legal moves)
- **100 levels** with ramping types (3→8), capsule count, scramble depth, and timer
- Solvable level generation (reverse-scramble from solved state)
- Level select with local progress (`shared_preferences`)
- Undo once per level; restart; shuffle the opening deal before the first pour; Korean UI copy
- Looping BGM and cues for select, failed pour, completed capsule, crane haul, and level result
- Online ranking: highest cleared level first, then the shorter sum of best times. A level with no recorded time counts as its full time limit. Players join with a nickname, no login, and move to another device with a recovery code
- Placeholder character art via `CharacterArt` mapping — set `assetPath` / swap
  `CharacterWidget` rendering when real art lands under `assets/`

## Layout

- `lib/game/` — pure models & rules (no Flutter widgets)
- `lib/controllers/` — timer, undo snapshot, progress
- `lib/ui/` — screens & widgets
- `test/game/` — unit tests for engine & generator
- `lib/ranking/` — ranking API client, identity, and sync
- `api/`, `server/` — ranking API (Node); `server/rules.js` mirrors the level timer and type counts
- `migrations/` — Postgres schema. Additive only; never edit a published file
- `test_server/` — API tests

## Ranking server

```bash
npm install
npm test                                   # API tests, on in-memory Postgres (PGlite)
flutter build web --release -o /tmp/web
npm run dev -- /tmp/web 8790               # game and API on http://127.0.0.1:8790
```

Without `DATABASE_URL` the data lives in memory and is gone after a restart. The published app gets its own Postgres, and `npm run build` applies new migrations to it. The server stores only a hash of each recovery code, so a lost code cannot be looked up.

Each nickname belongs to one player; case, spaces, `-` and `_` do not make a name different. Blocked words are in `server/blocked-words.js`. Adding a word there also shows matching registered names as `익명` after the next publish.

The published site is the committed `public/` folder, so client changes go live only after it is rebuilt.
