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

  test('complete capsule: celebrate then crane haul then load', () {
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

    // Load FX starts after jump finishes.
    expect(controller.loadFx, isNull);
    controller.completeCharacterJump();
    expect(controller.isLoadFxAnimating, isTrue);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);
    expect(controller.isBoardLocked, isTrue);

    controller.beginLoadFxHaul();
    expect(controller.loadFx!.phase, CapsuleLoadPhase.hauling);
    expect(controller.isCraneHauling, isTrue);

    controller.markLoadFxGrabbed();
    expect(controller.loadFx!.grabbed, isTrue);

    controller.commitLoadFxRelease();
    expect(controller.state!.capsules[0].loaded, isTrue);
    expect(controller.state!.loadedCount, 1);
    expect(controller.state!.isWon, isTrue);

    controller.completeLoadFx();
    expect(controller.isLoadFxAnimating, isFalse);
  });

  test('queues multiple completes and hauls in order', () {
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

    // Finish coral → jump completes both aqua (already) and coral.
    controller.tapCapsule(2);
    controller.tapCapsule(1);
    controller.completeCharacterJump();

    expect(controller.loadFx!.index, 0); // aqua first in pending order
    controller.beginLoadFxHaul();
    controller.markLoadFxGrabbed();
    controller.commitLoadFxRelease();
    controller.completeLoadFx();

    expect(controller.loadFx!.index, 1); // coral next
    controller.beginLoadFxHaul();
    controller.markLoadFxGrabbed();
    controller.commitLoadFxRelease();
    expect(controller.state!.loadedCount, 2);
    expect(controller.state!.isWon, isTrue);
    controller.completeLoadFx();
    expect(controller.loadFx, isNull);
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
