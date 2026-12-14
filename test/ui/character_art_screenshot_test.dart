import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  late Map<int, GameState> states;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    final g = LevelGenerator(seed: 42);
    states = {
      for (final L in [1, 25, 50, 75, 100]) L: g.generate(L),
    };
  });

  Future<void> shootGame(WidgetTester tester, int level, String name) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    controller.debugLoadState(states[level]!);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: const GameScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    controller.disposeController();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('level boards with character art', (tester) async {
    await shootGame(tester, 1, 'char-art-warm');
    for (final L in [1, 25, 50, 75, 100]) {
      await shootGame(tester, L, 'char-art-L$L');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('idle vs smile strip for all types', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(720, 220));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1A33),
          body: RepaintBoundary(
            key: key,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final type in CharacterType.values)
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CharacterWidget(type: type, size: 56),
                        const SizedBox(height: 8),
                        CharacterWidget(type: type, size: 56, smiling: true),
                        const SizedBox(height: 4),
                        Text(
                          type.name,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$out/char-art-idle-smile-strip.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  });

  testWidgets('complete capsule celebrate uses smile art', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    // Almost-complete aqua + one aqua on top of second capsule → pour to complete.
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.rose,
              CharacterType.rose,
              CharacterType.rose,
            ],
          ),
          Capsule(characters: [CharacterType.rose]),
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
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: const GameScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    await tester.pump();
    controller.completeCharacterJump();
    await tester.pump();
    expect(controller.loadFx, isNotNull);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);
    await tester.pump(const Duration(milliseconds: 120));

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$out/char-art-celebrate-smile.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // Clear GameScreen celebrate timer + smile bounce before teardown.
    await tester.pump(CapsuleLoadFxTiming.celebrate);
    await tester.pump(const Duration(milliseconds: 500));
    controller.disposeController();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
