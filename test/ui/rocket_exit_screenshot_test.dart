import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/ui/assets/rocket_art.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/rocket_panel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  Future<void> save(WidgetTester tester, GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('rocket-exit frame sequence leaves the panel', (tester) async {
    await tester.binding.setSurfaceSize(const Size(220, 480));
    final key = GlobalKey();

    Widget panel({required bool launching}) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: Center(
            child: SizedBox(
              width: 140,
              height: 420,
              child: RepaintBoundary(
                key: key,
                child: RocketPanel(
                  level: 100,
                  width: 130,
                  loadedCount: 3,
                  targetCount: 3,
                  villainProgress: 0.15,
                  launching: launching,
                  art: RocketArt.bundled,
                ),
              ),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(panel(launching: false));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();
    await save(tester, key, 'rocket-exit-00-pad');

    await tester.pumpWidget(panel(launching: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await save(tester, key, 'rocket-exit-01-rise');

    await tester.pump(const Duration(milliseconds: 520));
    await save(tester, key, 'rocket-exit-02-high');

    await tester.pump(const Duration(milliseconds: 900));
    await save(tester, key, 'rocket-exit-03-gone');

    // Still launching: must stay off (no bounce-back).
    await tester.pump(const Duration(milliseconds: 400));
    await save(tester, key, 'rocket-exit-04-held');

    // Next level: snap to pad (no reverse flight).
    await tester.pumpWidget(panel(launching: false));
    await tester.pump();
    await save(tester, key, 'rocket-exit-05-reset');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
