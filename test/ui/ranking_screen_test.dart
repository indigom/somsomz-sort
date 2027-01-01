import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/ranking/ranking_controller.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/ranking_screen.dart';
import 'package:magic_sort/ui/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ranking/fake_ranking_server.dart';

void main() {
  late FakeRankingServer server;
  late ProgressStore progress;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ranking = RankingController(progress: progress, api: server.api);
    await ranking.init();
    final game = GameController(progressStore: progress, sfx: Sfx.silent());
    addTearDown(game.disposeController);
    await game.init();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: game),
          ChangeNotifierProvider.value(value: ranking),
        ],
        child: MaterialApp(
          theme: MagicSortTheme.dark,
          home: const RankingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakeRankingServer();
    progress = ProgressStore();
  });

  testWidgets('registers, shows the code once, then the rank', (tester) async {
    await progress.unlockThrough(3);
    await progress.mergeBestSeconds({1: 40, 2: 50});
    await open(tester);
    expect(find.textContaining('아직 등록된 기록이 없습니다'), findsOneWidget);

    await tester.tap(find.text('닉네임 등록'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'x');
    await tester.tap(find.text('등록'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2~12자의 글자'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '토끼');
    await tester.tap(find.text('등록'));
    await tester.pumpAndSettle();
    expect(find.text('복구 코드를 저장하세요'), findsOneWidget);
    expect(find.text(server.players.keys.single), findsOneWidget);

    await tester.tap(find.text('저장했어요'));
    await tester.pumpAndSettle();
    expect(find.text('1위'), findsOneWidget);
    expect(find.text('레벨 2 · 1:30'), findsOneWidget);
    expect(find.text('토끼 (나)'), findsOneWidget);
  });

  testWidgets('a taken nickname can be corrected', (tester) async {
    server.players['K7QF-29MX-TR4W'] = FakePlayer('고양이');
    await open(tester);
    await tester.tap(find.text('닉네임 등록'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '고양이');
    await tester.tap(find.text('등록'));
    await tester.pumpAndSettle();
    expect(find.textContaining('이미 사용 중인 닉네임'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '고양이2');
    await tester.tap(find.text('등록'));
    await tester.pumpAndSettle();
    expect(find.text('복구 코드를 저장하세요'), findsOneWidget);
  });

  testWidgets('restores with a code', (tester) async {
    server.players['K7QF-29MX-TR4W'] =
        FakePlayer('고양이', unlockedLevel: 9, best: {1: 30});
    await open(tester);
    await tester.tap(find.text('복구 코드로 기록 불러오기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'k7qf-29mx-tr4w');
    await tester.tap(find.text('불러오기'));
    await tester.pumpAndSettle();
    expect(find.text('고양이 (나)'), findsOneWidget);
    expect(await progress.loadMaxUnlocked(), 9);
  });

  testWidgets('offers a retry when the server is unreachable', (tester) async {
    server.offline = true;
    await open(tester);
    expect(find.textContaining('서버에 연결하지 못했습니다'), findsOneWidget);
    server.offline = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.textContaining('아직 등록된 기록이 없습니다'), findsOneWidget);
  });
}
