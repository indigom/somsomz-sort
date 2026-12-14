import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/crane/crane_motion.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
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

  Future<void> saveFrame(
    WidgetTester tester,
    GlobalKey key,
    String name,
  ) async {
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${outDir.path}/$name.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      expect(await file.length(), greaterThan(800));
      image.dispose();
    });
  }

  testWidgets('crane hauls completed capsule to rocket', (tester) async {
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(characters: [CharacterType.coral, CharacterType.coral]),
          Capsule(),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      ),
    );

    final key = GlobalKey();
    await tester.binding.setSurfaceSize(const Size(360, 640));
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
    await tester.pump(const Duration(milliseconds: 40));
    await saveFrame(tester, key, 'capsule-fx-00-ready');

    // Kick celebrate manually (aqua already complete).
    controller.tapCapsule(1); // select coral — just to unlock gesture path
    // Force enqueue by completing a no-op jump path: call enqueue via jump on empty move.
    // Directly start load FX through a tiny jump that doesn't complete anything new:
    // Use debug: completeCharacterJump won't enqueue aqua unless we trigger enqueue.
    // Trigger by applying a legal jump that doesn't complete, then manually… 
    // Simpler: pour nothing — start FX by completing a dummy jump after forcing queue.
    // Easiest path: move coral onto empty, jump ends, aqua (pending) gets queued.
    controller.tapCapsule(2);
    await tester.pump();
    expect(controller.isJumpAnimating, isTrue);
    controller.completeCharacterJump();
    await tester.pump();
    expect(controller.loadFx, isNotNull);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);
    await tester.pump(const Duration(milliseconds: 80));
    await saveFrame(tester, key, 'capsule-fx-01-celebrate');

    controller.beginLoadFxHaul();
    await tester.pump();
    expect(controller.isCraneHauling, isTrue);
    // Board copy must remain until the claw grab callback — no empty gap.
    expect(controller.state!.capsules[0].loaded, isFalse);
    expect(controller.loadFx!.grabbed, isFalse);

    // ~0.1s frame strip through pre-grab haul (grab ≈ 20% of 2400ms ≈ 480ms).
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        controller.state!.capsules[0].loaded,
        isFalse,
        reason: 'board capsule vanished at ${(i + 1) * 100}ms before grab',
      );
      expect(controller.loadFx!.grabbed, isFalse);
      await saveFrame(tester, key, 'flicker-proof-${i.toString().padLeft(2, '0')}');
    }

    // Advance into closeClaw so onGrabbed fires.
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.loadFx!.grabbed, isTrue);
    expect(controller.state!.capsules[0].loaded, isTrue);
    await saveFrame(tester, key, 'capsule-fx-02-grab');
    await saveFrame(tester, key, 'flicker-proof-grab');

    await tester.pump(CraneTimeline.total * 0.30);
    await saveFrame(tester, key, 'capsule-fx-03-carry');

    await tester.pump(CraneTimeline.total * 0.30);
    await saveFrame(tester, key, 'capsule-fx-04-drop');

    await tester.pump(CraneTimeline.total);
    await tester.pump(const Duration(milliseconds: 40));
    await saveFrame(tester, key, 'capsule-fx-05-loaded');
    expect(controller.isLoadFxAnimating, isFalse);
    expect(controller.state!.loadedCount, 1);
  }, timeout: const Timeout(Duration(minutes: 1)));
}
