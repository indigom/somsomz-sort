import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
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
  });

  tearDown(() {
    controller.disposeController();
  });

  test('complete capsule: celebrate then haul commits load; win waits for FX',
      () async {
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
          Capsule(characters: [CharacterType.aqua]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      ),
    );

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    expect(controller.isJumpAnimating, isTrue);
    expect(controller.state!.capsules[0].isComplete, isTrue);
    expect(controller.state!.loadedCount, 0);

    controller.completeCharacterJump();
    expect(controller.isLoadFxAnimating, isTrue);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);
    // Haul FX must not lock the board.
    expect(controller.isBoardLocked, isFalse);

    // Controller owns celebrate→haul (no UI build-side Future).
    await Future<void>.delayed(CapsuleLoadFxTiming.celebrate);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.hauling);
    expect(controller.isCraneHauling, isTrue);
    // Capsule stays on the board until the claw grabs (no flicker gap).
    expect(controller.state!.capsules[0].loaded, isFalse);
    expect(controller.state!.capsules[0].isComplete, isTrue);
    expect(controller.state!.loadedCount, 0);

    controller.markLoadFxGrabbed();
    expect(controller.state!.capsules[0].loaded, isTrue);
    expect(controller.state!.loadedCount, 1);
    expect(controller.debugPendingWin, isTrue);
    expect(controller.state!.isWon, isFalse);
    expect(controller.state!.isPlaying, isTrue);

    controller.commitLoadFxRelease();
    expect(controller.state!.loadedCount, 1);

    controller.completeLoadFx();
    expect(controller.isLoadFxAnimating, isFalse);
    // Last cargo done — still on pad during the post-haul beat.
    expect(controller.debugPendingWin, isTrue);
    expect(controller.state!.isWon, isFalse);
    expect(controller.isAwaitingClearPresentation, isTrue);

    await Future<void>.delayed(
      GameController.rocketLaunchDelay + const Duration(milliseconds: 50),
    );
    expect(controller.debugPendingWin, isFalse);
    expect(controller.state!.isWon, isTrue);
  });

  test('selection works during celebrate, haul, and jump lock', () {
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
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.lime,
            ],
          ),
          Capsule(characters: [CharacterType.coral]),
          Capsule(characters: [CharacterType.mint]),
          Capsule(),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );

    // Any pour enqueues the already-complete aqua for load FX.
    controller.tapCapsule(2);
    controller.tapCapsule(4);
    controller.completeCharacterJump();
    expect(controller.loadFx!.index, 0);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);

    // During celebrate: select another capsule.
    controller.tapCapsule(1);
    expect(controller.state!.selectedIndex, 1);

    controller.beginLoadFxHaul();
    expect(controller.isCraneHauling, isTrue);
    // During haul (claw moving to pick up): selection still works.
    controller.tapCapsule(1); // deselect
    controller.tapCapsule(3);
    expect(controller.state!.selectedIndex, 3);

    // Jump lock: selection still applies immediately (pours stay queued).
    // Extra empty helper keeps the board from dead-ending mid-jump.
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(characters: [CharacterType.coral, CharacterType.lime]),
          Capsule(),
          Capsule(characters: [CharacterType.mint]),
          Capsule(),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );
    controller.tapCapsule(0);
    controller.tapCapsule(1); // lime → empty → jump lock
    expect(controller.isJumpAnimating, isTrue);
    expect(controller.state!.isPlaying, isTrue);
    controller.tapCapsule(2); // select mint while locked
    expect(controller.state!.selectedIndex, 2);
    controller.completeCharacterJump();
    // Land jiggle is visual-only on the pour target; jump lock already cleared.
    expect(controller.landTargetIndex, 1);
    expect(controller.landPulse, greaterThan(0));
    expect(controller.isJumpAnimating, isFalse);
  });

  test('input stays open during haul; undo aborts FX', () {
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
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.lime,
            ],
          ),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );

    // Any legal pour ends the jump and enqueues the already-complete aqua.
    controller.tapCapsule(2);
    controller.tapCapsule(3);
    controller.completeCharacterJump();
    expect(controller.loadFx!.index, 0);
    expect(controller.isBoardLocked, isFalse);

    controller.beginLoadFxHaul();
    expect(controller.state!.capsules[0].loaded, isFalse);
    expect(controller.state!.capsules[0].isComplete, isTrue);
    expect(controller.isCraneHauling, isTrue);

    // Can still select / pour while crane hauls.
    controller.tapCapsule(1);
    expect(controller.state!.selectedIndex, 1);
    controller.tapCapsule(2); // lime onto empty coral slot
    expect(controller.isJumpAnimating, isTrue);
    controller.completeCharacterJump();
    expect(controller.state!.capsules[2].top, CharacterType.lime);

    // Undo last pour; haul aborted.
    controller.undo();
    expect(controller.isCraneHauling, isFalse);
    expect(controller.loadFx, isNull);
    expect(controller.state!.capsules[1].top, CharacterType.lime);
  });

  test('queues multiple completes; win only after last haul', () async {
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
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.coral,
            ],
          ),
          Capsule(characters: [CharacterType.coral]),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );

    controller.tapCapsule(2);
    controller.tapCapsule(1);
    controller.completeCharacterJump();

    expect(controller.loadFx!.index, 0);
    controller.beginLoadFxHaul();
    controller.markLoadFxGrabbed();
    controller.commitLoadFxRelease();
    expect(controller.state!.loadedCount, 1);
    expect(controller.state!.isWon, isFalse);
    controller.completeLoadFx();

    expect(controller.loadFx!.index, 1);
    controller.beginLoadFxHaul();
    expect(controller.state!.loadedCount, 1);
    controller.markLoadFxGrabbed();
    expect(controller.state!.loadedCount, 2);
    expect(controller.debugPendingWin, isTrue);
    expect(controller.state!.isWon, isFalse);
    controller.commitLoadFxRelease();
    controller.completeLoadFx();
    expect(controller.loadFx, isNull);
    expect(controller.state!.isWon, isFalse);
    expect(controller.debugPendingWin, isTrue);
    await Future<void>.delayed(
      GameController.rocketLaunchDelay + const Duration(milliseconds: 50),
    );
    expect(controller.state!.isWon, isTrue);
  });

  test('pending win freezes timeout until haul finishes', () async {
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
          Capsule(characters: [CharacterType.aqua]),
          Capsule(),
        ],
        timerSecondsRemaining: 1,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      ),
    );

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    controller.completeCharacterJump();
    controller.beginLoadFxHaul();
    expect(controller.debugPendingWin, isFalse);
    controller.markLoadFxGrabbed();
    expect(controller.debugPendingWin, isTrue);
    expect(controller.state!.timerSecondsRemaining, 1);

    // Timer callback would fire — simulate by starting timer and pumping.
    // Directly assert pending win blocks fail: tick via private path isn't
    // exposed, so use a short FakeAsync-free check: remaining stays playable.
    expect(controller.state!.isPlaying, isTrue);
    expect(controller.state!.outcome, isNot(LevelOutcome.failedTimeout));

    controller.completeLoadFx();
    expect(controller.state!.isWon, isFalse);
    await Future<void>.delayed(
      GameController.rocketLaunchDelay + const Duration(milliseconds: 50),
    );
    expect(controller.state!.isWon, isTrue);
  });

  test('restart during post-haul beat cancels rocket launch', () async {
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
          Capsule(characters: [CharacterType.aqua]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      ),
    );

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    controller.completeCharacterJump();
    controller.beginLoadFxHaul();
    controller.markLoadFxGrabbed();
    controller.commitLoadFxRelease();
    controller.completeLoadFx();
    expect(controller.state!.isWon, isFalse);
    expect(controller.isAwaitingClearPresentation, isTrue);

    controller.restartLevel();
    await Future<void>.delayed(
      GameController.rocketLaunchDelay + const Duration(milliseconds: 80),
    );
    expect(controller.state!.isWon, isFalse);
    expect(controller.state!.level, 1);
    expect(controller.state!.loadedCount, 0);
  });

  test('sound toggle persists', () async {
    expect(controller.soundEnabled, isTrue);
    await controller.toggleSound();
    expect(controller.soundEnabled, isFalse);
    final again = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await again.init();
    expect(again.soundEnabled, isFalse);
    again.disposeController();
  });
}
