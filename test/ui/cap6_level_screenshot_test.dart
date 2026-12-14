import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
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
      for (final L in [25, 55, 56, 60, 74, 75, 100]) L: g.generate(L),
    };
  });

  Future<void> shoot(WidgetTester tester, int level, String tag) async {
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
    // Allow moon / rocket / fonts to settle.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 800));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/cap6-$tag-L$level.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    controller.disposeController();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('before L55/56/60/74', (tester) async {
    // Warm assets once.
    await shoot(tester, 56, 'warm');
    for (final L in [55, 56, 60, 74]) {
      await shoot(tester, L, 'before');
    }
  }, timeout: const Timeout(Duration(minutes: 4)));

  testWidgets('after L55/56/60/74 and reps', (tester) async {
    await shoot(tester, 56, 'warm');
    for (final L in [25, 55, 56, 60, 74, 75, 100]) {
      await shoot(tester, L, 'after');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
