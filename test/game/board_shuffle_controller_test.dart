import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _board(GameController controller) => controller.state!.capsules
    .map((c) => c.characters.map((t) => t.name).join(','))
    .join('|');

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

  test('opening shuffle keeps the timer and does not spend undo', () {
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
        undoAvailable: true,
      ),
    );

    final before = _board(controller);
    expect(controller.canShuffle, isTrue);
    expect(controller.shuffleBoard(), isTrue);

    final after = controller.state!;
    expect(after.timerSecondsRemaining, 55);
    expect(after.undoAvailable, isTrue);
    expect(controller.debugHasUndoSnapshot, isFalse);
    expect(
      after.capsules.map((c) => c.characters.length).toList(),
      [4, 4, 0],
    );
    expect(_board(controller), isNot(before));
    expect(controller.canShuffle, isTrue);
  });

  test('shuffle locks after the first pour and returns after restart', () {
    controller.startLevel(1);
    expect(controller.canShuffle, isTrue);

    final moves = controller.engine.legalMoves(controller.state!.capsules);
    expect(moves, isNotEmpty);
    controller.tapCapsule(moves.first.from);
    controller.tapCapsule(moves.first.to);
    controller.completeCharacterJump();

    expect(controller.state!.lastMove, isNotNull);
    expect(controller.canShuffle, isFalse);
    expect(controller.shuffleBoard(), isFalse);

    controller.restartLevel();
    expect(controller.state!.lastMove, isNull);
    expect(controller.canShuffle, isTrue);
  });
}
