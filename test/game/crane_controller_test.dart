import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    controller = GameController(progressStore: ProgressStore());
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

  test('defers applyMove until crane release', () {
    controller.tapCapsule(0); // select
    expect(controller.state!.selectedIndex, 0);

    controller.tapCapsule(2); // move aqua onto empty
    expect(controller.isCraneAnimating, isTrue);
    expect(controller.craneTransfer!.from, 0);
    expect(controller.craneTransfer!.to, 2);
    // Board unchanged until release.
    expect(controller.state!.capsules[0].characters.length, 2);
    expect(controller.state!.capsules[2].isEmpty, isTrue);
    expect(controller.state!.selectedIndex, isNull);

    controller.markCraneGrabbed();
    expect(controller.craneTransfer!.grabbed, isTrue);
    expect(controller.state!.capsules[0].characters.length, 2);

    controller.commitCraneRelease();
    expect(controller.craneTransfer!.released, isTrue);
    expect(controller.state!.capsules[0].characters, [CharacterType.aqua]);
    expect(controller.state!.capsules[2].characters, [CharacterType.coral]);

    controller.completeCraneAnimation();
    expect(controller.isCraneAnimating, isFalse);
  });

  test('locks taps during animation but queues one', () {
    controller.tapCapsule(0);
    controller.tapCapsule(2);
    expect(controller.isCraneAnimating, isTrue);

    controller.tapCapsule(1); // queued, not applied yet
    expect(controller.state!.selectedIndex, isNull);

    controller.commitCraneRelease();
    controller.completeCraneAnimation();
    // Queued tap selects capsule 1 after animation.
    expect(controller.state!.selectedIndex, 1);
  });

  test('illegal target clears selection without starting crane', () {
    controller.tapCapsule(0); // coral on top? wait — top is coral
    // capsules[0] top is coral; capsules[1] top is coral → legal actually.
    // Use aqua under: select empty path with mismatched tops.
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
    expect(controller.isCraneAnimating, isFalse);
    expect(controller.state!.selectedIndex, isNull);
  });
}
