import 'package:flutter/material.dart';

import '../../game/models/capsule.dart';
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
  });

  final Capsule capsule;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (capsule.loaded) {
      return SizedBox(
        width: width,
        height: height,
        child: Center(
          child: Icon(
            Icons.check_circle,
            color: MagicSortTheme.success.withValues(alpha: 0.7),
            size: 36,
          ),
        ),
      );
    }

    final slotH = (height - 24) / Capsule.capacity;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        height: height,
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(18),
            bottom: Radius.circular(28),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: selected ? 0.18 : 0.08),
              Colors.white.withValues(alpha: 0.03),
            ],
          ),
          border: Border.all(
            color: selected
                ? MagicSortTheme.accent
                : Colors.white.withValues(alpha: 0.35),
            width: selected ? 2.5 : 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: MagicSortTheme.accent.withValues(alpha: 0.35),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var i = Capsule.capacity - 1; i >= 0; i--)
              SizedBox(
                height: slotH,
                child: Center(
                  child: i < capsule.characters.length
                      ? CharacterWidget(
                          type: capsule.characters[i],
                          size: width * 0.62,
                          lifted: selected && i == capsule.characters.length - 1,
                        )
                      : const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
