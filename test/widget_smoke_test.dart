import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/controllers/game_controller.dart';
import 'package:magic_sort/game/progress/progress_store.dart';
import 'package:magic_sort/main.dart';
import 'package:magic_sort/ui/audio/sfx.dart';
import 'package:magic_sort/ui/screens/home_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home screen shows the title start screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = GameController(
      progressStore: ProgressStore(),
      sfx: Sfx.silent(),
    );
    await controller.init();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: const MagicSortApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(HomeScreen.startButtonKey), findsOneWidget);
    expect(find.byKey(HomeScreen.startIdleKey), findsOneWidget);
    expect(find.text('시작하기'), findsNothing);
    expect(find.text('랭킹'), findsNothing);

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
}
