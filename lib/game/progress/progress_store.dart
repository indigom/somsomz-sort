import 'package:shared_preferences/shared_preferences.dart';

/// Persists highest unlocked level locally.
class ProgressStore {
  static const _keyMaxUnlocked = 'magic_sort_max_unlocked_level';
  static const int defaultUnlocked = 1;

  Future<int> loadMaxUnlocked() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_keyMaxUnlocked) ?? defaultUnlocked;
  }

  Future<void> unlockThrough(int level) async {
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_keyMaxUnlocked) ?? defaultUnlocked;
    if (level > current) {
      await prefs.setInt(_keyMaxUnlocked, level);
    }
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_keyMaxUnlocked, defaultUnlocked);
  }
}
