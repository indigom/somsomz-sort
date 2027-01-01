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

Future<void> _pumpOutcome(
  WidgetTester tester,
  GameController controller,
) async {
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
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('level clear plays mission success', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sfx = Sfx.silent();
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: sfx,
    );
    addTearDown(controller.disposeController);
    await controller.init();
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [Capsule(loaded: true, characters: [])],
        timerSecondsRemaining: 40,
        timerSecondsTotal: 90,
        loadedCount: 1,
        targetLoadCount: 1,
        undoAvailable: false,
        outcome: LevelOutcome.won,
      ),
    );

    await _pumpOutcome(tester, controller);
    expect(sfx.played, contains('mission-success'));
    expect(find.text('레벨 클리어! 🚀'), findsOneWidget);
  });

  testWidgets('level fail plays mission failed', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sfx = Sfx.silent();
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: sfx,
    );
    addTearDown(controller.disposeController);
    await controller.init();
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [CharacterType.aqua, CharacterType.coral],
          ),
        ],
        timerSecondsRemaining: 0,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: false,
        outcome: LevelOutcome.failedTimeout,
      ),
    );

    await _pumpOutcome(tester, controller);
    expect(sfx.played, contains('mission-failed'));
    expect(find.text('실패'), findsOneWidget);
  });

  testWidgets('incomplete same-type pour plays attach, not collect success',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sfx = Sfx.silent();
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: sfx,
    );
    addTearDown(controller.disposeController);
    await controller.init();
    await controller.noteUserGesture();
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(characters: [CharacterType.aqua]),
          Capsule(characters: [CharacterType.aqua, CharacterType.aqua]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      ),
    );

    await _pumpOutcome(tester, controller);
    expect(find.textContaining('/'), findsNothing);

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    await tester.pump();
    expect(sfx.played, contains('collect-attach'));
    expect(sfx.played, isNot(contains('collect-success')));

    await tester.tap(find.byTooltip('소리 끄기'));
    await tester.pump();
    expect(controller.soundEnabled, isFalse);

    controller.completeCharacterJump();
    sfx.played.clear();
    controller.tapCapsule(0);
    controller.tapCapsule(1);
    expect(sfx.played, isEmpty);
  });
}
