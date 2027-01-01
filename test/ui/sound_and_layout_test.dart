import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/main.dart';
import 'package:magic_sort/ranking/ranking_controller.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/screens/level_select_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/portrait_app_frame.dart';
import 'package:magic_sort/ui/widgets/sound_toggle_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpApp(WidgetTester tester, GameController controller) async {
  SharedPreferences.setMockInitialValues({});
  final ranking = RankingController(progress: ProgressStore());
  await ranking.init();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: controller),
        ChangeNotifierProvider.value(value: ranking),
      ],
      child: const MagicSortApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('portrait frame height-fits a wide window and fills a phone', () {
    expect(
      PortraitAppFrame.frameSizeFor(const Size(1280, 800)),
      const Size(450, 800),
    );
    expect(
      PortraitAppFrame.frameSizeFor(const Size(390, 844)),
      const Size(390, 844),
    );
  });

  testWidgets('wide app window letterboxes the title screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    addTearDown(controller.disposeController);
    await controller.init();
    await _pumpApp(tester, controller);

    final frame = tester.getSize(find.byKey(PortraitAppFrame.frameKey));
    expect(frame.height, 800);
    expect(frame.width, closeTo(450, 0.5));
    expect(find.byKey(SoundToggleButton.buttonKey), findsOneWidget);
  });

  testWidgets('sound toggle is on level select and stays usable in play',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    final sfx = Sfx.silent();
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: sfx,
    );
    addTearDown(controller.disposeController);
    await controller.init();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          theme: MagicSortTheme.dark,
          home: const LevelSelectScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(SoundToggleButton.buttonKey), findsOneWidget);
    await tester.tap(find.byKey(SoundToggleButton.buttonKey));
    await tester.pump();
    expect(controller.soundEnabled, isFalse);

    await controller.setSoundEnabled(true);
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(characters: [CharacterType.aqua, CharacterType.aqua]),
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

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    expect(controller.isJumpAnimating, isTrue);
    expect(sfx.played, contains('collect-attach'));
    expect(find.text('0 / 1'), findsNothing);
    expect(find.textContaining('/'), findsNothing);

    await tester.tap(find.byKey(SoundToggleButton.buttonKey));
    await tester.pump();
    expect(controller.soundEnabled, isFalse);
    expect(find.byTooltip('소리 켜기'), findsOneWidget);

    controller.completeCharacterJump();
    await tester.pump();
  });

  test('same-type attach cue is skipped when muted or when the tube seals',
      () async {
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
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.coral,
            ],
          ),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: true,
      ),
    );

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    expect(sfx.played, contains('collect-attach'));
    expect(controller.state!.capsules[0].characters, hasLength(3));
    controller.completeCharacterJump();

    await controller.setSoundEnabled(false);
    sfx.played.clear();
    controller.tapCapsule(0);
    controller.tapCapsule(1);
    expect(sfx.played, isEmpty);

    await controller.setSoundEnabled(true);
    await controller.noteUserGesture();
    sfx.played.clear();
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.lime,
              CharacterType.lime,
              CharacterType.lime,
            ],
          ),
          Capsule(characters: [CharacterType.lime]),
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
    expect(sfx.played, contains('collect-success'));
    expect(sfx.played, isNot(contains('collect-attach')));
  });
}
