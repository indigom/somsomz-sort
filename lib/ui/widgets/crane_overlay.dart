import 'package:flutter/material.dart';

import '../../game/crane/crane_motion.dart';
import '../../game/models/character_type.dart';
import '../assets/crane_art.dart';
import 'character_widget.dart';

/// Drives one claw grab-and-drop over the capsule board.
class CraneOverlay extends StatefulWidget {
  const CraneOverlay({
    super.key,
    required this.sourceGrab,
    required this.targetGrab,
    required this.boardSize,
    required this.cargoType,
    required this.characterSize,
    required this.onGrabbed,
    required this.onRelease,
    required this.onCompleted,
    this.art = CraneArt.placeholder,
  });

  final Offset sourceGrab;
  final Offset targetGrab;
  final Size boardSize;
  final CharacterType cargoType;
  final double characterSize;
  final VoidCallback onGrabbed;
  final VoidCallback onRelease;
  final VoidCallback onCompleted;
  final CraneArt art;

  @override
  State<CraneOverlay> createState() => _CraneOverlayState();
}

class _CraneOverlayState extends State<CraneOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _grabbed = false;
  bool _released = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: CraneTimeline.total,
    )..addListener(_onTick)..addStatusListener(_onStatus);
    _controller.forward();
  }

  void _onTick() {
    if (!_grabbed &&
        _controller.value >= CraneTimeline.grabHideProgress) {
      _grabbed = true;
      widget.onGrabbed();
    }
    if (!_released &&
        _controller.value >= CraneTimeline.releaseCommitProgress) {
      _released = true;
      widget.onRelease();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_completed) {
      _completed = true;
      widget.onCompleted();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTick)
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = Offset(widget.boardSize.width * 0.5, 0);
    final railY = 10.0;
    final retractedY = 28.0;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final pose = sampleCranePose(
          t: _controller.value,
          sourceGrab: widget.sourceGrab,
          targetGrab: widget.targetGrab,
          home: home,
          railY: railY,
          retractedClawY: retractedY,
        );

        return IgnorePointer(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: CranePainter(
                    pose: pose,
                    boardSize: widget.boardSize,
                    art: widget.art,
                    railY: railY,
                  ),
                ),
              ),
              // Stop drawing cargo once game state owns it at the target.
              if (pose.carrying && !_released)
                Positioned(
                  left: pose.claw.dx - widget.characterSize / 2,
                  top: pose.claw.dy - widget.characterSize / 2,
                  child: CharacterWidget(
                    type: widget.cargoType,
                    size: widget.characterSize,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Placeholder gantry + claw. Swap art via [CraneArt] asset paths later.
class CranePainter extends CustomPainter {
  CranePainter({
    required this.pose,
    required this.boardSize,
    required this.art,
    required this.railY,
  });

  final CranePose pose;
  final Size boardSize;
  final CraneArt art;
  final double railY;

  @override
  void paint(Canvas canvas, Size size) {
    final railPaint = Paint()
      ..color = art.railColor.withValues(alpha: 0.9)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final cablePaint = Paint()
      ..color = art.cableColor
      ..strokeWidth = 2;
    final trolleyPaint = Paint()..color = art.trolleyColor;
    final clawPaint = Paint()
      ..color = art.clawColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    // Horizontal gantry rail across the board.
    canvas.drawLine(
      Offset(8, railY),
      Offset(boardSize.width - 8, railY),
      railPaint,
    );

    // Trolley carriage.
    final t = pose.trolley;
    final trolley = RRect.fromRectAndRadius(
      Rect.fromCenter(center: t, width: 22, height: 12),
      const Radius.circular(3),
    );
    canvas.drawRRect(trolley, trolleyPaint);
    canvas.drawRRect(
      trolley,
      Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // Cable down to claw.
    canvas.drawLine(t, pose.claw, cablePaint);

    // Claw tongs — open amount fans the arms.
    final open = pose.clawOpen;
    final spread = 6.0 + open * 10.0;
    final claw = pose.claw;
    final path = Path()
      ..moveTo(claw.dx - spread, claw.dy + 10)
      ..quadraticBezierTo(claw.dx - 4, claw.dy + 2, claw.dx - 3, claw.dy - 2)
      ..moveTo(claw.dx + spread, claw.dy + 10)
      ..quadraticBezierTo(claw.dx + 4, claw.dy + 2, claw.dx + 3, claw.dy - 2);
    canvas.drawPath(path, clawPaint);

    // Pivot nub.
    canvas.drawCircle(claw, 3.2, Paint()..color = art.clawColor);
  }

  @override
  bool shouldRepaint(covariant CranePainter oldDelegate) => true;
}
