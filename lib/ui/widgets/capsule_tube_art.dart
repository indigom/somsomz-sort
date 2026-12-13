import 'package:flutter/material.dart';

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

  /// Top rim / dome share of a reference 4-slot tube.
  static const double _topFracOfWidth = 0.72;

  /// Bottom heel share of tube width.
  static const double _bottomFracOfWidth = 0.95;

  @override
  Widget build(BuildContext context) {
    final topH = (width * _topFracOfWidth).clamp(12.0, height * 0.28);
    final bottomH = (width * _bottomFracOfWidth).clamp(14.0, height * 0.32);
    final midH = (height - topH - bottomH).clamp(4.0, height);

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
