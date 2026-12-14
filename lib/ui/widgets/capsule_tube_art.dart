import 'package:flutter/material.dart';

import '../../game/layout/capsule_chrome.dart';

export '../../game/layout/capsule_chrome.dart' show CapsuleChromeInsets;

/// Vertical 3-slice stretch for capsule raster art authored at ~4-slot height.
///
/// Top and bottom chrome keep their proportions (based on [width]); the middle
/// band stretches so taller capacities (5–7) grow without squashing the caps.
class CapsuleTubeArt extends StatelessWidget {
  const CapsuleTubeArt({
    super.key,
    required this.asset,
    required this.width,
    required this.height,
  });

  final String asset;
  final double width;
  final double height;

  /// Top rim / dome share of tube width (reference 4-slot art).
  static const double topFracOfWidth = 0.72;

  /// Bottom heel share of tube width.
  static const double bottomFracOfWidth = 0.95;

  /// Chrome reserved for dome/heel so character slots stay in the glass body.
  static CapsuleChromeInsets chromeInsets({
    required double width,
    required double height,
    bool forRasterArt = true,
  }) =>
      capsuleChromeInsets(
        width: width,
        height: height,
        forRasterArt: forRasterArt,
      );

  @override
  Widget build(BuildContext context) {
    final insets = chromeInsets(width: width, height: height);
    final topH = insets.top;
    final bottomH = insets.bottom;
    final midH = insets.contentHeight(height);

    return SizedBox(
      width: width,
      height: height,
      child: Column(
        children: [
          SizedBox(
            width: width,
            height: topH,
            child: ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: topH / height,
                child: Image.asset(
                  asset,
                  width: width,
                  height: height,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          SizedBox(
            width: width,
            height: midH,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.center,
                maxHeight: height,
                minHeight: height,
                child: Image.asset(
                  asset,
                  width: width,
                  height: height,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          SizedBox(
            width: width,
            height: bottomH,
            child: ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: bottomH / height,
                child: Image.asset(
                  asset,
                  width: width,
                  height: height,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
