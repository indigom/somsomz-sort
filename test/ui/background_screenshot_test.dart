import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/screens/home_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/space_background.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/background_shots',
  ];

  late Directory outDir;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    for (final path in outCandidates) {
      final dir = Directory(path);
      try {
        await dir.create(recursive: true);
        final probe = File('${dir.path}/.write_probe');
        await probe.writeAsString('ok');
        await probe.delete();
        outDir = dir;
        return;
      } catch (_) {}
    }
    fail('No writable screenshot output directory');
  });

  Future<void> saveFrame(
    WidgetTester tester,
    GlobalKey key,
    String name,
  ) async {
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${outDir.path}/$name.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      expect(await file.length(), greaterThan(800));
      image.dispose();
    });
  }

  testWidgets('home shows title art and game uses SpaceBackground', (tester) async {
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();

    final homeKey = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: RepaintBoundary(
            key: homeKey,
            child: const HomeScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    // Allow the JPEG decode to finish before capturing.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(HomeScreen.startButtonKey), findsOneWidget);
    await saveFrame(tester, homeKey, 'background-home');

    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.coral,
              CharacterType.lime,
            ],
          ),
          Capsule(characters: [CharacterType.aqua, CharacterType.aqua]),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
          Capsule(),
        ],
        timerSecondsRemaining: 56,
        timerSecondsTotal: 56,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );

    final gameKey = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: RepaintBoundary(
            key: gameKey,
            child: const GameScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(SpaceBackground), findsOneWidget);
    await saveFrame(tester, gameKey, 'background-game-hud');
  }, timeout: const Timeout(Duration(minutes: 1)));
}
