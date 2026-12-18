import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  test('L1 timer is 90 seconds', () {
    expect(LevelGenerator(seed: 1).timerSecondsForLevel(1), 90);
    expect(CharacterArt.rasterArtRevision, 7);
  });

  testWidgets('char v2 L1 board shows 90s and new art', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    final state = LevelGenerator(seed: 42).generate(1);
    expect(state.timerSecondsTotal, 90);
    expect(state.timerSecondsRemaining, 90);
    controller.debugLoadState(state);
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
    final ctx = tester.element(find.byType(GameScreen));
    await tester.runAsync(() async {
      for (final p in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(p), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.textContaining('01:30'), findsWidgets);
    expect(tester.widgetList(find.byType(CharacterWidget)), isNotEmpty);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/char-v2-L1.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    controller.disposeController();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('char v2 celebrate smile', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final complete = Capsule.filledForLevel(1, CharacterType.aqua);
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
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$out/char-v2-celebrate.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('char v2 idle/smile strip', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(720, 160));
    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1426),
          body: RepaintBoundary(
            key: key,
            child: Center(
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: [
                  for (final type in CharacterType.values) ...[
                    CharacterWidget(type: type, size: 40),
                    CharacterWidget(type: type, size: 40, smiling: true),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final ctx = tester.element(find.byType(CharacterWidget).first);
    await tester.runAsync(() async {
      for (final p in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(p), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$out/char-v2-idle-smile-strip.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }, timeout: const Timeout(Duration(minutes: 2)));
}
