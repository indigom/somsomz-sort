import 'package:flutter/material.dart';

/// Keeps the game in a portrait phone frame on wide windows.
///
/// Height follows the window. Extra width becomes black side margins.
/// Windows that are already phone-narrow (or narrower than the art) fill
/// the screen. The inner [MediaQuery] reports the framed size so layout
/// does not stretch to a desktop width.
class PortraitAppFrame extends StatelessWidget {
  const PortraitAppFrame({super.key, required this.child});

  /// Matches the bundled title and playfield art (576×1024).
  static const double aspectRatio = 9 / 16;

  static const frameKey = Key('portrait-app-frame');

  final Widget child;

  /// Size of the portrait play area inside [window].
  static Size frameSizeFor(Size window) {
    if (window.width <= 0 || window.height <= 0) return window;
    if (window.width / window.height <= aspectRatio) return window;
    return Size(window.height * aspectRatio, window.height);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final window = Size(constraints.maxWidth, constraints.maxHeight);
        final frame = frameSizeFor(window);
        final media = MediaQuery.of(context);
        final framed = SizedBox(
          key: frameKey,
          width: frame.width,
          height: frame.height,
          child: MediaQuery(
            data: media.copyWith(size: frame),
            child: child,
          ),
        );

        if (frame == window) return framed;

        return ColoredBox(
          color: Colors.black,
          child: Center(child: framed),
        );
      },
    );
  }
}
