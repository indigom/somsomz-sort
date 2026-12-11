import 'package:flutter/material.dart';

import '../../game/models/character_type.dart';
import '../assets/character_art.dart';
import '../theme.dart';

/// Placeholder character drawn with widgets (easy to swap for Image.asset).
class CharacterWidget extends StatelessWidget {
  const CharacterWidget({
    super.key,
    required this.type,
    this.size = 36,
    this.lifted = false,
    this.smiling = false,
    this.sticky = false,
    this.groupSelected = false,
  });

  final CharacterType type;
  final double size;
  final bool lifted;
  final bool smiling;

  /// Visually glued to the character above (same-type run).
  final bool sticky;

  /// Part of the selected top-run highlight.
  final bool groupSelected;

  @override
  Widget build(BuildContext context) {
    final art = CharacterArt.of(type);
    final glyph = smiling ? art.smileEmoji : art.emoji;
    final asset = smiling ? art.smileAssetPath : art.assetPath;

    Widget face;
    if (asset != null) {
      face = Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Text(
          glyph,
          style: TextStyle(fontSize: size * 0.48),
        ),
      );
    } else {
      face = Text(glyph, style: TextStyle(fontSize: size * 0.48));
    }

    final highlight = lifted || groupSelected;
    final child = Container(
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
            color: art.primary.withValues(
              alpha: smiling ? 0.65 : (highlight ? 0.7 : 0.45),
            ),
            blurRadius: smiling ? 14 : (highlight ? 14 : 6),
            offset: const Offset(0, 3),
          ),
          if (sticky)
            BoxShadow(
              color: art.primary.withValues(alpha: 0.55),
              blurRadius: 2,
              offset: Offset(0, -size * 0.12),
              spreadRadius: 1,
            ),
        ],
        border: Border.all(
          color: smiling
              ? Colors.white54
              : highlight
                  ? MagicSortTheme.accent
                  : Colors.white24,
          width: smiling || highlight ? 2.2 : 1.5,
        ),
      ),
      alignment: Alignment.center,
      child: face,
    );

    if (!smiling) {
      return AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(
          0,
          highlight ? -size * 0.18 : 0,
          0,
        ),
        child: child,
      );
    }

    return _SmileBounce(size: size, child: child);
  }
}

class _SmileBounce extends StatefulWidget {
  const _SmileBounce({required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  State<_SmileBounce> createState() => _SmileBounceState();
}

class _SmileBounceState extends State<_SmileBounce>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    // A few happy bounces during celebrate — finite so tests/settle can finish.
    _controller.forward().then((_) async {
      if (!mounted) return;
      await _controller.reverse();
      if (!mounted) return;
      await _controller.forward();
      if (!mounted) return;
      await _controller.reverse();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Transform.translate(
          offset: Offset(0, -widget.size * 0.08 * t),
          child: Transform.scale(
            scale: 1 + 0.06 * t,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
