import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/fx/capsule_load_fx.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/assets/rocket_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/rocket_panel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const out =
      '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort';

  Future<void> save(WidgetTester tester, GlobalKey key, String name) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory(out).create(recursive: true);
      await File('$out/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('rocket-timing: pad through haul then launch after beat',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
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
            ],
          ),
          Capsule(characters: [CharacterType.aqua]),
          Capsule(),
        ],
        timerSecondsRemaining: 60,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 1,
        undoAvailable: true,
      ),
    );

    final key = GlobalKey();
    var phaseLabel = 'idle';

    Future<void> pumpScene() async {
      final state = controller.state!;
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: MagicSortTheme.dark,
          home: Scaffold(
            backgroundColor: const Color(0xFF0B132B),
            body: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox(
                  width: 200,
                  height: 460,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          phaseLabel,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Expanded(
                        child: RocketPanel(
                          level: state.level,
                          width: 130,
                          loadedCount: state.loadedCount,
                          targetCount: state.targetLoadCount,
                          villainProgress: 0.12,
                          launching: state.isWon,
                          art: RocketArt.bundled,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    // Celebrate (grab pending) — rocket on pad, 0 loaded.
    controller.tapCapsule(1);
    controller.tapCapsule(0);
    controller.completeCharacterJump();
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);
    phaseLabel = '01-grab-ready (celebrate)';
    await pumpScene();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump();
    await save(tester, key, 'rocket-timing-01-grab');

    // Haul / move — still on pad, load not committed until grab.
    controller.beginLoadFxHaul();
    phaseLabel = '02-move (hauling)';
    await pumpScene();
    await save(tester, key, 'rocket-timing-02-move');

    // Cargo commit at claw grab — pending win, rocket still on pad.
    controller.markLoadFxGrabbed();
    controller.commitLoadFxRelease();
    expect(controller.debugPendingWin, isTrue);
    expect(controller.state!.isWon, isFalse);
    phaseLabel = '03-cargo (released, pad)';
    await pumpScene();
    await save(tester, key, 'rocket-timing-03-cargo');

    // Haul retract complete — beat starts; still not launching.
    controller.completeLoadFx();
    expect(controller.state!.isWon, isFalse);
    phaseLabel = '04-beat (post-haul)';
    await pumpScene();
    await save(tester, key, 'rocket-timing-04-beat');

    // Controllers use zone Timers — advance the binding clock, not wall time.
    await tester.pump(
      GameController.rocketLaunchDelay + const Duration(milliseconds: 60),
    );
    expect(controller.state!.isWon, isTrue);
    phaseLabel = '05-launch (isWon)';
    await pumpScene();
    await tester.pump(const Duration(milliseconds: 280));
    await save(tester, key, 'rocket-timing-05-launch');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
