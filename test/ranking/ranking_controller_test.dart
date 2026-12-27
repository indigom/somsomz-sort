import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/models/game_state.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ranking/format_clear_time.dart';
import 'package:magic_sort/ranking/ranking_api.dart';
import 'package:magic_sort/ranking/ranking_controller.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ranking_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeRankingServer server;
  late ProgressStore progress;
  late RankingController ranking;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakeRankingServer();
    progress = ProgressStore();
    ranking = RankingController(progress: progress, api: server.api);
    await ranking.init();
  });

  test('registering uploads what was cleared before', () async {
    await progress.unlockThrough(3);
    await progress.mergeBestSeconds({1: 40, 2: 50});

    final code = await ranking.register('토끼');
    await ranking.sync();

    expect(server.players[code]!.best, {1: 40, 2: 50});
    expect(server.players[code]!.unlockedLevel, 3);
    expect(ranking.profile!.rank, 1);
  });

  test('retrying after a lost answer keeps the nickname', () async {
    server.dropNextAnswer = true;
    await expectLater(
      ranking.register('토끼'),
      throwsA(isA<RankingException>()),
    );
    expect(ranking.isRegistered, isFalse);

    final code = await ranking.register('토끼');
    expect(server.players.keys, [code]);
    expect(code, matches(r'^[2-9A-HJKMNP-TV-Z]{4}(-[2-9A-HJKMNP-TV-Z]{4}){2}$'));
  });

  test('the player survives an app restart', () async {
    final code = await ranking.register('토끼');
    final reopened = RankingController(progress: progress, api: server.api);
    await reopened.init();
    expect(reopened.recoveryCode, code);
    expect(reopened.nickname, '토끼');
  });

  test('an unregistered player never calls the server on clear', () async {
    await ranking.sync();
    expect(server.requests, 0);
  });

  test('records made offline go out with the next sync', () async {
    final code = await ranking.register('토끼');
    await ranking.sync();
    server.offline = true;
    await progress.mergeBestSeconds({1: 33});
    ranking.syncInBackground();
    await pumpEventQueue();
    expect(server.players[code]!.best, isEmpty);

    server.offline = false;
    await ranking.sync();
    expect(server.players[code]!.best, {1: 33});
  });

  test('a clear during an upload is sent afterwards', () async {
    final code = await ranking.register('토끼');
    await ranking.sync();
    final gate = Completer<void>();
    server.onSubmit = () => gate.future;
    final first = ranking.sync();
    await pumpEventQueue();
    await progress.mergeBestSeconds({2: 44});
    ranking.syncInBackground();
    server.onSubmit = null;
    gate.complete();
    await first;
    expect(server.players[code]!.best, {2: 44});
  });

  test('restoring on a new device merges its own records', () async {
    server.players['K7QF-29MX-TR4W'] =
        FakePlayer('고양이', unlockedLevel: 9, best: {1: 30, 2: 60});
    await progress.mergeBestSeconds({1: 45, 2: 50});

    await ranking.restore('K7QF-29MX-TR4W');
    await ranking.sync();

    expect(ranking.nickname, '고양이');
    expect(await progress.loadMaxUnlocked(), 9);
    expect(await progress.loadBestSeconds(), {1: 30, 2: 50});
    expect(server.players['K7QF-29MX-TR4W']!.best, {1: 30, 2: 50});
  });

  test('switching players never mixes their records', () async {
    server.players['K7QF-29MX-TR4W'] =
        FakePlayer('고양이', unlockedLevel: 4, best: {1: 80});
    await progress.unlockThrough(20);
    await progress.mergeBestSeconds({1: 20});
    final mine = await ranking.register('토끼');
    await ranking.sync();

    // An upload for the old player is still running during the switch.
    final gate = Completer<void>();
    server.onSubmit = () => gate.future;
    ranking.syncInBackground();
    await pumpEventQueue();
    final restoring = ranking.restore('K7QF-29MX-TR4W');
    await pumpEventQueue();
    server.onSubmit = null;
    gate.complete();
    await restoring;
    await ranking.sync();

    expect(await progress.loadMaxUnlocked(), 4);
    expect(await progress.loadBestSeconds(), {1: 80});
    expect(server.players['K7QF-29MX-TR4W']!.best, {1: 80});
    expect(server.players[mine]!.best, {1: 20});
  });

  test('a wrong code changes nothing', () async {
    await progress.mergeBestSeconds({1: 45});
    await expectLater(
      ranking.restore('WRNG-WRNG-WRNG'),
      throwsA(isA<RankingException>()
          .having((e) => e.code, 'code', 'unknown_code')),
    );
    expect(ranking.isRegistered, isFalse);
    expect(await progress.loadBestSeconds(), {1: 45});
  });

  test('clearing a level saves its time and announces it', () async {
    final game = GameController(progressStore: progress, sfx: Sfx.silent());
    addTearDown(game.disposeController);
    await game.init();
    var saved = 0;
    game.onProgressSaved = () => saved++;
    game.debugLoadState(
      const GameState(
        level: 7,
        capsules: [],
        timerSecondsRemaining: 40,
        timerSecondsTotal: 100,
        loadedCount: 1,
        targetLoadCount: 1,
        undoAvailable: false,
        outcome: LevelOutcome.won,
      ),
    );
    await game.onLevelCleared();
    expect(await progress.loadBestSeconds(), {7: 60});
    expect(await progress.loadMaxUnlocked(), 8);
    expect(saved, 1);
  });

  test('formats times', () {
    expect(formatClearTime(5), '0:05');
    expect(formatClearTime(723), '12:03');
    expect(formatClearTime(3723), '1:02:03');
  });
}
