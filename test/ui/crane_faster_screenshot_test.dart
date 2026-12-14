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

  testWidgets('crane-react short celebrate→haul + select mid-haul',
      (tester) async {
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
          Capsule(
            characters: [
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
              CharacterType.aqua,
            ],
          ),
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.lime,
            ],
          ),
          Capsule(characters: [CharacterType.coral]),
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

    // Trigger load FX for the already-complete aqua via any pour.
    controller.tapCapsule(2);
    controller.tapCapsule(3);
    controller.completeCharacterJump();
    await tester.pump();
    expect(controller.loadFx, isNotNull);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);
    await save(tester, key, 'crane-react-01-celebrate');

    // Minimal celebrate → haul starts (motion pace unchanged at 2400ms).
    await tester.pump(CapsuleLoadFxTiming.celebrate);
    await tester.pump();
    expect(controller.loadFx!.phase, CapsuleLoadPhase.hauling);
    await save(tester, key, 'crane-react-02-approach');

    // Mid move-to-source / descend: player can still select.
    await tester.pump(CraneTimeline.total * 0.12);
    controller.tapCapsule(1);
    expect(controller.state!.selectedIndex, 1);
    await tester.pump();
    await save(tester, key, 'crane-react-03-select-mid-haul');

    // Reaction delay is short; haul motion itself stays ~2.4s.
    expect(CapsuleLoadFxTiming.celebrate.inMilliseconds, lessThanOrEqualTo(300));
    expect(CraneTimeline.total.inMilliseconds, 2400);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
