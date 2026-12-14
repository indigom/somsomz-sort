import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';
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
      for (final L in [1, 25, 50, 56, 75, 100]) L: g.generate(L),
    };
  });

  Future<void> shoot(WidgetTester tester, int level, String name) async {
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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 800));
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

  testWidgets('char 125 boards', (tester) async {
    // Warm decode so the first real board is not an empty tube flash.
    await shoot(tester, 1, 'char-125-warm');
    // Capacities 4→7 + dense L56 (9 tubes, 5+4).
    for (final L in [1, 25, 50, 56, 75, 100]) {
      await shoot(tester, L, 'char-125-L$L');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('char 125 celebrate smile', (tester) async {
    // Direct CapsuleWidget shoot — full GameScreen celebrate is timer-coupled
    // and can race asset decode in golden captures.
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final complete = Capsule.filledForLevel(1, CharacterType.aqua);
    expect(complete.isComplete, isTrue);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1426),
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: CapsuleWidget(
                capsule: complete,
                selected: false,
                onTap: () {},
                width: 72,
                height: 220,
                characterSize: 72 * 0.925,
                activated: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final ctx = tester.element(find.byType(CapsuleWidget));
    await tester.runAsync(() async {
      for (final p in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(p), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/char-125-celebrate.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
