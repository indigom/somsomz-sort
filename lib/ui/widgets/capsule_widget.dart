import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/models/capsule.dart';
import '../assets/capsule_art.dart';
import '../theme.dart';
import 'character_widget.dart';

class CapsuleWidget extends StatelessWidget {
  const CapsuleWidget({
    super.key,
    required this.capsule,
    required this.selected,
    required this.onTap,
    this.width = 56,
    this.height = 180,
    this.characterSize,
    this.hideTopCharacter = false,
    this.activated = false,
    this.art = CapsuleArt.placeholder,
    this.opacity = 1,
  });

  final Capsule capsule;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double height;
  final double? characterSize;
  final bool hideTopCharacter;

  /// Completed capsule celebrating (glow + smiling faces). No checkmark.
  final bool activated;

  final CapsuleArt art;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final charSize = characterSize ?? (width * 0.62).clamp(18.0, 48.0);
    final padX = (width * 0.1).clamp(3.0, 6.0);
    final padTop = (height * 0.05).clamp(4.0, 10.0);
    final padBottom = (height * 0.04).clamp(4.0, 8.0);
    final topRadius = (width * 0.32).clamp(10.0, 18.0);
    final bottomRadius = (width * 0.5).clamp(14.0, 28.0);

    // Loaded capsules are empty slots (check mark removed — they fly away).
    if (capsule.loaded) {
      return SizedBox(width: width, height: height);
    }

    final showActivated = activated || capsule.isComplete;
    final asset = showActivated ? art.activatedAsset : art.idleAsset;

    Widget tube = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: width,
        height: height,
        padding: EdgeInsets.fromLTRB(padX, padTop, padX, padBottom),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(topRadius),
            bottom: Radius.circular(bottomRadius),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: showActivated
                ? [
                    art.activatedGlow.withValues(alpha: 0.45),
                    Colors.white.withValues(alpha: 0.08),
                  ]
                : [
                    Colors.white.withValues(alpha: selected ? 0.18 : 0.08),
                    Colors.white.withValues(alpha: 0.03),
                  ],
          ),
          border: Border.all(
            color: showActivated
                ? art.activatedBorder
                : selected
                    ? MagicSortTheme.accent
                    : Colors.white.withValues(alpha: 0.35),
            width: showActivated || selected ? 2.5 : 1.5,
          ),
          boxShadow: showActivated
              ? [
                  BoxShadow(
                    color: art.activatedGlow.withValues(alpha: 0.55),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ]
              : selected
                  ? [
                      BoxShadow(
                        color: MagicSortTheme.accent.withValues(alpha: 0.35),
                        blurRadius: 14,
                      ),
                    ]
                  : null,
        ),
        clipBehavior: Clip.hardEdge,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (asset != null)
              Positioned.fill(
                child: Image.asset(
                  asset,
                  fit: BoxFit.fill,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            LayoutBuilder(
              builder: (context, slotConstraints) {
                final slotH = slotConstraints.maxHeight / Capsule.capacity;
                final fittedChar = math.min(charSize, slotH * 0.85);
                final topIndex = capsule.characters.length - 1;
                return Column(
                  children: [
                    for (var i = Capsule.capacity - 1; i >= 0; i--)
                      Expanded(
                        child: Center(
                          child: i < capsule.characters.length &&
                                  !(hideTopCharacter && i == topIndex)
                              ? CharacterWidget(
                                  type: capsule.characters[i],
                                  size: fittedChar,
                                  lifted: selected && i == topIndex,
                                  smiling: showActivated,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );

    if (opacity < 1) {
      tube = Opacity(opacity: opacity, child: tube);
    }
    return tube;
  }
}
