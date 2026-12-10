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
import 'package:magic_sort/ui/widgets/character_jump_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/group_move_shots',
  ];

  late Directory outDir;

  setUpAll(() async {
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

  Future<void> shot(GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await TestWidgetsFlutterBinding.instance.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('${outDir.path}/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('group-move-2 sticky selected run', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(220, 360));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: const CapsuleWidget(
                capsule: Capsule(
                  characters: [
                    CharacterType.coral,
                    CharacterType.aqua,
                    CharacterType.aqua,
                  ],
                ),
                selected: true,
                width: 72,
                height: 220,
                art: CapsuleArt.placeholder,
                onTap: _noop,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await shot(key, 'group-move-2-selected');
  });

  testWidgets('group-move-3 jump overlay mid-flight', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(360, 420));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B132B),
          body: RepaintBoundary(
            key: key,
            child: Stack(
              children: [
                const Positioned(
                  left: 40,
                  top: 80,
                  child: CapsuleWidget(
                    capsule: Capsule(characters: [CharacterType.coral]),
                    selected: false,
                    width: 64,
                    height: 200,
                    onTap: _noop,
                  ),
                ),
                const Positioned(
                  left: 200,
                  top: 80,
                  child: CapsuleWidget(
                    capsule: Capsule(
                      characters: [
                        CharacterType.aqua,
                        CharacterType.aqua,
                        CharacterType.aqua,
                      ],
                    ),
                    selected: false,
                    width: 64,
                    height: 200,
                    hideTopCount: 3,
                    onTap: _noop,
                  ),
                ),
                CharacterJumpOverlay(
                  type: CharacterType.aqua,
                  count: 3,
                  from: const Offset(72, 160),
                  to: const Offset(232, 140),
                  size: 36,
                  slotSpacing: 44,
                  onCompleted: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    await shot(key, 'group-move-3-jump');
  });
}

void _noop() {}
