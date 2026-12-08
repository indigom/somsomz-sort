import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/crane_shots',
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

  Future<void> saveFrame(GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await testerRunAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${outDir.path}/$name.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      expect(await file.length(), greaterThan(1000));
      image.dispose();
    });
  }

  testWidgets('crane grab-and-drop frames', (tester) async {
    final controller = GameController(progressStore: ProgressStore());
    await controller.init();
    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(characters: [
            CharacterType.aqua,
            CharacterType.aqua,
            CharacterType.coral,
          ]),
          Capsule(characters: [CharacterType.lime, CharacterType.lime]),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
          Capsule(characters: [CharacterType.lime, CharacterType.aqua]),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );

    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: RepaintBoundary(
            key: key,
            child: const GameScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await saveFrame(key, 'crane-ready');

    // Select source (index 0) then empty target (index 3) → starts claw.
    controller.tapCapsule(0);
    await tester.pump();
    controller.tapCapsule(3);
    await tester.pump();
    expect(controller.isCraneAnimating, isTrue);

    // Mid grab (descend/close).
    await tester.pump(CraneTimeline.total * 0.30);
    await saveFrame(key, 'crane-grab');

    // Travel with cargo.
    await tester.pump(CraneTimeline.total * 0.25);
    await saveFrame(key, 'crane-carry');

    // Release / drop.
    await tester.pump(CraneTimeline.total * 0.25);
    await saveFrame(key, 'crane-drop');

    // Finish retract.
    await tester.pump(CraneTimeline.total);
    await tester.pump(const Duration(milliseconds: 50));
    await saveFrame(key, 'crane-done');
    expect(controller.isCraneAnimating, isFalse);
    expect(controller.state!.capsules[3].top, CharacterType.coral);
  }, timeout: const Timeout(Duration(minutes: 2)));
}

Future<void> testerRunAsync(Future<void> Function() body) async {
  final binding = TestWidgetsFlutterBinding.instance;
  await binding.runAsync(body);
}
