import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'controllers/game_controller.dart';
import 'game/progress/progress_store.dart';
import 'ranking/ranking_controller.dart';
import 'ui/assets/character_art.dart';
import 'ui/assets/villain_art.dart';
import 'ui/screens/home_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets/portrait_app_frame.dart';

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

  final progress = ProgressStore();
  final controller = GameController(progressStore: progress);
  await controller.init();

  final ranking = RankingController(
    progress: progress,
    onProgressChanged: controller.reloadProgress,
  );
  await ranking.init();
  controller.onProgressSaved = ranking.syncInBackground;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: controller),
        ChangeNotifierProvider.value(value: ranking),
      ],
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
      builder: (context, child) {
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) {
            context.read<GameController>().noteUserGesture();
          },
          child: PortraitAppFrame(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const _CharacterArtBootstrap(child: HomeScreen()),
    );
  }
}

/// Precaches idle/smile PNGs under a [MaterialApp] context so the first
/// play frame is not a colored glow disc while [Image.asset] decodes.
class _CharacterArtBootstrap extends StatefulWidget {
  const _CharacterArtBootstrap({required this.child});

  final Widget child;

  @override
  State<_CharacterArtBootstrap> createState() => _CharacterArtBootstrapState();
}

class _CharacterArtBootstrapState extends State<_CharacterArtBootstrap> {
  bool _started = false;

  /// Survives release tree-shaking so bumping [CharacterArt.rasterArtRevision]
  /// (with new PNG bytes) moves main.dart.js / service-worker hashes.
  final int _artPackRevision = CharacterArt.rasterArtRevision;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final path in CharacterArt.allAssetPaths) {
      precacheImage(AssetImage(path), context);
    }
    for (final path in VillainArt.allAssetPaths) {
      precacheImage(AssetImage(path), context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: ValueKey('character-art-pack-$_artPackRevision'),
      child: widget.child,
    );
  }
}
