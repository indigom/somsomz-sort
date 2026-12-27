import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// One row of the public ranking.
class RankingEntry {
  const RankingEntry({
    required this.rank,
    required this.nickname,
    required this.topLevel,
    required this.totalSeconds,
  });

  factory RankingEntry.fromJson(Map<String, dynamic> json) => RankingEntry(
        rank: json['rank'] as int,
        nickname: json['nickname'] as String,
        topLevel: json['topLevel'] as int,
        totalSeconds: json['totalSeconds'] as int,
      );

  final int rank;
  final String nickname;
  final int topLevel;
  final int totalSeconds;
}

/// The signed-up player's own standing and saved progress.
class PlayerProfile {
  const PlayerProfile({
    required this.nickname,
    required this.unlockedLevel,
    required this.bestSeconds,
    required this.topLevel,
    required this.totalSeconds,
    required this.rank,
  });

  factory PlayerProfile.fromJson(Map<String, dynamic> json) => PlayerProfile(
        nickname: json['nickname'] as String,
        unlockedLevel: json['unlockedLevel'] as int,
        bestSeconds: {
          for (final record in json['records'] as List<dynamic>)
            record['level'] as int: record['seconds'] as int,
        },
        topLevel: json['topLevel'] as int,
        totalSeconds: json['totalSeconds'] as int,
        rank: json['rank'] as int?,
      );

  final String nickname;
  final int unlockedLevel;
  final Map<int, int> bestSeconds;
  final int topLevel;
  final int totalSeconds;

  /// Null until the first level is cleared.
  final int? rank;
}

class RankingException implements Exception {
  const RankingException(this.code);

  /// `offline`, or an error code from the server.
  final String code;

  String get message => switch (code) {
        'offline' => '서버에 연결하지 못했습니다. 잠시 후 다시 시도해 주세요.',
        'invalid_nickname' => '닉네임은 2~12자의 글자, 숫자, 공백, - _ 만 쓸 수 있습니다.',
        'nickname_taken' => '이미 사용 중인 닉네임입니다. 다른 이름을 써 주세요.',
        'blocked_nickname' => '사용할 수 없는 닉네임입니다. 다른 이름을 써 주세요.',
        'unknown_code' => '복구 코드를 찾을 수 없습니다. 다시 확인해 주세요.',
        'too_many_players' => '지금 등록이 몰리고 있습니다. 잠시 후 다시 시도해 주세요.',
        _ => '문제가 생겼습니다. 잠시 후 다시 시도해 주세요.',
      };

  @override
  String toString() => 'RankingException($code)';
}

class RankingApi {
  RankingApi({http.Client? client, Uri? base})
      : _client = client ?? http.Client(),
        _base = base ?? (kIsWeb ? Uri.base : Uri.parse(_publishedSite));

  static const _publishedSite = 'https://magic-sort.apps.grok.bot/';
  static const _timeout = Duration(seconds: 10);

  final http.Client _client;
  final Uri _base;

  Future<List<RankingEntry>> fetchRanking() async {
    final json = await _send('GET', '/api/ranking');
    return [
      for (final player in json['players'] as List<dynamic>)
        RankingEntry.fromJson(player as Map<String, dynamic>),
    ];
  }

  /// Creates a player who owns [code], and returns the nickname as saved.
  /// Safe to repeat with the same arguments.
  Future<String> register({
    required String nickname,
    required String code,
  }) async {
    final json = await _send('POST', '/api/players', body: {
      'nickname': nickname,
      'code': code,
    });
    return json['nickname'] as String;
  }

  Future<PlayerProfile> fetchProfile(String code) async {
    return PlayerProfile.fromJson(await _send('GET', '/api/me', code: code));
  }

  Future<PlayerProfile> submit({
    required String code,
    required int unlockedLevel,
    required Map<int, int> bestSeconds,
  }) async {
    final json = await _send('POST', '/api/records', code: code, body: {
      'unlockedLevel': unlockedLevel,
      'records': [
        for (final entry in bestSeconds.entries)
          {'level': entry.key, 'seconds': entry.value},
      ],
    });
    return PlayerProfile.fromJson(json);
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    String? code,
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, _base.resolve(path));
    if (code != null) request.headers['x-player-code'] = code;
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final int status;
    final Object? json;
    try {
      final response = await http.Response.fromStream(
        await _client.send(request),
      ).timeout(_timeout);
      status = response.statusCode;
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw const RankingException('offline');
    }
    if (json is! Map<String, dynamic>) {
      throw const RankingException('server_error');
    }
    if (status != 200) {
      throw RankingException(json['error'] as String? ?? 'server_error');
    }
    return json;
  }
}
