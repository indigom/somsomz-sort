import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/game_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:magic_sort/ui/widgets/game_dialogs.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outCandidates = [
    '/cursor/stores/bc-b364de72-f878-4fd0-8b45-2852ed9f405f/media/magic-sort',
    'build/launch_dialog_shots',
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
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${outDir.path}/$name.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      expect(await file.length(), greaterThan(1000));
      image.dispose();
    });
  }

  Future<void> pumpGame({
    required WidgetTester tester,
    required GlobalKey key,
    required Size surface,
    required GameState state,
  }) async {
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();
    controller.debugLoadState(state);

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
    // Post-frame outcome dialog; keep a short window so a launching rocket
    // is still on-screen for clear screenshots.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 120));
  }

  GameState wonState() => GameState(
        level: 3,
        capsules: const [
          Capsule(loaded: true),
          Capsule(loaded: true),
          Capsule(loaded: true),
          Capsule(),
          Capsule(),
        ],
        timerSecondsRemaining: 40,
        timerSecondsTotal: 60,
        loadedCount: 3,
        targetLoadCount: 3,
        undoAvailable: false,
        outcome: LevelOutcome.won,
      );

  GameState failState() => GameState(
        level: 3,
        capsules: const [
          Capsule(characters: [
            CharacterType.aqua,
            CharacterType.coral,
          ]),
          Capsule(characters: [
            CharacterType.coral,
            CharacterType.aqua,
          ]),
          Capsule(characters: [
            CharacterType.lime,
            CharacterType.lime,
            CharacterType.lime,
            CharacterType.aqua,
          ]),
          Capsule(characters: [CharacterType.coral]),
          Capsule(characters: [CharacterType.aqua, CharacterType.lime]),
        ],
        timerSecondsRemaining: 0,
        timerSecondsTotal: 60,
        loadedCount: 0,
        targetLoadCount: 3,
        undoAvailable: false,
        outcome: LevelOutcome.failedTimeout,
      );

  testWidgets('launch-dialog-clear small 360x640', (tester) async {
    final key = GlobalKey();
    await pumpGame(
      tester: tester,
      key: key,
      surface: const Size(360, 640),
      state: wonState(),
    );
    expect(find.text('레벨 클리어! 🚀'), findsOneWidget);
    await saveFrame(tester, key, 'launch-dialog-clear-small');
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('launch-dialog-clear large 414x896', (tester) async {
    final key = GlobalKey();
    await pumpGame(
      tester: tester,
      key: key,
      surface: const Size(414, 896),
      state: wonState(),
    );
    expect(find.text('레벨 클리어! 🚀'), findsOneWidget);
    await saveFrame(tester, key, 'launch-dialog-clear-large');
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('launch-dialog-fail small 360x640', (tester) async {
    final key = GlobalKey();
    await pumpGame(
      tester: tester,
      key: key,
      surface: const Size(360, 640),
      state: failState(),
    );
    expect(find.text('실패'), findsOneWidget);
    await saveFrame(tester, key, 'launch-dialog-fail-small');
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('launch-dialog-fail large 414x896', (tester) async {
    final key = GlobalKey();
    await pumpGame(
      tester: tester,
      key: key,
      surface: const Size(414, 896),
      state: failState(),
    );
    expect(find.text('실패'), findsOneWidget);
    await saveFrame(tester, key, 'launch-dialog-fail-large');
  }, timeout: const Timeout(Duration(minutes: 1)));

  testWidgets('compact sheet leaves room for rocket (layout sanity)',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: MagicSortTheme.dark,
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: Stack(
                children: [
                  const Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 88,
                      height: 400,
                      child: ColoredBox(
                        color: Colors.red,
                        child: Center(child: Text('ROCKET')),
                      ),
                    ),
                  ),
                  Center(
                    child: ElevatedButton(
                      onPressed: () {
                        showSuccessDialog(
                          context: context,
                          onNext: () {},
                          onReplay: () {},
                        );
                      },
                      child: const Text('open'),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('레벨 클리어! 🚀'), findsOneWidget);
    expect(find.text('ROCKET'), findsOneWidget);
  });
}
