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
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<String> _characterAssets(WidgetTester tester) {
  return tester
      .widgetList<Image>(find.byType(Image))
      .map((img) => img.image)
      .whereType<AssetImage>()
      .map((a) => a.assetName)
      .where((p) => p.contains('assets/characters/'))
      .toList();
}

Future<void> _save(GlobalKey key, String path) async {
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1.6);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'GameScreen: completed capsule stays smile through crane haul',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final out = Directory(
        '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/haul-smile')
      ..createSync(recursive: true);

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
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
    final ctx = tester.element(find.byType(GameScreen));
    await tester.runAsync(() async {
      for (final path in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(path), ctx);
      }
    });
    await tester.pump();

    controller.tapCapsule(1);
    controller.tapCapsule(0);
    await tester.pump();
    controller.completeCharacterJump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.loadFx, isNotNull);
    expect(controller.loadFx!.phase, CapsuleLoadPhase.celebrate);

    var faces = tester
        .widgetList<CharacterWidget>(find.byType(CharacterWidget))
        .where((f) => f.type == CharacterType.coral)
        .toList();
    expect(faces, isNotEmpty);
    expect(faces.every((f) => f.smiling && !f.surprised), isTrue,
        reason: 'celebrate faces should smile');
    var paths = _characterAssets(tester);
    expect(paths.where((p) => p.contains('coral_smile')), hasLength(4),
        reason: 'celebrate paths=$paths');
    expect(paths.any((p) => p.contains('_surprise')), isFalse, reason: '$paths');
    await tester.runAsync(
        () => _save(key, '${out.path}/haul-smile-01-celebrate.png'));

    await tester.pump(CapsuleLoadFxTiming.celebrate);
    await tester.pump();
    expect(controller.loadFx!.phase, CapsuleLoadPhase.hauling);

    faces = tester
        .widgetList<CharacterWidget>(find.byType(CharacterWidget))
        .where((f) => f.type == CharacterType.coral)
        .toList();
    expect(faces, hasLength(4), reason: 'board copy still visible pre-grab');
    expect(faces.every((f) => f.smiling && !f.surprised), isTrue,
        reason: 'pre-grab haul should keep smile');
    paths = _characterAssets(tester);
    expect(paths.where((p) => p.contains('coral_smile')), hasLength(4),
        reason: 'pre-grab paths=$paths');
    expect(paths.any((p) => p.contains('_surprise')), isFalse, reason: '$paths');
    await tester.runAsync(
        () => _save(key, '${out.path}/haul-smile-02-approach.png'));

    // Past grab into travel so cargo is clearly on the claw, off the board.
    await tester.pump(CraneTimeline.total * 0.45);
    await tester.pump();
    expect(controller.loadFx!.grabbed, isTrue);
    expect(controller.state!.capsules[0].loaded, isTrue);

    faces = tester
        .widgetList<CharacterWidget>(find.byType(CharacterWidget))
        .where((f) => f.type == CharacterType.coral)
        .toList();
    expect(faces, hasLength(4), reason: 'claw cargo shows the 4 coral faces');
    expect(faces.every((f) => f.smiling && !f.surprised), isTrue,
        reason: 'haul cargo should smile, got '
            '${faces.map((f) => f.expression).toList()}');
    paths = _characterAssets(tester);
    expect(paths.where((p) => p.contains('coral_smile')), hasLength(4),
        reason: 'cargo paths=$paths');
    expect(paths.any((p) => p.contains('_surprise')), isFalse, reason: '$paths');
    await tester.runAsync(
        () => _save(key, '${out.path}/haul-smile-03-cargo.png'));

    controller.disposeController();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
