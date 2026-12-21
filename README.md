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
- Placeholder character art via `CharacterArt` mapping — set `assetPath` / swap
  `CharacterWidget` rendering when real art lands under `assets/`

## Layout

- `lib/game/` — pure models & rules (no Flutter widgets)
- `lib/controllers/` — timer, undo snapshot, progress
- `lib/ui/` — screens & widgets
- `test/game/` — unit tests for engine & generator
