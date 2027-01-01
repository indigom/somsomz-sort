import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../controllers/game_controller.dart';
import '../theme.dart';

/// Shared mute control. Uses [GameController.toggleSound] so the setting
/// stays saved and BGM/SFX stay in sync on every screen.
class SoundToggleButton extends StatelessWidget {
  const SoundToggleButton({super.key});

  static const buttonKey = Key('sound-toggle-button');

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<GameController>();
    final enabled = controller.soundEnabled;
    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: const CircleBorder(),
      child: IconButton(
        key: buttonKey,
        tooltip: enabled ? '소리 끄기' : '소리 켜기',
        onPressed: controller.toggleSound,
        icon: Icon(
          enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
          color: MagicSortTheme.starlight,
        ),
      ),
    );
  }
}
