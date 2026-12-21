import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _board(GameController controller) => controller.state!.capsules
    .map((c) => c.characters.map((t) => t.name).join(','))
    .join('|');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opening 섞기 keeps tube heights and locks after a pour',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    addTearDown(controller.disposeController);
    await controller.init();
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
        timerSecondsRemaining: 70,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          theme: MagicSortTheme.dark,
          home: const GameScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('섞기'), findsOneWidget);
    expect(find.text('되돌리기'), findsOneWidget);
    expect(find.text('다시하기'), findsOneWidget);

    final before = _board(controller);
    await tester.tap(find.text('섞기'));
    await tester.pump();

    expect(_board(controller), isNot(before));
    expect(
      controller.state!.capsules.map((c) => c.characters.length).toList(),
      [4, 4, 0],
    );
    expect(controller.state!.timerSecondsRemaining, 70);
    expect(controller.canShuffle, isTrue);

    final moves = controller.engine.legalMoves(controller.state!.capsules);
    controller.tapCapsule(moves.first.from);
    controller.tapCapsule(moves.first.to);
    controller.completeCharacterJump();
    await tester.pump();
    expect(controller.canShuffle, isFalse);

    await tester.tap(find.text('다시하기'));
    await tester.pump();
    expect(controller.canShuffle, isTrue);
  });

  testWidgets('action chips stay on screen at a narrow width', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    addTearDown(controller.disposeController);
    await controller.init();
    controller.startLevel(1);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          theme: MagicSortTheme.dark,
          home: const GameScreen(),
        ),
      ),
    );
    await tester.pump();

    final shuffle = tester.getRect(find.text('섞기'));
    expect(shuffle.right, lessThanOrEqualTo(320));
    expect(shuffle.left, greaterThanOrEqualTo(0));
    expect(tester.takeException(), isNull);
  });
}
