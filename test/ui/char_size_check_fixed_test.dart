import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  testWidgets('fixed visible size capsules', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));

    // L1-like: capacity 4, three filled + empty.
    final tubes = [
      Capsule(
        capacity: 4,
        characters: const [
          CharacterType.aqua,
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.aqua,
        ],
      ),
      Capsule(
        capacity: 4,
        characters: const [
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.coral,
          CharacterType.coral,
        ],
      ),
      Capsule(
        capacity: 4,
        characters: const [
          CharacterType.coral,
          CharacterType.coral,
          CharacterType.aqua,
          CharacterType.coral,
        ],
      ),
      const Capsule(capacity: 4),
    ];

    // Dense capacity-6 sample (L56-style fill).
    final dense = Capsule(
      capacity: 6,
      characters: List.generate(
        6,
        (i) => i.isEven ? CharacterType.aqua : CharacterType.coral,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1426),
          body: RepaintBoundary(
            key: key,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in tubes.take(2))
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: CapsuleWidget(
                            capsule: c,
                            selected: false,
                            onTap: () {},
                            width: 72,
                            height: 220,
                            characterSize: 72 * 0.925,
                          ),
                        ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final c in tubes.skip(2))
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: CapsuleWidget(
                            capsule: c,
                            selected: false,
                            onTap: () {},
                            width: 72,
                            height: 220,
                            characterSize: 72 * 0.925,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  CapsuleWidget(
                    capsule: dense,
                    selected: false,
                    onTap: () {},
                    width: 56,
                    height: 240,
                    characterSize: 56 * 0.925,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final ctx = tester.element(find.byType(CapsuleWidget).first);
    await tester.runAsync(() async {
      for (final p in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(p), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    final sizes = tester
        .widgetList<CharacterWidget>(find.byType(CharacterWidget))
        .map((w) => w.size)
        .toSet()
        .toList()
      ..sort();
    // ignore: avoid_print
    print('FIXED char sizes=$sizes');

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.6);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/char-size-check-fixed-L1.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      // Also save dense crop alias for reporting.
      await File('$out/char-size-check-fixed-L56.png')
          .writeAsBytes(bytes.buffer.asUint8List());
      image.dispose();
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, timeout: const Timeout(Duration(minutes: 2)));
}
