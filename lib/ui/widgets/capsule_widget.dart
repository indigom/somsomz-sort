import 'package:flutter/material.dart';

import '../../game/fx/character_land.dart';
import '../../game/layout/capsule_character_stack.dart';
import '../../game/layout/capsule_chrome.dart';
import '../../game/models/capsule.dart';
import '../assets/capsule_art.dart';
import '../theme.dart';
import 'capsule_tube_art.dart';
import 'character_widget.dart';

class CapsuleWidget extends StatelessWidget {
  const CapsuleWidget({
    super.key,
    required this.capsule,
    required this.selected,
    required this.onTap,
    this.width = 56,
    this.height = 180,
    this.characterSize,
    this.hideTopCount = 0,
    this.activated = false,
    this.surprised = false,
    this.rejecting = false,
    this.rejectPulse = 0,
    this.landing = false,
    this.landPulse = 0,
    this.art = CapsuleArt.placeholder,
    this.opacity = 1,
  });

  final Capsule capsule;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double height;
  final double? characterSize;

  /// Hide this many top characters while a jump overlay carries them.
  final int hideTopCount;

  /// Completed capsule celebrating (glow + smiling faces). No checkmark.
  final bool activated;

  /// Shocked faces while selected and/or crane-hauled.
  /// When [selected], only the liftable top-run gets surprise; seated stay idle.
  /// When not selected (haul cargo), every face uses surprise.
  /// Wins over celebrate smile when both would apply.
  final bool surprised;

  /// Short illegal-target feedback (shake + red flash).
  final bool rejecting;

  /// Bumps to re-trigger [rejecting] animation when the same capsule is hit again.
  final int rejectPulse;

  /// Soft squash/stretch after poured characters settle into this tube.
  final bool landing;

  /// Bumps to re-trigger [landing] animation.
  final int landPulse;

  final CapsuleArt art;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final charSize = characterSize ?? (width * 0.62).clamp(18.0, 48.0);
    final padX = (width * 0.1).clamp(3.0, 6.0);
    // Thin outer pad only — slot chrome is handled via [CapsuleTubeArt.chromeInsets]
    // so characters sit in the glass mid-band, not the dome/heel.
    final padTop = (height * 0.02).clamp(2.0, 6.0);
    final padBottom = (height * 0.02).clamp(2.0, 6.0);
    final topRadius = (width * 0.32).clamp(10.0, 18.0);
    final bottomRadius = (width * 0.5).clamp(14.0, 28.0);

    // Loaded capsules are empty slots (they fly away via crane FX).
    if (capsule.loaded) {
      return SizedBox(width: width, height: height);
    }

    // Surprise haul wins over complete-celebrate. Otherwise a complete
    // snapshot (crane cargo) would keep smile/activated faces forever.
    final showActivated = !surprised && (activated || capsule.isComplete);
    final asset = showActivated ? art.activatedAsset : art.idleAsset;
    final topRun = capsule.topRunLength;
    final borderColor = showActivated
        ? art.activatedBorder
        : rejecting
            ? const Color(0xFFE85D5D)
            : selected
                ? MagicSortTheme.accent
                : Colors.white.withValues(alpha: 0.35);

    Widget tube = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: width,
        height: height,
        padding: EdgeInsets.fromLTRB(padX, padTop, padX, padBottom),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(topRadius),
            bottom: Radius.circular(bottomRadius),
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: showActivated
                ? [
                    art.activatedGlow.withValues(alpha: 0.45),
                    Colors.white.withValues(alpha: 0.08),
                  ]
                : rejecting
                    ? [
                        const Color(0xFFE85D5D).withValues(alpha: 0.28),
                        Colors.white.withValues(alpha: 0.04),
                      ]
                    : [
                        Colors.white.withValues(alpha: selected ? 0.18 : 0.08),
                        Colors.white.withValues(alpha: 0.03),
                      ],
          ),
          border: Border.all(
            color: borderColor,
            width: showActivated || selected || rejecting ? 2.5 : 1.5,
          ),
          boxShadow: showActivated
              ? [
                  BoxShadow(
                    color: art.activatedGlow.withValues(alpha: 0.55),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                ]
              : rejecting
                  ? [
                      BoxShadow(
                        color: const Color(0xFFE85D5D).withValues(alpha: 0.45),
                        blurRadius: 12,
                      ),
                    ]
                  : selected
                      ? [
                          BoxShadow(
                            color:
                                MagicSortTheme.accent.withValues(alpha: 0.35),
                            blurRadius: 14,
                          ),
                        ]
                      : null,
        ),
        // Soft edges of oversized faces may paint into the dome/heel chrome;
        // hard-clip only at the rounded tube so neighbors aren't truncated.
        clipBehavior: Clip.hardEdge,
        child: LayoutBuilder(
          builder: (context, contentConstraints) {
            final contentW = contentConstraints.maxWidth;
            final contentH = contentConstraints.maxHeight;
            // Placeholder glass clears BoxDecoration radii; raster art uses
            // 3-slice chrome. Shared helper keeps crane anchors in sync.
            final chrome = asset != null
                ? CapsuleTubeArt.chromeInsets(
                    width: contentW,
                    height: contentH,
                    forRasterArt: true,
                  )
                : capsuleChromeForRadii(
                    topRadius: topRadius,
                    bottomRadius: bottomRadius,
                    padTop: padTop,
                    padBottom: padBottom,
                    contentHeight: contentH,
                  );
            final stack = computeCapsuleCharacterStack(
              contentWidth: contentW,
              contentHeight: contentH,
              chrome: chrome,
              capacity: capsule.capacity,
              characterSizeHint: charSize,
            );
            final fittedChar = stack.charSize;
            final n = capsule.characters.length;
            final hideFrom = n - hideTopCount;
            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                if (asset != null)
                  Positioned.fill(
                    child: CapsuleTubeArt(
                      asset: asset,
                      width: contentW,
                      height: contentH,
                    ),
                  ),
                // Size stays at 125% fill; chrome slack becomes vertical gap.
                Positioned(
                  left: 0,
                  right: 0,
                  top: stack.bandTop,
                  bottom: stack.bandBottom,
                  child: _maybeLandJiggle(
                    landing: landing,
                    landPulse: landPulse,
                    charSize: fittedChar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        for (var i = 0; i < n; i++)
                          if (i < hideFrom)
                            () {
                              final inTopRun = capsule.isInTopRun(i);
                              // Selection: only the liftable (rising) top-run
                              // gets surprise; seated chars stay idle. Haul
                              // cargo uses selected=false so all stay surprised.
                              final faceSurprised =
                                  surprised && (!selected || inTopRun);
                              final faceExpr = faceSurprised
                                  ? 'surprise'
                                  : showActivated
                                      ? 'smile'
                                      : 'idle';
                              return Positioned(
                                left: (contentW - fittedChar) / 2,
                                bottom: stack.stackBottom(i, n),
                                child: CharacterWidget(
                                  key: ValueKey(
                                    'char-$i-${capsule.characters[i].name}-'
                                    '$faceExpr',
                                  ),
                                  type: capsule.characters[i],
                                  size: fittedChar,
                                  lifted: selected && inTopRun,
                                  groupSelected:
                                      selected && inTopRun && topRun > 1,
                                  sticky: capsule.sticksToAbove(i),
                                  smiling: showActivated,
                                  surprised: faceSurprised,
                                ),
                              );
                            }(),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );

    if (rejecting) {
      tube = _RejectShake(
        key: ValueKey('reject-$rejectPulse'),
        child: tube,
      );
    }

    if (opacity < 1) {
      tube = Opacity(opacity: opacity, child: tube);
    }
    return tube;
  }

  Widget _maybeLandJiggle({
    required bool landing,
    required int landPulse,
    required double charSize,
    required Widget child,
  }) {
    if (!landing) return child;
    return _LandJiggle(
      key: ValueKey('land-$landPulse'),
      charSize: charSize,
      child: child,
    );
  }
}

/// Whole-stack squash & stretch when poured characters settle.
class _LandJiggle extends StatefulWidget {
  const _LandJiggle({
    super.key,
    required this.charSize,
    required this.child,
  });

  final double charSize;
  final Widget child;

  @override
  State<_LandJiggle> createState() => _LandJiggleState();
}

class _LandJiggleState extends State<_LandJiggle>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: CharacterLandTiming.duration,
    )..forward();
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
      builder: (context, child) {
        final d = characterLandDeform(_controller.value);
        return Transform.translate(
          offset: Offset(0, d.dyNorm * widget.charSize),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.diagonal3Values(d.scaleX, d.scaleY, 1),
            filterQuality: FilterQuality.low,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Brief horizontal shake for illegal pour targets.
class _RejectShake extends StatefulWidget {
  const _RejectShake({super.key, required this.child});

  final Widget child;

  @override
  State<_RejectShake> createState() => _RejectShakeState();
}

class _RejectShakeState extends State<_RejectShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  )..forward();

  late final Animation<double> _offset = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: -6), weight: 1),
    TweenSequenceItem(tween: Tween(begin: -6, end: 6), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 6, end: -4), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -4, end: 3), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 3, end: 0), weight: 1),
  ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _offset,
      builder: (context, child) => Transform.translate(
        offset: Offset(_offset.value, 0),
        child: child,
      ),
      child: widget.child,
    );
  }
}
