import 'package:flutter/material.dart';

import '../assets/background_art.dart';
import '../theme.dart';

/// Full-bleed space backdrop: cover-cropped image + soft vertical scrim.
///
/// Falls back to the classic navy gradient when [art] has no raster.
class SpaceBackground extends StatelessWidget {
  const SpaceBackground({
    super.key,
    required this.child,
    this.art = BackgroundArt.bundled,
  });

  final Widget child;
  final BackgroundArt art;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: MagicSortTheme.spaceNavy),
        if (art.hasRasterArt)
          Positioned.fill(
            child: Image.asset(
              art.imageAsset!,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              filterQuality: FilterQuality.medium,
              errorBuilder: (context, error, stackTrace) =>
                  const _FallbackGradient(),
            ),
          )
        else
          const _FallbackGradient(),
        if (art.hasRasterArt)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: art.topScrimOpacity),
                      Colors.black.withValues(alpha: art.topScrimOpacity * 0.35),
                      Colors.black.withValues(alpha: art.bottomScrimOpacity),
                    ],
                    stops: const [0.0, 0.22, 1.0],
                  ),
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

class _FallbackGradient extends StatelessWidget {
  const _FallbackGradient();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0B132B),
            Color(0xFF1C2541),
            Color(0xFF243B55),
          ],
        ),
      ),
    );
  }
}
