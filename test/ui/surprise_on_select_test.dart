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

  testWidgets('selected capsule shows surprise; deselect returns idle',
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

    const capsule = Capsule(
      characters: [
        CharacterType.mint,
        CharacterType.coral,
        CharacterType.aqua,
      ],
    );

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
    expect(paths.every((p) => !p.contains('_surprise') && !p.contains('_smile')),
        isTrue,
        reason: 'idle paths=$paths');
    await tester.runAsync(() => _save(key, '${out.path}/select-01-idle.png'));

    await tester.tap(find.byType(CapsuleWidget));
    await tester.pump();
    paths = _paths(tester);
    expect(paths.every((p) => p.contains('_surprise')), isTrue,
        reason: 'selected paths=$paths');
    expect(
      find.bySemanticsLabel(RegExp(r'character .+ surprised')),
      findsWidgets,
    );
    await tester
        .runAsync(() => _save(key, '${out.path}/select-02-surprised.png'));

    await tester.tap(find.byType(CapsuleWidget));
    await tester.pump();
    paths = _paths(tester);
    expect(paths.any((p) => p.contains('_surprise')), isFalse,
        reason: 'deselected paths=$paths');
    await tester.runAsync(() => _save(key, '${out.path}/select-03-idle.png'));

    // Selection surprise beats smile flags.
    const w = CharacterWidget(
      type: CharacterType.coral,
      smiling: true,
      surprised: true,
    );
    expect(w.expression, CharacterFaceExpression.surprised);
    expect(CharacterArt.rasterArtRevision, 6);
  });
}
