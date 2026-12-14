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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  Future<void> precache(WidgetTester tester) async {
    final ctx = tester.element(find.byType(CapsuleWidget).first);
    await tester.runAsync(() async {
      for (final p in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(p), ctx);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> shoot(
    WidgetTester tester,
    GlobalKey key,
    String name,
  ) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.6);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Capsule tube(int capacity, int fill, CharacterType type) {
    return Capsule(
      characters: List.filled(fill, type),
      capacity: capacity,
    );
  }

  testWidgets('char-bottom caps 4–7 partial and full', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(1100, 720));
    final rows = <Widget>[];
    for (final cap in [4, 5, 6, 7]) {
      final cells = <Widget>[];
      for (final fill in [1, 2, cap ~/ 2, cap]) {
        cells.add(
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Text('c$cap f$fill',
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
                const SizedBox(height: 4),
                SizedBox(
                  width: 72,
                  height: 72 * (0.58 + cap * 0.62),
                  child: CapsuleWidget(
                    capsule: tube(cap, fill.clamp(1, cap), CharacterType.mint),
                    selected: false,
                    onTap: () {},
                    width: 72,
                    height: 72 * (0.58 + cap * 0.62),
                    characterSize: 72 * 0.925,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      rows.add(Row(mainAxisSize: MainAxisSize.min, children: cells));
    }

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1426),
          body: RepaintBoundary(
            key: key,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: rows,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await precache(tester);
    await shoot(tester, key, 'char-bottom-caps');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('char-bottom dense L56-style one left', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(520, 520));
    // Dense tall tube similar to L56 capacity-6 layout.
    const w = 56.0;
    const h = 260.0;
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1426),
          body: RepaintBoundary(
            key: key,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final fill in [1, 3, 6])
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: SizedBox(
                        width: w,
                        height: h,
                        child: CapsuleWidget(
                          capsule: tube(6, fill, CharacterType.coral),
                          selected: false,
                          onTap: () {},
                          width: w,
                          height: h,
                          characterSize: w * 0.925,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await precache(tester);
    await shoot(tester, key, 'char-bottom-dense');
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('char-bottom mid-remove hideTop', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(480, 480));
    const w = 72.0;
    final h = w * (0.58 + 4 * 0.62);
    final full = Capsule(
      characters: const [
        CharacterType.aqua,
        CharacterType.rose,
        CharacterType.amber,
        CharacterType.mint,
      ],
      capacity: 4,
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
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: CapsuleWidget(
                        capsule: full,
                        selected: true,
                        onTap: () {},
                        width: w,
                        height: h,
                        characterSize: w * 0.925,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: CapsuleWidget(
                        capsule: full,
                        selected: false,
                        onTap: () {},
                        width: w,
                        height: h,
                        characterSize: w * 0.925,
                        hideTopCount: 2,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: w,
                      height: h,
                      child: CapsuleWidget(
                        capsule: Capsule(
                          characters: const [
                            CharacterType.aqua,
                            CharacterType.rose,
                          ],
                          capacity: 4,
                        ),
                        selected: false,
                        onTap: () {},
                        width: w,
                        height: h,
                        characterSize: w * 0.925,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await precache(tester);
    await shoot(tester, key, 'char-bottom-remove');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
