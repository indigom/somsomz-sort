import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/game/level_config.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProgressStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('does not unlock past totalLevels', () async {
      final store = ProgressStore();
      await store.unlockThrough(LevelConfig.totalLevels + 5);
      expect(await store.loadMaxUnlocked(), LevelConfig.totalLevels);
    });

    test('clamps previously saved overflow values on load', () async {
      SharedPreferences.setMockInitialValues({
        'magic_sort_max_unlocked_level': 101,
      });
      final store = ProgressStore();
      expect(await store.loadMaxUnlocked(), LevelConfig.totalLevels);
    });

    test('sound enabled defaults true and persists', () async {
      final store = ProgressStore();
      expect(await store.loadSoundEnabled(), isTrue);
      await store.setSoundEnabled(false);
      expect(await store.loadSoundEnabled(), isFalse);
    });
  });
}
