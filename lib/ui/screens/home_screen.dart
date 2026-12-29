import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/game_controller.dart';
import '../assets/title_art.dart';
import 'level_select_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  static const startButtonKey = Key('home-start-button');
  static const startIdleKey = Key('home-start-idle');
  static const startPressedKey = Key('home-start-pressed');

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
