import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../level_config.dart';

/// Persists unlocked levels, best clear times and simple settings locally.
class ProgressStore {
  static const _keyMaxUnlocked = 'magic_sort_max_unlocked_level';
  static const _keySoundEnabled = 'magic_sort_sound_enabled';
  static const _keyBestSeconds = 'magic_sort_best_seconds';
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

  /// Best clear time in seconds, by level.
  Future<Map<int, int>> loadBestSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    return _readBest(prefs);
  }

  /// Keeps the faster of the stored and given time for each level.
  Future<void> mergeBestSeconds(Map<int, int> times) async {
    final prefs = await SharedPreferences.getInstance();
    final best = _readBest(prefs);
    times.forEach((level, seconds) {
      best[level] = min(seconds, best[level] ?? seconds);
    });
    await _writeBest(prefs, best);
  }

  /// Overwrites this device's progress with another player's.
  Future<void> replaceProgress({
    required int maxUnlocked,
    required Map<int, int> bestSeconds,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _keyMaxUnlocked,
      maxUnlocked.clamp(defaultUnlocked, LevelConfig.totalLevels),
    );
    await _writeBest(prefs, bestSeconds);
  }

  Map<int, int> _readBest(SharedPreferences prefs) {
    try {
      final raw = jsonDecode(prefs.getString(_keyBestSeconds) ?? '{}');
      return {
        for (final entry in (raw as Map<String, dynamic>).entries)
          int.parse(entry.key): entry.value as int,
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeBest(SharedPreferences prefs, Map<int, int> best) {
    return prefs.setString(
      _keyBestSeconds,
      jsonEncode({for (final e in best.entries) '${e.key}': e.value}),
    );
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
    await prefs.remove(_keyBestSeconds);
  }
}
