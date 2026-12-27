import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:magic_sort/ranking/ranking_api.dart';

class FakePlayer {
  FakePlayer(this.nickname, {this.unlockedLevel = 1, Map<int, int>? best})
      : best = best ?? {};

  final String nickname;
  int unlockedLevel;
  final Map<int, int> best;
}

/// In-memory server speaking the same JSON as `api/`.
class FakeRankingServer {
  final Map<String, FakePlayer> players = {};
  bool offline = false;

  /// Handles the next request but loses the answer.
  bool dropNextAnswer = false;
  int requests = 0;

  /// Runs before a records upload is answered.
  Future<void> Function()? onSubmit;

  RankingApi get api => RankingApi(
        client: MockClient(_handle),
        base: Uri.parse('http://ranking.test/'),
      );

  Future<http.Response> _handle(http.Request request) async {
    final response = await _answer(request);
    if (dropNextAnswer) {
      dropNextAnswer = false;
      throw http.ClientException('connection lost');
    }
    return response;
  }

  Future<http.Response> _answer(http.Request request) async {
    requests++;
    if (offline) throw http.ClientException('offline');
    switch (request.url.path) {
      case '/api/ranking':
        final ranked = players.values.where((p) => p.unlockedLevel > 1);
        return _json({
          'players': [
            for (final (index, player) in ranked.indexed)
              {
                'rank': index + 1,
                'nickname': player.nickname,
                'topLevel': player.unlockedLevel - 1,
                'totalSeconds': _total(player),
              },
          ],
        });
      case '/api/players':
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final nickname = body['nickname'] as String;
        final code = body['code'] as String;
        if (nickname.length < 2) return _json({'error': 'invalid_nickname'}, 400);
        final taken = players.entries
            .any((e) => e.value.nickname == nickname && e.key != code);
        if (taken) return _json({'error': 'nickname_taken'}, 409);
        players.putIfAbsent(code, () => FakePlayer(nickname));
        return _json({'id': code, 'nickname': nickname});
    }
    final player = players[request.headers['x-player-code']?.toUpperCase()];
    if (player == null) return _json({'error': 'unknown_code'}, 401);
    if (request.url.path == '/api/records') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      player.unlockedLevel =
          max(player.unlockedLevel, body['unlockedLevel'] as int);
      for (final record in body['records'] as List<dynamic>) {
        final level = record['level'] as int;
        final seconds = record['seconds'] as int;
        player.best[level] = min(seconds, player.best[level] ?? seconds);
      }
      await onSubmit?.call();
    }
    return _json({
      'nickname': player.nickname,
      'unlockedLevel': player.unlockedLevel,
      'records': [
        for (final e in player.best.entries)
          {'level': e.key, 'seconds': e.value},
      ],
      'topLevel': player.unlockedLevel - 1,
      'totalSeconds': _total(player),
      'rank': player.unlockedLevel > 1 ? 1 : null,
    });
  }

  int _total(FakePlayer player) => player.best.values.fold(0, (a, b) => a + b);

  http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json'},
      );
}
