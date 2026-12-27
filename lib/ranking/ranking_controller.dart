import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/progress/progress_store.dart';
import 'ranking_api.dart';

/// Ranking identity and sync.
///
/// Progress always lives on the device first. The server copy is a backup and
/// the source of the ranking, so nothing here may block or fail a game.
class RankingController extends ChangeNotifier {
  RankingController({
    required ProgressStore progress,
    RankingApi? api,
    this.onProgressChanged,
  })  : _progress = progress,
        _api = api ?? RankingApi();

  // No 0/O, 1/I/L or U, so a handwritten code reads back unambiguously.
  static const _codeAlphabet = '23456789ABCDEFGHJKMNPQRSTVWXYZ';

  static const _keyCode = 'magic_sort_player_code';
  static const _keyNickname = 'magic_sort_player_nickname';

  final ProgressStore _progress;
  final RankingApi _api;

  /// Called when progress from the server was written to this device.
  final Future<void> Function()? onProgressChanged;

  String? _code;
  String? _nickname;
  PlayerProfile? _profile;
  List<RankingEntry>? _players;
  RankingException? _error;
  bool _refreshing = false;
  bool _refreshAgain = false;
  Future<void>? _syncing;
  bool _syncAgain = false;

  /// Kept until the server answers. If only the answer was lost, trying again
  /// with the same code finds the player that was already created.
  ({String nickname, String code})? _pendingRegistration;

  /// While the device changes hands, nothing may be uploaded: the stored
  /// progress and the code can belong to different players.
  bool _switchingPlayer = false;

  bool get isRegistered => _code != null;
  String? get recoveryCode => _code;
  String? get nickname => _profile?.nickname ?? _nickname;

  /// Null until the server has answered at least once.
  PlayerProfile? get profile => _profile;
  List<RankingEntry>? get players => _players;
  RankingException? get error => _error;
  bool get isRefreshing => _refreshing;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _code = prefs.getString(_keyCode);
    _nickname = prefs.getString(_keyNickname);
    notifyListeners();
  }

  /// Uploads this device's progress, then reloads the list.
  Future<void> refresh() async {
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    notifyListeners();
    try {
      do {
        _refreshAgain = false;
        _error = null;
        try {
          if (isRegistered) await sync();
          _players = await _api.fetchRanking();
        } on RankingException catch (error) {
          _error = error;
        }
      } while (_refreshAgain);
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  /// Creates a player and returns its recovery code.
  Future<String> register(String nickname) async {
    var pending = _pendingRegistration;
    if (pending == null || pending.nickname != nickname) {
      pending = (nickname: nickname, code: _newCode());
      _pendingRegistration = pending;
    }
    final saved = await _api.register(nickname: nickname, code: pending.code);
    await _saveIdentity(pending.code, saved);
    _pendingRegistration = null;
    notifyListeners();
    unawaited(refresh());
    return pending.code;
  }

  /// Continues as the player who owns [code].
  ///
  /// Progress made on this device before registering is merged in. If the
  /// device already belongs to another player, its progress is replaced so
  /// that the two players' records do not mix.
  Future<void> restore(String code) async {
    final restored = await _api.fetchProfile(code);
    final formatted = _formatCode(code);
    _switchingPlayer = true;
    try {
      await _syncing?.catchError((Object _) {});
      if (isRegistered && _code != formatted) {
        await _progress.replaceProgress(
          maxUnlocked: restored.unlockedLevel,
          bestSeconds: restored.bestSeconds,
        );
      } else {
        await _mergeProgress(restored);
      }
      await _saveIdentity(formatted, restored.nickname);
      _profile = restored;
    } finally {
      _switchingPlayer = false;
    }
    await onProgressChanged?.call();
    notifyListeners();
    unawaited(refresh());
  }

  void syncInBackground() {
    unawaited(sync().catchError((Object _) {
      // Records stay on the device and go out with the next sync.
    }));
  }

  /// Uploads every local record. Safe to repeat: the server keeps the best.
  Future<void> sync() {
    if (_switchingPlayer) return Future.value();
    if (_syncing case final running?) {
      _syncAgain = true;
      return running;
    }
    return _syncing = _runSync().whenComplete(() => _syncing = null);
  }

  Future<void> _runSync() async {
    do {
      _syncAgain = false;
      final code = _code;
      if (code == null) return;
      final synced = await _api.submit(
        code: code,
        unlockedLevel: await _progress.loadMaxUnlocked(),
        bestSeconds: await _progress.loadBestSeconds(),
      );
      await _mergeProgress(synced);
      _profile = synced;
      await onProgressChanged?.call();
      notifyListeners();
    } while (_syncAgain);
  }

  Future<void> _mergeProgress(PlayerProfile from) async {
    await _progress.unlockThrough(from.unlockedLevel);
    await _progress.mergeBestSeconds(from.bestSeconds);
  }

  Future<void> _saveIdentity(String code, String nickname) async {
    _code = code;
    _nickname = nickname;
    _profile = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCode, code);
    await prefs.setString(_keyNickname, nickname);
  }

  static String _newCode() {
    final random = Random.secure();
    return _formatCode([
      for (var i = 0; i < 12; i++)
        _codeAlphabet[random.nextInt(_codeAlphabet.length)],
    ].join());
  }

  static String _formatCode(String input) {
    final compact = input.toUpperCase().replaceAll(RegExp(r'[\s-]'), '');
    return [
      for (var i = 0; i < compact.length; i += 4)
        compact.substring(i, (i + 4).clamp(0, compact.length)),
    ].join('-');
  }
}
