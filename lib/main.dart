import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'controllers/game_controller.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  final controller = GameController();
  await controller.init();

  runApp(
    ChangeNotifierProvider.value(
      value: controller,
      child: const MagicSortApp(),
    ),
  );
}

class MagicSortApp extends StatelessWidget {
  const MagicSortApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Magic Sort',
      debugShowCheckedModeBanner: false,
      theme: MagicSortTheme.dark,
      home: const HomeScreen(),
    );
  }
}
