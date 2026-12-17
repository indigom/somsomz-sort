import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/layout/playfield_layout.dart';
import 'package:magic_sort/game/models/capsule.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/capsule_art.dart';
import 'package:magic_sort/ui/widgets/capsule_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('surprised complete capsule paints surprise assets, not smile',
      (tester) async {
    final capsule = Capsule(
      capacity: 4,
      characters: const [
        CharacterType.coral,
        CharacterType.coral,
        CharacterType.coral,
        CharacterType.coral,
      ],
    );
    expect(capsule.isComplete, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CapsuleWidget(
            capsule: capsule,
            selected: false,
            activated: true,
            surprised: true,
            width: 56,
            height: 180,
            characterSize: 28,
            art: CapsuleArt.placeholder,
            onTap: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final paths = tester
        .widgetList<Image>(find.byType(Image))
        .map((img) => img.image)
        .whereType<AssetImage>()
        .map((a) => a.assetName)
        .toList();

    expect(paths, isNotEmpty);
    expect(paths.every((p) => p.endsWith('_surprise.png')), isTrue,
        reason: '$paths');
    expect(paths.any((p) => p.contains('_smile')), isFalse);
  });

  test('villainDisplayScale is 120%', () {
    expect(villainDisplayScale, closeTo(1.2, 0.001));
  });
}
