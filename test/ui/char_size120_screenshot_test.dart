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

  Future<void> shootCapsules({
    required WidgetTester tester,
    required String name,
    required List<Capsule> tubes,
    required double width,
    required double height,
  }) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(420, 720));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1426),
          body: RepaintBoundary(
            key: key,
            child: Center(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  for (final c in tubes)
                    CapsuleWidget(
                      capsule: c,
                      selected: false,
                      onTap: () {},
                      width: width,
                      height: height,
                      characterSize: width * 0.925,
                      activated: c.isComplete,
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
    print('$name sizes=$sizes');

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.6);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('char size120 boards', (tester) async {
    // Capacity 4 (L1-like).
    await shootCapsules(
      tester: tester,
      name: 'char-size120-L1',
      width: 72,
      height: 220,
      tubes: [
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
      ],
    );

    // Capacities 5 / 6 / 7 samples.
    await shootCapsules(
      tester: tester,
      name: 'char-size120-cap567',
      width: 64,
      height: 230,
      tubes: [
        for (final cap in [5, 6, 7])
          Capsule(
            capacity: cap,
            characters: List.generate(
              cap,
              (i) => i.isEven ? CharacterType.aqua : CharacterType.coral,
            ),
          ),
      ],
    );

    // Dense L56-style capacity 6.
    await shootCapsules(
      tester: tester,
      name: 'char-size120-L56',
      width: 52,
      height: 240,
      tubes: [
        Capsule(
          capacity: 6,
          characters: List.generate(
            6,
            (i) => i.isEven ? CharacterType.mint : CharacterType.coral,
          ),
        ),
        Capsule(
          capacity: 6,
          characters: List.generate(
            6,
            (i) => i.isEven ? CharacterType.coral : CharacterType.aqua,
          ),
        ),
      ],
    );

    // Celebrate / smile (complete tube).
    await shootCapsules(
      tester: tester,
      name: 'char-size120-celebrate',
      width: 72,
      height: 220,
      tubes: [Capsule.filledForLevel(1, CharacterType.aqua)],
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
