import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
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

    controller.tapCapsule(1); // queued
    expect(controller.state!.selectedIndex, isNull);

    controller.completeCharacterJump();
    expect(controller.state!.selectedIndex, 1);
  });

  test('illegal target clears selection without jump', () {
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
    expect(controller.state!.selectedIndex, isNull);
  });
}
