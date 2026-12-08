import 'package:flutter/material.dart';

import '../../game/crane/crane_motion.dart';
import '../../game/models/capsule.dart';
import '../assets/capsule_art.dart';
import '../assets/crane_art.dart';
import 'capsule_widget.dart';

/// Drives one claw grab-and-drop — now used to haul a completed **capsule**
/// from the board into the rocket hatch.
class CraneOverlay extends StatefulWidget {
  const CraneOverlay({
    super.key,
    required this.sourceGrab,
    required this.targetGrab,
    required this.fieldSize,
    required this.capsule,
    required this.capsuleWidth,
    required this.capsuleHeight,
    required this.characterSize,
    required this.onGrabbed,
    required this.onRelease,
    required this.onCompleted,
    this.art = CraneArt.placeholder,
    this.dropShrink = true,
  });

  final Offset sourceGrab;
  final Offset targetGrab;

  /// Full playfield size (board + rocket) so the claw can travel off-board.
  final Size fieldSize;

  final Capsule capsule;
  final double capsuleWidth;
  final double capsuleHeight;
  final double characterSize;
  final VoidCallback onGrabbed;
  final VoidCallback onRelease;
  final VoidCallback onCompleted;
  final CraneArt art;

  /// When releasing at the hatch, shrink the capsule into the rocket.
  final bool dropShrink;

  @override
  State<CraneOverlay> createState() => _CraneOverlayState();
}

class _CraneOverlayState extends State<CraneOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CraneArt _scaledArt;
  bool _grabbed = false;
  bool _released = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    final scale = CraneArt.scaleForCapsuleWidth(widget.capsuleWidth);
    _scaledArt = widget.art.scaledBy(scale);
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
    final home = Offset(widget.fieldSize.width * 0.42, 0);
    final railY = 10.0;
    final retractedY = 28.0;
    final art = _scaledArt;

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
        final trolleyOrigin = Offset(
          pose.trolley.dx -
              art.trolleyLogicalSize.width * art.trolleyCableAttach.dx,
          pose.trolley.dy -
              art.trolleyLogicalSize.height * art.trolleyCableAttach.dy,
        );
        final trolleyCableWorld = pose.trolley;

        // Shrink capsule while the claw opens at the hatch.
        var cargoScale = 1.0;
        var cargoOpacity = 1.0;
        if (widget.dropShrink &&
            (pose.phase == CranePhase.openClaw ||
                pose.phase == CranePhase.retract ||
                pose.shouldHaveReleased)) {
          final local = pose.phase == CranePhase.openClaw
              ? pose.clawOpen
              : 1.0;
          cargoScale = (1.0 - 0.85 * local).clamp(0.08, 1.0);
          cargoOpacity = (1.0 - local).clamp(0.0, 1.0);
        }

        final cargoW = widget.capsuleWidth * cargoScale;
        final cargoH = widget.capsuleHeight * cargoScale;

        return IgnorePointer(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: CranePainter(
                    pose: pose,
                    boardSize: widget.fieldSize,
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
                    clawSpreadScale: CraneArt.scaleForCapsuleWidth(
                      widget.capsuleWidth,
                    ),
                  ),
                ),
              ),
              if (art.railAsset != null)
                Positioned(
                  left: 0,
                  top: railY - art.railLogicalSize.height / 2,
                  width: widget.fieldSize.width,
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
                      .clamp(0.0, widget.fieldSize.height),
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
              // Capsule cargo while the claw is carrying (and briefly shrinking).
              if (pose.carrying ||
                  (widget.dropShrink &&
                      pose.shouldHaveReleased &&
                      cargoOpacity > 0.02 &&
                      pose.phase != CranePhase.retract))
                Positioned(
                  left: pose.claw.dx - cargoW / 2,
                  top: pose.claw.dy - cargoH * 0.15,
                  width: cargoW,
                  height: cargoH,
                  child: Opacity(
                    opacity: cargoOpacity,
                    child: CapsuleWidget(
                      capsule: widget.capsule,
                      selected: false,
                      activated: true,
                      width: cargoW,
                      height: cargoH,
                      characterSize: widget.characterSize * cargoScale,
                      art: CapsuleArt.placeholder,
                      onTap: () {},
                    ),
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
    this.clawSpreadScale = 1,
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
  final double clawSpreadScale;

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
        Rect.fromCenter(
          center: t,
          width: 22 * clawSpreadScale.clamp(0.8, 1.5),
          height: 12 * clawSpreadScale.clamp(0.8, 1.5),
        ),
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
          ..strokeWidth = 2 * clawSpreadScale.clamp(0.8, 1.4),
      );
    }

    if (drawClaw) {
      final clawPaint = Paint()
        ..color = art.clawColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * clawSpreadScale.clamp(0.8, 1.6)
        ..strokeCap = StrokeCap.round;
      final open = pose.clawOpen;
      final spread = (6.0 + open * 10.0) * clawSpreadScale;
      final claw = pose.claw;
      final tip = 10.0 * clawSpreadScale;
      final path = Path()
        ..moveTo(claw.dx - spread, claw.dy + tip)
        ..quadraticBezierTo(claw.dx - 4, claw.dy + 2, claw.dx - 3, claw.dy - 2)
        ..moveTo(claw.dx + spread, claw.dy + tip)
        ..quadraticBezierTo(claw.dx + 4, claw.dy + 2, claw.dx + 3, claw.dy - 2);
      canvas.drawPath(path, clawPaint);
      canvas.drawCircle(
        claw,
        3.2 * clawSpreadScale.clamp(0.8, 1.5),
        Paint()..color = art.clawColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CranePainter oldDelegate) => true;
}
