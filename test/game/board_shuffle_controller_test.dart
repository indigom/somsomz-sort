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
  });

  tearDown(() {
    controller.disposeController();
  });

  test('shuffle keeps the timer and can be undone once', () {
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.coral,
              CharacterType.aqua,
              CharacterType.coral,
            ],
          ),
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.aqua,
              CharacterType.coral,
              CharacterType.aqua,
            ],
          ),
          Capsule(),
        ],
        timerSecondsRemaining: 55,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: false,
      ),
    );

    final before = controller.state!.capsules
        .map((c) => c.characters.map((t) => t.name).join(','))
        .join('|');
    expect(controller.canShuffle, isTrue);
    expect(controller.shuffleBoard(), isTrue);

    final after = controller.state!;
    expect(after.timerSecondsRemaining, 55);
    expect(after.undoAvailable, isTrue);
    expect(
      after.capsules.map((c) => c.characters.length).toList(),
      [4, 4, 0],
    );
    final shuffled = after.capsules
        .map((c) => c.characters.map((t) => t.name).join(','))
        .join('|');
    expect(shuffled, isNot(before));

    controller.undo();
    final restored = controller.state!.capsules
        .map((c) => c.characters.map((t) => t.name).join(','))
        .join('|');
    expect(restored, before);
    expect(controller.state!.undoAvailable, isFalse);
  });
}
