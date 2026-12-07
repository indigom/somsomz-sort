import 'package:flutter/material.dart';

import '../../game/models/character_type.dart';
import '../assets/character_art.dart';

/// Placeholder character drawn with widgets (easy to swap for Image.asset).
class CharacterWidget extends StatelessWidget {
  const CharacterWidget({
    super.key,
    required this.type,
    this.size = 36,
    this.lifted = false,
  });

  final CharacterType type;
  final double size;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final art = CharacterArt.of(type);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, lifted ? -size * 0.22 : 0, 0),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [art.primary, art.secondary],
          center: const Alignment(-0.3, -0.4),
        ),
        boxShadow: [
          BoxShadow(
            color: art.primary.withValues(alpha: 0.45),
            blurRadius: lifted ? 12 : 6,
            offset: const Offset(0, 3),
          ),
        ],
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        art.emoji,
        style: TextStyle(fontSize: size * 0.48),
      ),
    );
  }
}
