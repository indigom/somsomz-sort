import 'package:flutter/material.dart';

import '../../game/fx/character_jump.dart';
import '../../game/models/character_type.dart';
import 'character_widget.dart';

/// Short arc when one or more same-type characters pour between capsules.
class CharacterJumpOverlay extends StatefulWidget {
  const CharacterJumpOverlay({
    super.key,
    required this.type,
    required this.count,
    required this.from,
    required this.to,
    required this.size,
    required this.slotSpacing,
    required this.onCompleted,
  });

  final CharacterType type;
  final int count;
  final Offset from;
  final Offset to;
  final double size;

  /// Vertical spacing between stacked jumpers (board slot height).
  final double slotSpacing;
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
      duration: CharacterJumpTiming.durationForCount(widget.count),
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
    final n = widget.count.clamp(1, 4);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // Stagger: lower characters in the stack lag slightly behind the top.
        final staggerFrac = CharacterJumpTiming.stagger.inMilliseconds /
            CharacterJumpTiming.durationForCount(n).inMilliseconds;

        return IgnorePointer(
          child: Stack(
            children: [
              for (var i = 0; i < n; i++)
                Builder(
                  builder: (_) {
                    // i=0 is the top of the moving stack.
                    final localT = ((_controller.value - i * staggerFrac * 0.35)
                            .clamp(0.0, 1.0))
                        .toDouble();
                    final fromY = widget.from.dy + i * widget.slotSpacing * 0.55;
                    final toY = widget.to.dy + i * widget.slotSpacing * 0.55;
                    final pos = characterJumpOffset(
                      t: localT,
                      fromX: widget.from.dx,
                      fromY: fromY,
                      toX: widget.to.dx,
                      toY: toY,
                      lift: widget.size * 0.9,
                    );
                    return Positioned(
                      left: pos.dx - widget.size / 2,
                      top: pos.dy - widget.size / 2,
                      child: CharacterWidget(
                        type: widget.type,
                        size: widget.size,
                        lifted: true,
                        sticky: i < n - 1,
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}
