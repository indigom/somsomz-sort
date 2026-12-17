import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/villains/villain_id.dart';
import 'package:magic_sort/ui/assets/villain_art.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every villain has a 2-frame walk cycle that loads', () async {
    for (final id in VillainId.values) {
      final art = VillainArt.forId(id);
      expect(art.hasWalkFrames, isTrue, reason: '$id');
      expect(art.walkAssets.length, 2, reason: '$id');
      for (final path in art.walkAssets) {
        final data = await rootBundle.load(path);
        expect(data.lengthInBytes, greaterThan(1000), reason: path);
      }
    }
  });

  test('walk paths follow v{N}_walk0{1,2} layout', () {
    for (final id in VillainId.values) {
      final art = VillainArt.forId(id);
      expect(
        art.walkAssets[0],
        'assets/villains/v${id.number}_walk01.png',
      );
      expect(
        art.walkAssets[1],
        'assets/villains/v${id.number}_walk02.png',
      );
    }
  });
}
