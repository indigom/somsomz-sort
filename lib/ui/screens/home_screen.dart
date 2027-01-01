import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/game_controller.dart';
import '../assets/title_art.dart';
import '../theme.dart';
import '../widgets/sound_toggle_button.dart';
import 'level_select_screen.dart';
import 'ranking_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const startButtonKey = Key('home-start-button');
  static const startIdleKey = Key('home-start-idle');
  static const startPressedKey = Key('home-start-pressed');
  static const rankingButtonKey = Key('home-ranking-button');

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  void _openLevelSelect() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LevelSelectScreen()),
    );
  }

  void _openRanking() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RankingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = context.watch<GameController>().isReady;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0xFF1A0B3A)),
          Positioned.fill(
            child: Image.asset(
              TitleArt.background,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
            ),
          ),
          // Top corners: sound stays available before a level starts.
          // Ranking stays clear of the centered logo and the START button.
          Align(
            alignment: Alignment.topLeft,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(4, 4, 12, 0),
              child: const SoundToggleButton(),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: _RankingButton(
                enabled: ready,
                onPressed: _openRanking,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _StartButton(
                  pressed: _pressed,
                  enabled: ready,
                  onPressedChanged: _setPressed,
                  onReleased: _openLevelSelect,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RankingButton extends StatelessWidget {
  const _RankingButton({
    required this.enabled,
    required this.onPressed,
  });

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: '랭킹',
      child: Material(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: HomeScreen.rankingButtonKey,
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.emoji_events_outlined,
                  size: 16,
                  color: MagicSortTheme.starlight.withValues(
                    alpha: enabled ? 1 : 0.45,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '랭킹',
                  style: TextStyle(
                    color: MagicSortTheme.starlight.withValues(
                      alpha: enabled ? 1 : 0.45,
                    ),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StartButton extends StatelessWidget {
  const _StartButton({
    required this.pressed,
    required this.enabled,
    required this.onPressedChanged,
    required this.onReleased,
  });

  final bool pressed;
  final bool enabled;
  final ValueChanged<bool> onPressedChanged;
  final VoidCallback onReleased;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Keep the pill readable on a narrow phone without covering the rocket.
    final width = (screenWidth * 0.72).clamp(220.0, 300.0);

    return Semantics(
      button: true,
      enabled: enabled,
      label: 'START',
      child: GestureDetector(
        key: HomeScreen.startButtonKey,
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => onPressedChanged(true) : null,
        onTapCancel: enabled ? () => onPressedChanged(false) : null,
        onTapUp: enabled ? (_) => onPressedChanged(false) : null,
        onTap: enabled ? onReleased : null,
        child: SizedBox(
          width: width,
          height: width / TitleArt.startAspectRatio,
          child: Image.asset(
            pressed ? TitleArt.startPressed : TitleArt.startIdle,
            key: pressed ? HomeScreen.startPressedKey : HomeScreen.startIdleKey,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}
