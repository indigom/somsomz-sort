import 'package:flutter/material.dart';

import '../../game/fx/character_jump.dart';
import '../../game/models/character_type.dart';
import 'character_widget.dart';

/// Short arc when a character pours between capsules (no crane).
class CharacterJumpOverlay extends StatefulWidget {
  const CharacterJumpOverlay({
    super.key,
    required this.type,
    required this.from,
    required this.to,
    required this.size,
    required this.onCompleted,
  });

  final CharacterType type;
  final Offset from;
  final Offset to;
  final double size;
  final VoidCallback onCompleted;

  @override
  State<CharacterJumpOverlay> createState() => _CharacterJumpOverlayState();
}

class _CharacterJumpOverlayState extends State<CharacterJumpOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: CharacterJumpTiming.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_done) {
          _done = true;
          widget.onCompleted();
        }
      });
    _controller.forward();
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
      builder: (context, _) {
        final pos = characterJumpOffset(
          t: _controller.value,
          fromX: widget.from.dx,
          fromY: widget.from.dy,
          toX: widget.to.dx,
          toY: widget.to.dy,
          lift: widget.size * 0.9,
        );
        return IgnorePointer(
          child: Stack(
            children: [
              Positioned(
                left: pos.dx - widget.size / 2,
                top: pos.dy - widget.size / 2,
                child: CharacterWidget(
                  type: widget.type,
                  size: widget.size,
                  lifted: true,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
