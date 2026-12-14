import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/capacity_shots',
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

  Future<void> shootLevel(
    WidgetTester tester,
    int level, {
    String? alias,
  }) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    // Pre-generate outside the widget tree so screenshot tests don't pay
    // constructive BFS cost during pump.
    final state = LevelGenerator(seed: 42).generate(level);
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
    await tester.pump(const Duration(milliseconds: 80));

    final cap = capsuleCapacityForLevel(level);
    expect(controller.state!.capsules.first.capacity, cap);

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final png = bytes!.buffer.asUint8List();
      await File('${outDir.path}/capacity-level-$level.png').writeAsBytes(png);
      if (alias != null) {
        await File('${outDir.path}/$alias.png').writeAsBytes(png);
      }
      image.dispose();
    });

    // Cancel timers before the next level; avoid double-dispose via tearDown.
    controller.disposeController();
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('capacity level frames L1 L25 L50 L75', (tester) async {
    for (final level in [1, 25, 50, 75]) {
      await shootLevel(tester, level);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('mix start frames L1 L10 L25 L50 L75 L100', (tester) async {
    for (final level in [1, 10, 25, 50, 75, 100]) {
      await shootLevel(tester, level, alias: 'mix-start-L$level');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
