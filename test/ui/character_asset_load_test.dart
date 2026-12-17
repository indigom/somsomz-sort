import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/widgets/character_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all character idle/smile/surprise asset bytes load', () async {
    for (final type in CharacterType.values) {
      final art = CharacterArt.of(type);
      for (final path in [
        art.assetPath!,
        art.smileAssetPath!,
        art.surpriseAssetPath!,
      ]) {
        final data = await rootBundle.load(path);
        expect(data.lengthInBytes, greaterThan(1000), reason: path);
      }
    }
  });

  testWidgets('CharacterWidget never falls back when assets exist', (tester) async {
    final errors = <String>[];
    FlutterError.onError = (details) {
      errors.add(details.toString());
    };
    await tester.binding.setSurfaceSize(const Size(400, 200));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Wrap(
            children: [
              for (final type in CharacterType.values) ...[
                CharacterWidget(type: type, size: 48),
                CharacterWidget(type: type, size: 48, smiling: true),
                CharacterWidget(type: type, size: 48, surprised: true),
              ],
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Placeholders use emoji Text; raster path should not leave many Text glyphs.
    // Ensure Image widgets present.
    expect(find.byType(Image), findsWidgets);
    expect(errors.where((e) => e.contains('Unable to load')).isEmpty, isTrue,
        reason: errors.join('\n'));
  });
}
