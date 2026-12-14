import 'package:shared_preferences/shared_preferences.dart';

import '../level_config.dart';

/// Persists highest unlocked level and simple settings locally.
class ProgressStore {
  static const _keyMaxUnlocked = 'magic_sort_max_unlocked_level';
  static const _keySoundEnabled = 'magic_sort_sound_enabled';
  static const int defaultUnlocked = 1;

  Future<int> loadMaxUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getInt(_keyMaxUnlocked) ?? defaultUnlocked;
    return raw.clamp(defaultUnlocked, LevelConfig.totalLevels);
  }

  Future<void> unlockThrough(int level) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_keyMaxUnlocked) ?? defaultUnlocked;
    final capped = level.clamp(defaultUnlocked, LevelConfig.totalLevels);
    if (capped > current) {
      await prefs.setInt(_keyMaxUnlocked, capped);
    }
  }

  Future<bool> loadSoundEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySoundEnabled) ?? true;
  }

  Future<void> setSoundEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySoundEnabled, enabled);
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMaxUnlocked, defaultUnlocked);
  }
}
