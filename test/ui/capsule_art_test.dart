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

  test('RocketArt bundled points at front.png and flame.png', () {
    expect(RocketArt.bundled.frontAsset, 'assets/rocket/front.png');
    expect(RocketArt.bundled.flameAsset, 'assets/rocket/flame.png');
    expect(RocketArt.bundled.hasFlameArt, isTrue);
    expect(RocketArt.bundled.hatchPivot.dy, greaterThan(0.3));
    expect(RocketArt.placeholder.hasRasterArt, isFalse);
    expect(RocketArt.placeholder.hasFlameArt, isFalse);
  });

  test('CharacterArt bundles idle + smile + surprise raster for every type', () {
    for (final type in CharacterType.values) {
      final art = CharacterArt.of(type);
      expect(art.hasRasterArt, isTrue);
      expect(art.assetPath, CharacterArt.suggestedIdlePath(type));
      expect(art.smileAssetPath, CharacterArt.suggestedSmilePath(type));
      expect(art.surpriseAssetPath, CharacterArt.suggestedSurprisePath(type));
      expect(art.smileEmoji, isNotEmpty);
      expect(art.surpriseEmoji, isNotEmpty);
      expect(art.primary, isNot(equals(art.secondary)));
    }
  });

  test('SFX assets are the bundled mp3 cues', () {
    expect(Sfx.bgmAsset, 'audio/bgm_loop.mp3');
    expect(Sfx.choiceAsset, 'audio/choice.mp3');
    expect(Sfx.collectFailAsset, 'audio/collect_fail.mp3');
    expect(Sfx.collectSuccessAsset, 'audio/collect_success.mp3');
    expect(Sfx.collectAttachAsset, 'audio/collect_attach.mp3');
    expect(Sfx.craneMovementAsset, 'audio/crane_movement.mp3');
    expect(Sfx.missionFailedAsset, 'audio/mission_failed.mp3');
    expect(Sfx.missionSuccessAsset, 'audio/mission_success.mp3');
  });
}
