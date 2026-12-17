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
import 'package:magic_sort/ui/assets/rocket_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/rocket_panel.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/rocket_shots',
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

  testWidgets('rocket idle and launching flame frames', (tester) async {
    await tester.binding.setSurfaceSize(const Size(200, 420));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    final idleKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: Center(
            child: RepaintBoundary(
              key: idleKey,
              child: const RocketPanel(
                level: 1,
                width: 130,
                loadedCount: 1,
                targetCount: 3,
                villainProgress: 0.2,
                launching: false,
                art: RocketArt.bundled,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    });
    await tester.pump();
    await saveFrame(tester, idleKey, 'rocket-front-idle');

    final launchKey = GlobalKey();
    // Start grounded, then flip launching so the exit flight eases upward
    // (first-frame launching:true would already be mid-flight).
    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: Center(
            child: RepaintBoundary(
              key: launchKey,
              child: const RocketPanel(
                level: 50,
                width: 130,
                loadedCount: 3,
                targetCount: 3,
                villainProgress: 0.1,
                launching: false,
                art: RocketArt.bundled,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: Center(
            child: RepaintBoundary(
              key: launchKey,
              child: const RocketPanel(
                level: 100,
                width: 130,
                loadedCount: 3,
                targetCount: 3,
                villainProgress: 0.1,
                launching: true,
                art: RocketArt.bundled,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await saveFrame(tester, launchKey, 'rocket-front-launch-flame');
  });

  testWidgets('game screen uses bundled rocket art', (tester) async {
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(characters: [CharacterType.aqua, CharacterType.coral]),
          Capsule(characters: [CharacterType.lime]),
          Capsule(),
        ],
        timerSecondsRemaining: 50,
        timerSecondsTotal: 50,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );

    final key = GlobalKey();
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
            key: key,
            child: const GameScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 180));
    });
    await tester.pump();
    await saveFrame(tester, key, 'rocket-front-in-game');
  });
}
