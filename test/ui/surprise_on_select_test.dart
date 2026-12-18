import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/capsule_art.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';

List<String> _paths(WidgetTester tester) {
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

  testWidgets('only liftable top-run shows surprise when selected',
      (tester) async {
    final out = Directory('/opt/cursor/artifacts/surprise-select')
      ..createSync(recursive: true);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    final ctx = tester.element(find.byType(SizedBox));
    await tester.runAsync(() async {
      for (final path in CharacterArt.allAssetPaths) {
        await precacheImage(AssetImage(path), ctx);
      }
    });

    // Bottom two seated (mint), top-run of two coral — only coral rises/surprises.
    const capsule = Capsule(
      capacity: 4,
      characters: [
        CharacterType.mint,
        CharacterType.mint,
        CharacterType.coral,
        CharacterType.coral,
      ],
    );
    expect(capsule.topRunLength, 2);

    var selected = false;
    final key = GlobalKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF12203A),
          body: StatefulBuilder(
            builder: (context, setState) {
              return Center(
                child: RepaintBoundary(
                  key: key,
                  child: CapsuleWidget(
                    capsule: capsule,
                    selected: selected,
                    surprised: selected,
                    activated: false,
                    width: 72,
                    height: 220,
                    characterSize: 40,
                    art: CapsuleArt.placeholder,
                    onTap: () => setState(() => selected = !selected),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();

    var paths = _paths(tester);
    expect(paths.where((p) => p.contains('_surprise')), isEmpty,
        reason: 'idle paths=$paths');
    await tester.runAsync(() => _save(key, '${out.path}/select-01-idle.png'));

    await tester.tap(find.byType(CapsuleWidget));
    await tester.pump();
    paths = _paths(tester);
    final surprise = paths.where((p) => p.contains('_surprise')).toList();
    final idleMint = paths
        .where((p) => p == 'assets/characters/mint.png')
        .toList();
    // Only the two coral top-run faces surprise; mint stays idle.
    expect(surprise, hasLength(2), reason: 'paths=$paths');
    expect(surprise.every((p) => p.contains('coral_surprise')), isTrue);
    expect(idleMint, hasLength(2), reason: 'seated mint stay idle: $paths');
    final faces = tester
        .widgetList<CharacterWidget>(find.byType(CharacterWidget))
        .toList();
    expect(faces.where((f) => f.surprised), hasLength(2));
    expect(
      faces.where((f) => f.surprised).every((f) => f.lifted),
      isTrue,
      reason: 'surprise only on rising/liftable faces',
    );
    expect(
      faces.where((f) => !f.surprised).every((f) => !f.lifted),
      isTrue,
      reason: 'seated faces stay idle',
    );
    await tester
        .runAsync(() => _save(key, '${out.path}/select-02-toprun-only.png'));

    await tester.tap(find.byType(CapsuleWidget));
    await tester.pump();
    paths = _paths(tester);
    expect(paths.any((p) => p.contains('_surprise')), isFalse,
        reason: 'deselected paths=$paths');
    await tester.runAsync(() => _save(key, '${out.path}/select-03-idle.png'));

    // Completed haul cargo: not selected, not surprised → every face smiles.
    const complete = Capsule(
      capacity: 4,
      characters: [
        CharacterType.coral,
        CharacterType.coral,
        CharacterType.coral,
        CharacterType.coral,
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CapsuleWidget(
            capsule: complete,
            selected: false,
            surprised: false,
            activated: true,
            width: 72,
            height: 220,
            characterSize: 40,
            art: CapsuleArt.placeholder,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    paths = _paths(tester);
    expect(paths.where((p) => p.contains('coral_smile')), hasLength(4),
        reason: 'haul cargo smiles all: $paths');
    expect(paths.any((p) => p.contains('_surprise')), isFalse, reason: '$paths');

    const w = CharacterWidget(
      type: CharacterType.coral,
      smiling: true,
      surprised: true,
    );
    expect(w.expression, CharacterFaceExpression.surprised);
  });
}
