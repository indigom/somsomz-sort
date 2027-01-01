import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/main.dart';
import 'package:magic_sort/ranking/ranking_controller.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/home_screen.dart';
import 'package:magic_sort/ui/screens/ranking_screen.dart';
import 'package:magic_sort/ui/widgets/sound_toggle_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home screen shows the title start screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final progress = ProgressStore();
    final controller = GameController(
      progressStore: progress,
      sfx: Sfx.silent(),
    );
    await controller.init();
    final ranking = RankingController(progress: progress);
    await ranking.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider.value(value: ranking),
        ],
        child: const MagicSortApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(HomeScreen.startButtonKey), findsOneWidget);
    expect(find.byKey(HomeScreen.startIdleKey), findsOneWidget);
    expect(find.byKey(HomeScreen.rankingButtonKey), findsOneWidget);
    expect(find.byKey(SoundToggleButton.buttonKey), findsOneWidget);
    expect(find.byTooltip('소리 끄기'), findsOneWidget);
    expect(find.text('시작하기'), findsNothing);
    expect(find.text('랭킹'), findsOneWidget);

    await tester.tap(find.byKey(SoundToggleButton.buttonKey));
    await tester.pumpAndSettle();
    expect(controller.soundEnabled, isFalse);
    expect(find.byTooltip('소리 켜기'), findsOneWidget);

    final rankingRect = tester.getRect(find.byKey(HomeScreen.rankingButtonKey));
    final startRect = tester.getRect(find.byKey(HomeScreen.startButtonKey));
    final screen = tester.getSize(find.byType(HomeScreen));
    expect(rankingRect.center.dx, greaterThan(screen.width / 2));
    expect(rankingRect.bottom, lessThan(startRect.top));
    expect(rankingRect.overlaps(startRect), isFalse);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(HomeScreen.startButtonKey)),
    );
    await tester.pump();
    expect(find.byKey(HomeScreen.startPressedKey), findsOneWidget);
    expect(find.byKey(HomeScreen.startIdleKey), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('레벨 선택'), findsOneWidget);
  });

  testWidgets('title ranking button opens the ranking screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final progress = ProgressStore();
    final controller = GameController(
      progressStore: progress,
      sfx: Sfx.silent(),
    );
    await controller.init();
    final ranking = RankingController(progress: progress);
    await ranking.init();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: controller),
          ChangeNotifierProvider.value(value: ranking),
        ],
        child: const MagicSortApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(HomeScreen.rankingButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(RankingScreen), findsOneWidget);
  });
}
