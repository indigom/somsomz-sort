import 'package:flutter/material.dart';

import '../../game/layout/playfield_layout.dart';
import '../assets/rocket_art.dart';
import '../theme.dart';

/// Rocket on the right + villains approaching as [villainProgress] → 1.
class RocketPanel extends StatelessWidget {
  const RocketPanel({
    super.key,
    required this.loadedCount,
    required this.targetCount,
    required this.villainProgress,
    required this.launching,
    this.width = 120,
    this.art = RocketArt.placeholder,
  });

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
    RocketArt art = RocketArt.placeholder,
  }) {
    final face = computeRocketFaceSize(
      panelWidth: panelWidth,
      panelHeight: panelHeight,
    );
    // Rocket sits bottom-center; hatch near top of the face art.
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
                );
                final villainY =
                    villainProgress.clamp(0.0, 1.0) * (h - face.height - 8);
                return Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.bottomCenter,
                  children: [
                    Positioned(
                      left: width * 0.48,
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
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                      top: villainY,
                      left: width * 0.18,
                      child: _VillainPack(scale: scale),
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeIn,
                        offset: launching ? const Offset(0, -2.2) : Offset.zero,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 700),
                          opacity: launching ? 0.0 : 1.0,
                          child: _FrontRocket(
                            width: face.width,
                            height: face.height,
                            art: art,
                          ),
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

class _FrontRocket extends StatelessWidget {
  const _FrontRocket({
    required this.width,
    required this.height,
    required this.art,
  });

  final double width;
  final double height;
  final RocketArt art;

  @override
  Widget build(BuildContext context) {
    if (art.frontAsset != null) {
      return Image.asset(
        art.frontAsset!,
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            _PlaceholderRocket(width: width, height: height),
      );
    }
    return _PlaceholderRocket(width: width, height: height);
  }
}

/// Simple front-facing rocket silhouette (nose up).
class _PlaceholderRocket extends StatelessWidget {
  const _PlaceholderRocket({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _FrontRocketPainter(),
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VillainPack extends StatelessWidget {
  const _VillainPack({this.scale = 1});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _blob(const Color(0xFF9B2226), '😈', size: 26 * scale),
        SizedBox(height: 4 * scale),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _blob(const Color(0xFFAE2012), '👹', size: 20 * scale),
            SizedBox(width: 2 * scale),
            _blob(const Color(0xFFBB3E03), '👺', size: 20 * scale),
          ],
        ),
      ],
    );
  }

  Widget _blob(Color color, String emoji, {double size = 28}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.85),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8),
        ],
      ),
      child: Text(emoji, style: TextStyle(fontSize: size * 0.55)),
    );
  }
}
