import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/capsule_art.dart';
import 'package:magic_sort/ui/assets/crane_art.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';
import 'package:magic_sort/ui/widgets/crane_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Isolated crane-haul frames (no GameScreen settle / smile loops).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/capsule_fx_shots',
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

  testWidgets('capsule haul overlay frames', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    const capsule = Capsule(
      characters: [
        CharacterType.aqua,
        CharacterType.aqua,
        CharacterType.aqua,
        CharacterType.aqua,
      ],
    );

    var grabbed = false;
    var released = false;
    var completed = false;

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFF0B132B),
              child: Stack(
                children: [
                  const Positioned(
                    left: 48,
                    top: 200,
                    child: CapsuleWidget(
                      capsule: capsule,
                      selected: false,
                      activated: true,
                      width: 56,
                      height: 170,
                      art: CapsuleArt.placeholder,
                      onTap: _noop,
                    ),
                  ),
                  const Positioned(
                    right: 28,
                    top: 210,
                    child: Text('🚀', style: TextStyle(fontSize: 72)),
                  ),
                  CraneOverlay(
                    fieldSize: const Size(360, 640),
                    capsuleWidth: 56,
                    art: CraneArt.bundled,
                    haulKey: 'shot-haul',
                    haul: CraneHaulJob(
                      sourceGrab: const Offset(76, 230),
                      targetGrab: const Offset(300, 250),
                      capsule: capsule,
                      capsuleWidth: 56,
                      capsuleHeight: 170,
                      characterSize: 28,
                      onGrabbed: () => grabbed = true,
                      onRelease: () => released = true,
                      onCompleted: () => completed = true,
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
    final ctx = tester.element(find.byType(CraneOverlay));
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/crane/claw_open.png'),
        ctx,
      );
      await precacheImage(
        const AssetImage('assets/crane/claw_closed.png'),
        ctx,
      );
    });
    await tester.pump();

    Future<void> shot(String name) async {
      await tester.pump();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1.5);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('${outDir.path}/$name.png')
            .writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shot('capsule-fx-haul-00-start');
    await shot('crane-higher-slow-00-start');

    // Past closeClaw.
    await tester.pump(CraneTimeline.total * 0.28);
    expect(grabbed, isTrue);
    await shot('capsule-fx-haul-01-grab');
    await shot('crane-higher-slow-01-grab');

    // Mid travel toward high hover above rocket.
    await tester.pump(CraneTimeline.total * 0.30);
    await shot('capsule-fx-haul-02-carry');
    await shot('crane-higher-slow-02-hover');

    // Into dropCargo.
    await tester.pump(CraneTimeline.total * 0.28);
    expect(released, isTrue);
    await shot('capsule-fx-haul-03-drop');
    await shot('crane-higher-slow-03-fall');

    await tester.pump(CraneTimeline.total);
    expect(completed, isTrue);
    await shot('capsule-fx-haul-04-done');
    await shot('crane-higher-slow-04-done');
  });
}

void _noop() {}
