import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/home_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home shows character art row', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final c = GameController(progressStore: ProgressStore(), sfx: Sfx.silent());
    await c.init();
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: c,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(body: RepaintBoundary(key: key, child: const HomeScreen())),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 1.4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort/char-scale-after-home.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    c.disposeController();
  });
}
