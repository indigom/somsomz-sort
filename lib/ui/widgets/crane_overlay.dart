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
    )
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);
    _controller.forward();
  }

  void _onTick() {
    if (!_grabbed && _controller.value >= CraneTimeline.grabHideProgress) {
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
    final art = widget.art;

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

        final clawAsset = art.clawAssetForOpen(pose.clawOpen);
        final clawOrigin = Offset(
          pose.claw.dx - art.clawLogicalSize.width * art.clawGrabPivot.dx,
          pose.claw.dy - art.clawLogicalSize.height * art.clawGrabPivot.dy,
        );
        final clawCableWorld = art.worldPointForPinnedPivot(
          pin: pose.claw,
          pinNormalized: art.clawGrabPivot,
          normalized: art.clawCableAttach,
          logicalSize: art.clawLogicalSize,
        );
        // pose.trolley is the cable attach on the gantry; pin the trolley
        // image so [trolleyCableAttach] sits on that point.
        final trolleyOrigin = Offset(
          pose.trolley.dx -
              art.trolleyLogicalSize.width * art.trolleyCableAttach.dx,
          pose.trolley.dy -
              art.trolleyLogicalSize.height * art.trolleyCableAttach.dy,
        );
        final trolleyCableWorld = pose.trolley;

        return IgnorePointer(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Vector fallback (and cable line when no cable asset).
              Positioned.fill(
                child: CustomPaint(
                  painter: CranePainter(
                    pose: pose,
                    boardSize: widget.boardSize,
                    art: art,
                    railY: railY,
                    cableFrom: trolleyCableWorld,
                    cableTo: art.clawAssetForOpen(pose.clawOpen) != null
                        ? clawCableWorld
                        : pose.claw,
                    drawRail: art.railAsset == null,
                    drawTrolley: art.trolleyAsset == null,
                    drawClaw: clawAsset == null,
                    drawCable: art.cableAsset == null,
                  ),
                ),
              ),
              if (art.railAsset != null)
                Positioned(
                  left: 0,
                  top: railY - art.railLogicalSize.height / 2,
                  width: widget.boardSize.width,
                  height: art.railLogicalSize.height,
                  child: Image.asset(
                    art.railAsset!,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
              if (art.trolleyAsset != null)
                Positioned(
                  left: trolleyOrigin.dx,
                  top: trolleyOrigin.dy,
                  width: art.trolleyLogicalSize.width,
                  height: art.trolleyLogicalSize.height,
                  child: Image.asset(
                    art.trolleyAsset!,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
              if (art.cableAsset != null)
                Positioned(
                  left: trolleyCableWorld.dx - art.cableLogicalWidth / 2,
                  top: trolleyCableWorld.dy,
                  width: art.cableLogicalWidth,
                  height: (clawCableWorld.dy - trolleyCableWorld.dy)
                      .clamp(0.0, widget.boardSize.height),
                  child: Image.asset(
                    art.cableAsset!,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
              if (clawAsset != null)
                Positioned(
                  left: clawOrigin.dx,
                  top: clawOrigin.dy,
                  width: art.clawLogicalSize.width,
                  height: art.clawLogicalSize.height,
                  child: Image.asset(
                    clawAsset,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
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

/// Placeholder gantry + claw. Raster parts are drawn as [Image] layers above
/// when [CraneArt] asset paths are set.
class CranePainter extends CustomPainter {
  CranePainter({
    required this.pose,
    required this.boardSize,
    required this.art,
    required this.railY,
    required this.cableFrom,
    required this.cableTo,
    this.drawRail = true,
    this.drawTrolley = true,
    this.drawClaw = true,
    this.drawCable = true,
  });

  final CranePose pose;
  final Size boardSize;
  final CraneArt art;
  final double railY;
  final Offset cableFrom;
  final Offset cableTo;
  final bool drawRail;
  final bool drawTrolley;
  final bool drawClaw;
  final bool drawCable;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawRail) {
      final railPaint = Paint()
        ..color = art.railColor.withValues(alpha: 0.9)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(8, railY),
        Offset(boardSize.width - 8, railY),
        railPaint,
      );
    }

    if (drawTrolley) {
      final t = pose.trolley;
      final trolley = RRect.fromRectAndRadius(
        Rect.fromCenter(center: t, width: 22, height: 12),
        const Radius.circular(3),
      );
      canvas.drawRRect(trolley, Paint()..color = art.trolleyColor);
      canvas.drawRRect(
        trolley,
        Paint()
          ..color = Colors.white24
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    if (drawCable) {
      canvas.drawLine(
        cableFrom,
        cableTo,
        Paint()
          ..color = art.cableColor
          ..strokeWidth = 2,
      );
    }

    if (drawClaw) {
      final clawPaint = Paint()
        ..color = art.clawColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      final open = pose.clawOpen;
      final spread = 6.0 + open * 10.0;
      final claw = pose.claw;
      final path = Path()
        ..moveTo(claw.dx - spread, claw.dy + 10)
        ..quadraticBezierTo(claw.dx - 4, claw.dy + 2, claw.dx - 3, claw.dy - 2)
        ..moveTo(claw.dx + spread, claw.dy + 10)
        ..quadraticBezierTo(claw.dx + 4, claw.dy + 2, claw.dx + 3, claw.dy - 2);
      canvas.drawPath(path, clawPaint);
      canvas.drawCircle(claw, 3.2, Paint()..color = art.clawColor);
    }
  }

  @override
  bool shouldRepaint(covariant CranePainter oldDelegate) => true;
}
