import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/models/character_type.dart';
import 'package:magic_sort/ui/assets/background_art.dart';
import 'package:magic_sort/ui/assets/capsule_art.dart';
import 'package:magic_sort/ui/assets/character_art.dart';
import 'package:magic_sort/ui/assets/rocket_art.dart';
import 'package:magic_sort/ui/audio/sfx.dart';

void main() {
  test('CapsuleArt placeholder has no raster paths', () {
    expect(CapsuleArt.placeholder.hasRasterArt, isFalse);
    expect(CapsuleArt.bundled.activatedAsset, 'assets/capsules/activated.png');
  });

  test('BackgroundArt bundled points at background.jpg', () {
    expect(BackgroundArt.placeholder.hasRasterArt, isFalse);
    expect(
      BackgroundArt.bundled.imageAsset,
      'assets/background/background.jpg',
    );
    expect(BackgroundArt.bundled.topScrimOpacity, greaterThanOrEqualTo(0.5));
  });

  test('RocketArt bundled points at front.png', () {
    expect(RocketArt.bundled.frontAsset, 'assets/rocket/front.png');
    expect(RocketArt.placeholder.hasRasterArt, isFalse);
  });

  test('CharacterArt smile hooks default to null paths', () {
    for (final type in CharacterType.values) {
      final art = CharacterArt.of(type);
      expect(art.assetPath, isNull);
      expect(art.smileAssetPath, isNull);
      expect(art.smileEmoji, isNotEmpty);
      expect(
        CharacterArt.suggestedSmilePath(type),
        'assets/characters/${type.name}_smile.png',
      );
    }
  });

  test('Sfx asset hooks prefer mp3 with ogg/wav fallbacks', () {
    expect(Sfx.primaryPubspecPath, 'assets/audio/woohoo.mp3');
    expect(Sfx.primaryAsset, 'audio/woohoo.mp3');
    expect(Sfx.fallbackAssets, containsAll(['audio/woohoo.ogg', 'audio/woohoo.wav']));
  });
}
