import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/fx/character_jump.dart';
import 'package:magic_sort/game/fx/character_land.dart';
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
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  Future<void> save(WidgetTester tester, GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('land jiggle frames after pour settle', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    addTearDown(controller.disposeController);

    controller.debugLoadState(
      GameState(
        level: 1,
        capsules: const [
          Capsule(characters: [CharacterType.coral, CharacterType.lime]),
          Capsule(),
          Capsule(characters: [CharacterType.mint]),
          Capsule(),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: true,
      ),
    );

    final key = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: const GameScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    controller.tapCapsule(0);
    controller.tapCapsule(1); // lime → empty
    expect(controller.isJumpAnimating, isTrue);
    expect(controller.landTargetIndex, isNull);
    await tester.pump(CharacterJumpTiming.durationForCount(1) * 0.45);
    await save(tester, key, 'land-jiggle-01-mid-jump');

    // Finish jump → land pulse (visual only; board stays playable).
    controller.completeCharacterJump();
    await tester.pump();
    expect(controller.isJumpAnimating, isFalse);
    expect(controller.landTargetIndex, 1);
    expect(controller.landPulse, greaterThan(0));

    // Impact / mid squash frame.
    await tester.pump(CharacterLandTiming.duration * 0.12);
    await save(tester, key, 'land-jiggle-02-squash');

    await tester.pump(CharacterLandTiming.duration * 0.28);
    await save(tester, key, 'land-jiggle-03-stretch');

    // Selection still works during land jiggle.
    controller.tapCapsule(2);
    expect(controller.state!.selectedIndex, 2);

    await tester.pump(CharacterLandTiming.duration);
    await tester.pump();
    expect(controller.landTargetIndex, isNull);
    await save(tester, key, 'land-jiggle-04-settled');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
