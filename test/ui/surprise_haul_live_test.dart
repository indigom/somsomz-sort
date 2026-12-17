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
import 'package:magic_sort/ui/assets/capsule_art.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> _assetPaths(WidgetTester tester) {
  return tester
      .widgetList<Image>(find.byType(Image))
      .map((img) => img.image)
      .whereType<AssetImage>()
      .map((a) => a.assetName)
      .toList();
}

Future<void> _save(GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('controller auto-hauls; board+cargo use *_surprise.png',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final out = Directory('/opt/cursor/artifacts/surprise-debug')
      ..createSync(recursive: true);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final ctx = tester.element(find.byType(SizedBox));
    await tester.runAsync(() async {
      for (final path in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(path), ctx);
      }
    });

    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    addTearDown(controller.disposeController);
    await controller.init();

    controller.debugLoadState(
      const GameState(
        level: 1,
        capsules: [
          Capsule(
            characters: [
              CharacterType.coral,
              CharacterType.coral,
              CharacterType.coral,
            ],
          ),
          Capsule(characters: [CharacterType.coral]),
          Capsule(),
        ],
        timerSecondsRemaining: 90,
        timerSecondsTotal: 90,
        loadedCount: 0,
        targetLoadCount: 2,
        undoAvailable: false,
      ),
    );

    final boardKey = GlobalKey();
    final cargoKey = GlobalKey();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF12203A),
            body: Consumer<GameController>(
              builder: (context, c, _) {
                final fx = c.loadFx;
                final board = c.state!.capsules[0];
                final haulSurprised = fx != null &&
                    fx.index == 0 &&
                    fx.phase == CapsuleLoadPhase.hauling;
                final boardCapsule =
                    (board.loaded && fx != null) ? fx.capsule : board;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    RepaintBoundary(
                      key: boardKey,
                      child: CapsuleWidget(
                        capsule: boardCapsule,
                        selected: false,
                        activated: boardCapsule.isComplete && !haulSurprised,
                        surprised: haulSurprised,
                        width: 72,
                        height: 220,
                        characterSize: 40,
                        art: CapsuleArt.placeholder,
                        onTap: () {},
                      ),
                    ),
                    const SizedBox(width: 24),
                    if (fx != null && fx.phase == CapsuleLoadPhase.hauling)
                      RepaintBoundary(
                        key: cargoKey,
                        child: CapsuleWidget(
                          capsule: fx.capsule,
                          selected: false,
                          activated: false,
                          surprised: true,
                          width: 72,
                          height: 220,
                          characterSize: 40,
                          art: CapsuleArt.placeholder,
                          onTap: () {},
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    controller.completeCharacterJump();
    await tester.pump();
    expect(controller.loadFx, isNotNull);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);

    var paths = _assetPaths(tester);
    expect(paths.any((p) => p.contains('_smile')), isTrue, reason: '$paths');
    await tester.runAsync(
        () => _save(boardKey, '${out.path}/live-celebrate-smile.png'));

    // Controller timer advances celebrate → haul (no GameScreen build timer).
    await tester.pump(CapsuleLoadFxTiming.celebrate);
    await tester.pump();
    expect(controller.loadFx!.phase, CapsuleLoadPhase.hauling);

    paths = _assetPaths(tester);
    expect(
      paths.where((p) => p.contains('_surprise')).length,
      greaterThanOrEqualTo(4),
      reason: 'haul paths=$paths',
    );
    expect(paths.any((p) => p.contains('_smile')), isFalse, reason: '$paths');
    expect(
      find.bySemanticsLabel(RegExp(r'character coral surprised')),
      findsWidgets,
    );

    await tester.runAsync(
        () => _save(boardKey, '${out.path}/live-haul-surprise-board.png'));
    await tester.runAsync(
        () => _save(cargoKey, '${out.path}/live-haul-surprise-cargo.png'));

    const w = CharacterWidget(
      type: CharacterType.coral,
      smiling: true,
      surprised: true,
    );
    expect(w.expression, CharacterFaceExpression.surprised);
  });
}
