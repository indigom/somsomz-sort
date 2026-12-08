import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/logic/level_generator.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Phone-sized game-screen captures for layout review.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/layout_shots',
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
      } catch (_) {
        // try next
      }
    }
    fail('No writable screenshot output directory');
  });

  Future<void> capture({
    required WidgetTester tester,
    required String name,
    required GameState state,
    Size surface = const Size(390, 844),
  }) async {
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    controller.debugLoadState(state);

    final key = GlobalKey();
    await tester.binding.setSurfaceSize(surface);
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

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

    late final ui.Image image;
    await tester.runAsync(() async {
      image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${outDir.path}/$name.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      expect(await file.exists(), isTrue);
      expect(await file.length(), greaterThan(1000));
    });
    image.dispose();
  }

  testWidgets('layout-4 (2+2 synthetic board)', (tester) async {
    await capture(
      tester: tester,
      name: 'layout-4',
      state: _syntheticBoard(capsuleCount: 4, level: 1),
    );
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('layout-5 (level 1 → 3+2)', (tester) async {
    final gen = LevelGenerator(random: Random(7));
    expect(gen.capsuleCountForLevel(1), 5);
    await capture(
      tester: tester,
      name: 'layout-5',
      state: gen.generate(1),
    );
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('layout-6 (level 11 → 3+3)', (tester) async {
    final gen = LevelGenerator(random: Random(7));
    expect(gen.capsuleCountForLevel(11), 6);
    await capture(
      tester: tester,
      name: 'layout-6',
      state: gen.generate(11),
    );
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('layout-max (level 100 → 6+5)', (tester) async {
    final gen = LevelGenerator(random: Random(7));
    expect(gen.capsuleCountForLevel(100), 11);
    await capture(
      tester: tester,
      name: 'layout-max',
      state: gen.generate(100),
    );
  }, timeout: const Timeout(Duration(minutes: 1)));
}

GameState _syntheticBoard({required int capsuleCount, required int level}) {
  final types = CharacterType.values;
  final capsules = <Capsule>[];
  final targetTypes = (capsuleCount - 2).clamp(1, types.length);
  for (var t = 0; t < targetTypes; t++) {
    capsules.add(
      Capsule(characters: List.filled(Capsule.capacity, types[t])),
    );
  }
  while (capsules.length < capsuleCount) {
    capsules.add(const Capsule());
  }
  if (capsules.length >= 3 &&
      capsules[0].characters.isNotEmpty &&
      capsules.last.isEmpty) {
    final moving = capsules[0].top!;
    capsules[0] = capsules[0].withTopRemoved();
    capsules[capsules.length - 1] = capsules.last.withTopAdded(moving);
  }

  return GameState(
    level: level,
    capsules: capsules,
    timerSecondsRemaining: 90,
    timerSecondsTotal: 90,
    loadedCount: 0,
    targetLoadCount: targetTypes,
    undoAvailable: true,
  );
}
