import 'package:flutter/material.dart';

import '../theme.dart';

/// Rocket on the right + villains approaching as [villainProgress] → 1.
class RocketPanel extends StatelessWidget {
  const RocketPanel({
    super.key,
    required this.loadedCount,
    required this.targetCount,
    required this.villainProgress,
    required this.launching,
  });

  final int loadedCount;
  final int targetCount;
  final double villainProgress;
  final bool launching;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 88,
      child: Column(
        children: [
          Text(
            '$loadedCount / $targetCount',
            style: const TextStyle(
              color: MagicSortTheme.starlight,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final h = constraints.maxHeight;
                final villainY = villainProgress.clamp(0.0, 1.0) * (h - 48);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Approach path
                    Positioned(
                      left: 40,
                      top: 0,
                      bottom: 40,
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
                    // Villains moving down toward rocket
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeInOut,
                      top: villainY,
                      left: 18,
                      child: const _VillainPack(),
                    ),
                    // Rocket at bottom
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeIn,
                        offset: launching ? const Offset(0, -2.2) : Offset.zero,
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 700),
                          opacity: launching ? 0.0 : 1.0,
                          child: const _Rocket(),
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

class _Rocket extends StatelessWidget {
  const _Rocket();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(56, 72),
      painter: _RocketPainter(),
      child: const SizedBox(
        width: 56,
        height: 72,
        child: Center(
          child: Text('🚀', style: TextStyle(fontSize: 36)),
        ),
      ),
    );
  }
}

class _RocketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..color = MagicSortTheme.accent.withValues(alpha: 0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.55),
      28,
      glow,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _VillainPack extends StatelessWidget {
  const _VillainPack();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _blob(const Color(0xFF9B2226), '😈'),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _blob(const Color(0xFFAE2012), '👹', size: 22),
            const SizedBox(width: 2),
            _blob(const Color(0xFFBB3E03), '👺', size: 22),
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
