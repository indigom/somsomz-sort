import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/capsule_art.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDirPath =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  Future<void> shoot(WidgetTester tester, int capacity, String tag) async {
    final key = GlobalKey();
    final types = CharacterType.values;
    final chars = [
      for (var i = 0; i < capacity; i++) types[i % types.length],
    ];
    // Prefer aspect from board layout formula.
    final aspect = 0.58 + capacity * 0.62;
    const width = 64.0;
    final height = width * aspect;

    await tester.binding.setSurfaceSize(Size(width + 40, height + 40));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: CapsuleWidget(
                capsule: Capsule(characters: chars, capacity: capacity),
                selected: false,
                width: width,
                height: height,
                characterSize: (width * 0.62).clamp(18.0, 48.0),
                art: CapsuleArt.placeholder,
                onTap: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(outDirPath).create(recursive: true);
      await File('$outDirPath/capsule-slot-$tag-cap$capacity.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('before slot-fit frames', (tester) async {
    for (final cap in [4, 5, 6, 7]) {
      await shoot(tester, cap, 'before');
    }
  });

  testWidgets('after slot-fit frames', (tester) async {
    for (final cap in [4, 5, 6, 7]) {
      await shoot(tester, cap, 'after');
    }
  });
}
