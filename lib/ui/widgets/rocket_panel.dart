import 'package:flutter/material.dart';

import '../../game/layout/playfield_layout.dart';
import '../../game/villains/villain_roster.dart';
import '../assets/rocket_art.dart';
import '../assets/villain_art.dart';
import '../theme.dart';

/// Rocket on the right + villains approaching as [villainProgress] → 1.
class RocketPanel extends StatelessWidget {
  const RocketPanel({
    super.key,
    required this.level,
    required this.loadedCount,
    required this.targetCount,
    required this.villainProgress,
    required this.launching,
    this.width = 120,
    this.art = RocketArt.bundled,
  });

  /// Current level — selects the villain roster via [villainsForLevel].
  final int level;
  final int loadedCount;
  final int targetCount;
  final double villainProgress;
  final bool launching;
  final double width;
  final RocketArt art;

  /// World-local hatch offset inside this panel (for fly-to-rocket FX).
  static Offset hatchLocalOffset({
    required double panelWidth,
    required double panelHeight,
    RocketArt art = RocketArt.bundled,
  }) {
    final face = computeRocketFaceSize(
      panelWidth: panelWidth,
      panelHeight: panelHeight,
      aspectWH: art.canvasAspect,
    );
    // Rocket sits bottom-center; absorb point near mid-body of the face art.
    final faceLeft = (panelWidth - face.width) / 2;
    final faceTop = panelHeight - face.height - 4;
    return Offset(
      faceLeft + face.width * art.hatchPivot.dx,
      faceTop + face.height * art.hatchPivot.dy,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scale = (width / 120).clamp(0.85, 1.2);

    return SizedBox(
      width: width,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white38),
            ),
            child: Text(
              '$loadedCount / $targetCount',
              style: TextStyle(
                color: MagicSortTheme.starlight,
                fontWeight: FontWeight.w700,
                fontSize: (14 * scale).clamp(12.0, 16.0),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final h = constraints.maxHeight;
                final face = computeRocketFaceSize(
                  panelWidth: width,
                  panelHeight: h,
                  aspectWH: art.canvasAspect,
                );
                final villainY =
                    villainProgress.clamp(0.0, 1.0) * (h - face.height - 8);
                // Approach lane = rocket column center (same as face).
                final approachLaneX = width * 0.5;
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Positioned(
                      left: approachLaneX - 1.5,
                      top: 0,
                      bottom: face.height * 0.55,
                      child: Container(
                        width: 3,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              MagicSortTheme.danger.withValues(alpha: 0.15),
                              MagicSortTheme.danger.withValues(alpha: 0.55),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Center the pack on the rocket lane. A left-pinned
                    // Positioned (old width*0.18) shoved multi-villain packs
                    // too far left of the column.
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                      top: villainY,
                      left: 0,
                      right: 0,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: _VillainPack(
                          scale: scale * villainDisplayScale,
                          villains: villainsForLevel(level),
                          // Keep stepping while still approaching; freeze at end.
                          walking: villainProgress < 0.999,
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: _ExitingRocket(
                        launching: launching,
                        panelHeight: h,
                        rocketHeight: face.height,
                        child: _FrontRocket(
                          width: face.width,
                          height: face.height,
                          art: art,
                          showFlame: launching,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One-shot fly-off: rises past the panel top and stays gone.
///
/// Does not reverse when [launching] stays true (or while held off-screen).
/// When [launching] flips false (next level / replay), snaps back to the pad
/// with no downward return flight.
class _ExitingRocket extends StatefulWidget {
  const _ExitingRocket({
    required this.launching,
    required this.panelHeight,
    required this.rocketHeight,
    required this.child,
  });

  final bool launching;
  final double panelHeight;
  final double rocketHeight;
  final Widget child;

  @override
  State<_ExitingRocket> createState() => _ExitingRocketState();
}

class _ExitingRocketState extends State<_ExitingRocket>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.launching) {
      _flight.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _ExitingRocket oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.launching) {
      if (_flight.isDismissed ||
          (_flight.status == AnimationStatus.dismissed)) {
        _flight.forward();
      } else if (!_flight.isAnimating && !_flight.isCompleted) {
        _flight.forward();
      }
      // If already completed / forwarding, keep climbing or stay off-screen.
    } else if (!widget.launching && _flight.value != 0) {
      // Next level: appear on the pad immediately (no reverse slide).
      _flight.value = 0;
    }
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Travel far enough that the whole face clears the panel top.
    final travel = widget.panelHeight + widget.rocketHeight + 24;
    return AnimatedBuilder(
      animation: _flight,
      builder: (context, child) {
        final t = Curves.easeIn.transform(_flight.value);
        return Transform.translate(
          offset: Offset(0, -travel * t),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _FrontRocket extends StatefulWidget {
  const _FrontRocket({
    required this.width,
    required this.height,
    required this.art,
    required this.showFlame,
  });

  final double width;
  final double height;
  final RocketArt art;
  final bool showFlame;

  @override
  State<_FrontRocket> createState() => _FrontRocketState();
}

class _FrontRocketState extends State<_FrontRocket>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flicker = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  @override
  void initState() {
    super.initState();
    if (widget.showFlame) {
      _flicker.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _FrontRocket oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showFlame && !_flicker.isAnimating) {
      _flicker.repeat(reverse: true);
    } else if (!widget.showFlame && _flicker.isAnimating) {
      _flicker
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _flicker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.art;
    if (art.frontAsset == null) {
      return _PlaceholderRocket(
        width: widget.width,
        height: widget.height,
        showFlame: widget.showFlame,
      );
    }

    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          // Flame under body — same canvas size so nozzle alignment is baked in.
          if (art.flameAsset != null)
            AnimatedBuilder(
              animation: _flicker,
              builder: (context, child) {
                final t = widget.showFlame ? _flicker.value : 0.0;
                final opacity = widget.showFlame ? (0.82 + 0.18 * t) : 0.0;
                final scale = widget.showFlame ? (0.96 + 0.08 * t) : 0.92;
                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                );
              },
              child: Image.asset(
                art.flameAsset!,
                width: widget.width,
                height: widget.height,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ),
          Image.asset(
            art.frontAsset!,
            width: widget.width,
            height: widget.height,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            errorBuilder: (context, error, stackTrace) => _PlaceholderRocket(
              width: widget.width,
              height: widget.height,
              showFlame: widget.showFlame,
            ),
          ),
        ],
      ),
    );
  }
}

/// Simple front-facing rocket silhouette (nose up).
class _PlaceholderRocket extends StatelessWidget {
  const _PlaceholderRocket({
    required this.width,
    required this.height,
    this.showFlame = false,
  });

  final double width;
  final double height;
  final bool showFlame;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _FrontRocketPainter(showFlame: showFlame),
      child: SizedBox(
        width: width,
        height: height,
        child: Align(
          alignment: const Alignment(0, -0.15),
          child: Text('🚀', style: TextStyle(fontSize: width * 0.42)),
        ),
      ),
    );
  }
}

class _FrontRocketPainter extends CustomPainter {
  _FrontRocketPainter({required this.showFlame});

  final bool showFlame;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..moveTo(size.width * 0.5, size.height * 0.02)
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height * 0.28,
        size.width * 0.72,
        size.height * 0.72,
      )
      ..lineTo(size.width * 0.28, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.28,
        size.width * 0.5,
        size.height * 0.02,
      )
      ..close();

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFF8FAFC),
          MagicSortTheme.accent.withValues(alpha: 0.85),
        ],
      ).createShader(Offset.zero & size);

    canvas.drawPath(body, bodyPaint);

    final window = Paint()..color = const Color(0xFF4CC9F0);
    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.38),
      size.width * 0.14,
      window,
    );

    final fin = Paint()..color = const Color(0xFFE85D4C);
    final leftFin = Path()
      ..moveTo(size.width * 0.28, size.height * 0.58)
      ..lineTo(size.width * 0.08, size.height * 0.78)
      ..lineTo(size.width * 0.30, size.height * 0.72)
      ..close();
    final rightFin = Path()
      ..moveTo(size.width * 0.72, size.height * 0.58)
      ..lineTo(size.width * 0.92, size.height * 0.78)
      ..lineTo(size.width * 0.70, size.height * 0.72)
      ..close();
    canvas.drawPath(leftFin, fin);
    canvas.drawPath(rightFin, fin);

    if (showFlame) {
      final flame = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFD60A), Color(0xFFFF6B6B)],
        ).createShader(
          Rect.fromLTWH(
            size.width * 0.35,
            size.height * 0.72,
            size.width * 0.3,
            size.height * 0.26,
          ),
        );
      final flamePath = Path()
        ..moveTo(size.width * 0.38, size.height * 0.72)
        ..lineTo(size.width * 0.5, size.height * 0.98)
        ..lineTo(size.width * 0.62, size.height * 0.72)
        ..close();
      canvas.drawPath(flamePath, flame);
    }

    final glow = Paint()
      ..color = MagicSortTheme.accent.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.5),
      size.width * 0.42,
      glow,
    );
  }

  @override
  bool shouldRepaint(covariant _FrontRocketPainter oldDelegate) =>
      oldDelegate.showFlame != showFlame;
}

/// Approach pack for the level roster. First id leads (top); boss is largest.
class _VillainPack extends StatelessWidget {
  const _VillainPack({
    required this.villains,
    this.scale = 1,
    this.walking = true,
  });

  final List<VillainId> villains;
  final double scale;
  final bool walking;

  @override
  Widget build(BuildContext context) {
    if (villains.isEmpty) return const SizedBox.shrink();

    final lead = villains.first;
    final rest = villains.length > 1 ? villains.sublist(1) : const <VillainId>[];
    final leadArt = VillainArt.forId(lead);
    final leadSize = (lead == VillainId.v5 ? 44.0 : 36.0) * scale;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _VillainSprite(art: leadArt, size: leadSize, walking: walking),
        if (rest.isNotEmpty) ...[
          SizedBox(height: 4 * scale),
          Wrap(
            spacing: 2 * scale,
            runSpacing: 2 * scale,
            alignment: WrapAlignment.center,
            children: [
              for (final id in rest)
                _VillainSprite(
                  art: VillainArt.forId(id),
                  size: 28 * scale,
                  walking: walking,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Two-frame walk loop (or static idle / emoji fallback).
class _VillainSprite extends StatefulWidget {
  const _VillainSprite({
    required this.art,
    required this.size,
    required this.walking,
  });

  final VillainArt art;
  final double size;
  final bool walking;

  @override
  State<_VillainSprite> createState() => _VillainSpriteState();
}

class _VillainSpriteState extends State<_VillainSprite>
    with SingleTickerProviderStateMixin {
  static const _frameMs = 280;
  late final AnimationController _pulse;
  int _frame = 0;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _frameMs),
    );
    _syncWalk();
  }

  @override
  void didUpdateWidget(covariant _VillainSprite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.walking != widget.walking ||
        oldWidget.art.id != widget.art.id) {
      _syncWalk();
    }
  }

  void _syncWalk() {
    _pulse.removeStatusListener(_onStatus);
    if (widget.walking && widget.art.hasWalkFrames) {
      _pulse.addStatusListener(_onStatus);
      if (!_pulse.isAnimating) {
        _pulse.forward(from: 0);
      }
    } else {
      _pulse.stop();
      if (_frame != 0 && mounted) setState(() => _frame = 0);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    setState(() => _frame = 1 - _frame);
    _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _pulse.removeStatusListener(_onStatus);
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.art;
    final size = widget.size;
    Widget face;
    if (art.hasWalkFrames) {
      final path = art.walkAssets[_frame.clamp(0, art.walkAssets.length - 1)];
      face = Image.asset(
        path,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => Text(
          art.emoji,
          style: TextStyle(fontSize: size * 0.55),
        ),
      );
    } else if (art.idleAsset != null) {
      face = Image.asset(
        art.idleAsset!,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Text(
          art.emoji,
          style: TextStyle(fontSize: size * 0.55),
        ),
      );
    } else {
      face = Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: art.primary.withValues(alpha: 0.85),
        ),
        child: Text(art.emoji, style: TextStyle(fontSize: size * 0.55)),
      );
    }

    return Semantics(
      label: 'Villain ${art.id.number} ${art.label}',
      child: SizedBox(width: size, height: size, child: face),
    );
  }
}
