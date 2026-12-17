import 'package:flutter/material.dart';

import '../../game/crane/crane_motion.dart';
import '../../game/models/capsule.dart';
import '../assets/capsule_art.dart';
import '../assets/crane_art.dart';
import 'capsule_widget.dart';

/// Always-on gantry crane. When [haul] is null the claw rests at home; when
/// set it plays one grab → hover above rocket → drop → return-to-home cycle.
class CraneOverlay extends StatefulWidget {
  const CraneOverlay({
    super.key,
    required this.fieldSize,
    required this.capsuleWidth,
    this.haul,
    this.haulKey,
    this.art = CraneArt.placeholder,
  });

  /// Full playfield size (board + rocket).
  final Size fieldSize;

  /// Used to scale claw tongs for the current board metrics.
  final double capsuleWidth;

  /// Active haul job, or null for idle park.
  final CraneHaulJob? haul;

  /// Stable identity for [haul]. Parent rebuilds often allocate a new
  /// [CraneHaulJob]; only change this when a new haul should start.
  final Object? haulKey;

  final CraneArt art;

  @override
  State<CraneOverlay> createState() => _CraneOverlayState();
}

/// One capsule haul from board lift point; drops from above the rocket hatch.
class CraneHaulJob {
  const CraneHaulJob({
    required this.sourceGrab,
    required this.targetGrab,
    required this.capsule,
    required this.capsuleWidth,
    required this.capsuleHeight,
    required this.characterSize,
    required this.onGrabbed,
    required this.onRelease,
    required this.onCompleted,
  });

  final Offset sourceGrab;

  /// Hatch / mid-body absorb point the free-falling capsule aims for.
  final Offset targetGrab;
  final Capsule capsule;
  final double capsuleWidth;
  final double capsuleHeight;
  final double characterSize;
  final VoidCallback onGrabbed;
  final VoidCallback onRelease;
  final VoidCallback onCompleted;
}

class _CraneOverlayState extends State<CraneOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late CraneArt _scaledArt;
  CraneHaulJob? _activeHaul;
  bool _grabbed = false;
  bool _released = false;
  bool _completed = false;

  Offset get _home => Offset(widget.fieldSize.width * 0.42, 0);
  // Rail stays high; idle/retracted claw parks 16px lower so the cable hangs
  // longer at rest. Overlap with undo/restart chips is OK for now.
  static const double _railY = -36.0;
  static const double _retractedY = -2.0;

  @override
  void initState() {
    super.initState();
    _scaledArt = widget.art.scaledBy(
      CraneArt.scaleForCapsuleWidth(
        widget.capsuleWidth,
        baseClawWidth: widget.art.clawLogicalSize.width,
      ),
    );
    _controller = AnimationController(
      vsync: this,
      duration: CraneTimeline.total,
    )
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);
    _syncHaul(widget.haul);
  }

  @override
  void didUpdateWidget(covariant CraneOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.capsuleWidth != widget.capsuleWidth ||
        oldWidget.art != widget.art) {
      _scaledArt = widget.art.scaledBy(
        CraneArt.scaleForCapsuleWidth(
          widget.capsuleWidth,
          baseClawWidth: widget.art.clawLogicalSize.width,
        ),
      );
    }
    // Restart only when the haul *identity* changes — not when the parent
    // rebuilds with a freshly allocated [CraneHaulJob] for the same FX.
    if (oldWidget.haulKey != widget.haulKey) {
      _syncHaul(widget.haul);
    } else if (widget.haul != null && _activeHaul != null) {
      // Freeze source grab from first frame; refresh hatch + callbacks.
      final frozen = _activeHaul!;
      final next = widget.haul!;
      _activeHaul = CraneHaulJob(
        sourceGrab: frozen.sourceGrab,
        targetGrab: next.targetGrab,
        capsule: frozen.capsule,
        capsuleWidth: frozen.capsuleWidth,
        capsuleHeight: frozen.capsuleHeight,
        characterSize: frozen.characterSize,
        onGrabbed: next.onGrabbed,
        onRelease: next.onRelease,
        onCompleted: next.onCompleted,
      );
    } else if (widget.haul == null) {
      _activeHaul = null;
    }
  }

  void _syncHaul(CraneHaulJob? haul) {
    _activeHaul = haul;
    _grabbed = false;
    _released = false;
    _completed = false;
    _controller.stop();
    _controller.reset();
    if (haul != null) {
      _controller.duration = CraneTimeline.total;
      _controller.forward();
    } else {
      // Idle: stay at end pose (home / retracted).
      _controller.value = 1.0;
    }
  }

  void _onTick() {
    final haul = _activeHaul;
    if (haul == null) return;
    if (!_grabbed && _controller.value >= CraneTimeline.grabHideProgress) {
      _grabbed = true;
      haul.onGrabbed();
    }
    if (!_released &&
        _controller.value >= CraneTimeline.releaseCommitProgress) {
      _released = true;
      haul.onRelease();
    }
  }

  void _onStatus(AnimationStatus status) {
    final haul = _activeHaul;
    if (haul == null) return;
    if (status == AnimationStatus.completed && !_completed) {
      _completed = true;
      haul.onCompleted();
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
    final art = _scaledArt;
    final haul = _activeHaul;
    final source = haul?.sourceGrab ?? Offset(_home.dx, _retractedY);
    final target = haul?.targetGrab ?? Offset(_home.dx, _retractedY);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final pose = sampleCranePose(
          t: haul == null ? 1.0 : _controller.value,
          sourceGrab: source,
          targetGrab: target,
          home: _home,
          railY: _railY,
          retractedClawY: _retractedY,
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

        final cargoScale = pose.cargoScale;
        final cargoOpacity = pose.cargoOpacity;
        final cargoW = (haul?.capsuleWidth ?? widget.capsuleWidth) * cargoScale;
        final cargoH =
            (haul?.capsuleHeight ?? widget.capsuleWidth * 3) * cargoScale;

        // Stack paints first→last = back→front. Rail must be rearmost so the
        // vector trolley/cable (CustomPaint) and claw/cargo sit in front of it.
        // Before: CustomPaint then rail image → rail covered the trolley.
        return IgnorePointer(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (art.railAsset != null)
                Positioned(
                  key: const ValueKey('crane-rail'),
                  left: 0,
                  top: _railY - art.railLogicalSize.height / 2,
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
              Positioned.fill(
                key: const ValueKey('crane-vector-paint'),
                child: CustomPaint(
                  painter: CranePainter(
                    pose: pose,
                    boardSize: widget.fieldSize,
                    art: art,
                    railY: _railY,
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
                      baseClawWidth: widget.art.clawLogicalSize.width,
                    ),
                  ),
                ),
              ),
              if (art.trolleyAsset != null)
                Positioned(
                  key: const ValueKey('crane-trolley'),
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
                  key: const ValueKey('crane-cable'),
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
              // Claw first, then cargo — closed tongs previously painted over
              // the whole tube and hid surprise faces for the entire transit.
              if (clawAsset != null)
                Positioned(
                  key: const ValueKey('crane-claw'),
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
              if (haul != null && pose.showCargo)
                Positioned(
                  key: const ValueKey('crane-cargo'),
                  left: pose.cargo.dx - cargoW / 2,
                  // Claw body (grab pivot) sits ~10px above the capsule rim.
                  top: pose.cargo.dy + 13,
                  width: cargoW,
                  height: cargoH,
                  child: Opacity(
                    opacity: cargoOpacity,
                    child: CapsuleWidget(
                      key: const ValueKey('crane-cargo-capsule'),
                      capsule: haul.capsule,
                      selected: false,
                      // Cargo must not stay on celebrate/smile — complete
                      // snapshots would otherwise keep activated faces.
                      activated: false,
                      // Haul transit: keep shocked faces (same as selection).
                      surprised: true,
                      width: cargoW,
                      height: cargoH,
                      characterSize: haul.characterSize * cargoScale,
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

/// Placeholder gantry + claw. Raster parts are [Image] layers in [CraneOverlay]
/// (rail rearmost, then this painter for missing vectors, then trolley / cable /
/// cargo / claw). Paint order here is also rail → trolley → cable → claw.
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
