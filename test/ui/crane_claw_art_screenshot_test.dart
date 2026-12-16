import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/crane_art.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/crane_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Open vs closed claw rasters on the haul timeline.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/crane_claw_shots',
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

  testWidgets('bundled claw open then hold frames', (tester) async {
    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    const capsule = Capsule(
      characters: [
        CharacterType.lime,
        CharacterType.lime,
        CharacterType.lime,
        CharacterType.lime,
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: MagicSortTheme.dark,
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: const Color(0xFF0B132B),
              child: CraneOverlay(
                fieldSize: const Size(360, 640),
                capsuleWidth: 72,
                art: CraneArt.bundled,
                haulKey: 'claw-art',
                haul: CraneHaulJob(
                  sourceGrab: const Offset(120, 240),
                  targetGrab: const Offset(280, 260),
                  capsule: capsule,
                  capsuleWidth: 72,
                  capsuleHeight: 220,
                  characterSize: 36,
                  onGrabbed: () {},
                  onRelease: () {},
                  onCompleted: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Image.asset decodes asynchronously — wait before capturing.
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
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('${outDir.path}/$name.png');
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        expect(await file.length(), greaterThan(2000));
        image.dispose();
      });
    }

    // Early approach — claw still open.
    await tester.pump(CraneTimeline.total * 0.12);
    await shot('crane-claw-art-open');

    // After closeClaw — hold/closed raster.
    await tester.pump(CraneTimeline.total * 0.16);
    await shot('crane-claw-art-hold');
  });
}
