import 'dart:math' as math;

import 'package:flutter/material.dart';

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
    this.rejecting = false,
    this.rejectPulse = 0,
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

  /// Short illegal-target feedback (shake + red flash).
  final bool rejecting;

  /// Bumps to re-trigger [rejecting] animation when the same capsule is hit again.
  final int rejectPulse;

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

    final showActivated = activated || capsule.isComplete;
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
                // Character slots only in the mid glass band (not dome/heel).
                Positioned(
                  left: 0,
                  right: 0,
                  top: chrome.top,
                  bottom: chrome.bottom,
                  child: LayoutBuilder(
                    builder: (context, slotConstraints) {
                      final slots = capsule.capacity.clamp(1, 12);
                      final slotH = slotConstraints.maxHeight / slots;
                      // 1.25× the #18 fill (0.94 / max 0.98 → 1.175 / 1.225).
                      // Height may exceed one slot (mild neighbor overlap); width
                      // stays ≤ mid-band so faces don't poke out of the tube.
                      const slotFill = 0.94 * 1.25;
                      const slotFillMax = 0.98 * 1.25;
                      final rawChar = math.min(
                        slotConstraints.maxWidth * 0.98,
                        math.max(charSize * slotFill, slotH * slotFill),
                      );
                      final maxChar = math.max(8.0, slotH * slotFillMax);
                      final fittedChar = rawChar.clamp(8.0, maxChar);
                      // Mild sticky glue — keep pull small so stacks don't
                      // sag into the heel on tall capacities / dense boards.
                      final stickyOverlap = fittedChar * 0.03;
                      final n = capsule.characters.length;
                      final hideFrom = n - hideTopCount;

                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          for (var i = 0; i < n; i++)
                            if (i < hideFrom)
                              Positioned(
                                left:
                                    (slotConstraints.maxWidth - fittedChar) / 2,
                                bottom: _stackBottom(
                                  index: i,
                                  slotH: slotH,
                                  charSize: fittedChar,
                                  stickyOverlap: stickyOverlap,
                                ),
                                child: CharacterWidget(
                                  type: capsule.characters[i],
                                  size: fittedChar,
                                  lifted: selected && capsule.isInTopRun(i),
                                  groupSelected: selected &&
                                      capsule.isInTopRun(i) &&
                                      topRun > 1,
                                  sticky: capsule.sticksToAbove(i),
                                  smiling: showActivated,
                                ),
                              ),
                        ],
                      );
                    },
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

  double _stackBottom({
    required int index,
    required double slotH,
    required double charSize,
    required double stickyOverlap,
  }) {
    // Base position: slot centers from the bottom.
    var y = index * slotH + (slotH - charSize) / 2;
    // Pull consecutive same-type characters together.
    var pull = 0.0;
    for (var j = 0; j < index; j++) {
      if (capsule.sticksToAbove(j)) {
        pull += stickyOverlap;
      }
    }
    return y - pull;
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
