import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart'
    show GameState, LevelOutcome;
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(characters: [CharacterType.aqua, CharacterType.coral]),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );
  });

  test('applies move immediately and locks briefly for jump', () {
    controller.tapCapsule(0); // select
    expect(controller.state!.selectedIndex, 0);

    controller.tapCapsule(2); // move coral onto empty
    expect(controller.isJumpAnimating, isTrue);
    expect(controller.characterJump!.from, 0);
    expect(controller.characterJump!.to, 2);
    // Board already updated.
    expect(controller.state!.capsules[0].characters, [CharacterType.aqua]);
    expect(controller.state!.capsules[2].characters, [CharacterType.coral]);
    expect(controller.state!.selectedIndex, isNull);

    controller.completeCharacterJump();
    expect(controller.isJumpAnimating, isFalse);
  });

  test('locks taps during jump but queues one', () {
    controller.tapCapsule(0);
    controller.tapCapsule(2);
    expect(controller.isJumpAnimating, isTrue);
    expect(controller.isBoardLocked, isTrue);

    controller.tapCapsule(1); // queued
    expect(controller.state!.selectedIndex, isNull);

    controller.completeCharacterJump();
    expect(controller.state!.selectedIndex, 1);
  });

  test('load FX does not lock the board', () {
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );
    controller.tapCapsule(1);
    controller.tapCapsule(2);
    controller.completeCharacterJump();
    // Aqua is already complete → load FX starts; board stays unlocked.
    expect(controller.loadFx, isNotNull);
    expect(controller.isBoardLocked, isFalse);
    controller.tapCapsule(1);
    expect(controller.state!.selectedIndex, isNull); // empty after move
  });

  test('illegal target keeps selection and pulses reject feedback', () {
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(characters: [CharacterType.aqua]),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );
    controller.tapCapsule(0);
    controller.tapCapsule(1); // aqua onto coral — illegal
    expect(controller.isJumpAnimating, isFalse);
    expect(controller.state!.selectedIndex, 0);
    expect(controller.rejectTargetIndex, 1);
    expect(controller.rejectPulse, greaterThan(0));
  });

  test('illegal whole-run fit pulses reject and keeps selection', () {
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );
    controller.tapCapsule(0);
    controller.tapCapsule(1); // run of 3 into 1 free slot — illegal
    expect(controller.isJumpAnimating, isFalse);
    expect(controller.state!.selectedIndex, 0);
    expect(controller.rejectTargetIndex, 1);
  });

  test('group jump moves whole top run and undo restores it', () {
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(),
          Capsule(),
          Capsule(characters: [CharacterType.lime]),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );
    controller.tapCapsule(0);
    controller.tapCapsule(1);
    expect(controller.characterJump!.count, 2);
    expect(controller.state!.capsules[1].characters.length, 2);
    expect(controller.state!.capsules[0].characters, [CharacterType.coral]);
    expect(controller.state!.outcome, LevelOutcome.playing);

    controller.completeCharacterJump();
    expect(controller.isBoardLocked, isFalse);
    controller.undo();
    expect(controller.state!.capsules[0].characters, [
      CharacterType.coral,
      CharacterType.aqua,
      CharacterType.aqua,
    ]);
    expect(controller.state!.capsules[1].isEmpty, isTrue);
  });

  test('undo recovers from a whole-run dead-end', () {
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(),
          Capsule(characters: [CharacterType.lime]),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );
    controller.tapCapsule(0);
    controller.tapCapsule(1); // fills only empty → dead-end under whole-run
    controller.completeCharacterJump();
    expect(controller.state!.outcome, LevelOutcome.failedDeadEnd);
    controller.undo();
    expect(controller.state!.outcome, LevelOutcome.playing);
    expect(controller.state!.capsules[0].characters, [
      CharacterType.coral,
      CharacterType.aqua,
      CharacterType.aqua,
    ]);
    expect(controller.state!.capsules[1].isEmpty, isTrue);
  });
}
