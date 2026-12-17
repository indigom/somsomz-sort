import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_sort/ui/assets/crane_art.dart';
import 'package:magic_sort/ui/widgets/crane_overlay.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('rail Image is behind vector paint and claw in the Stack',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 480,
            child: CraneOverlay(
              fieldSize: Size(320, 480),
              capsuleWidth: 72,
              art: CraneArt.bundled,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final stack = tester.widget<Stack>(find.byType(Stack).first);
    final keys = [
      for (final child in stack.children)
        if (child.key is ValueKey<String>)
          (child.key! as ValueKey<String>).value,
    ];

    expect(keys, containsAll(['crane-rail', 'crane-vector-paint', 'crane-claw']));
    expect(
      keys.indexOf('crane-rail'),
      lessThan(keys.indexOf('crane-vector-paint')),
      reason: 'rail must paint before CustomPaint (trolley/cable vectors)',
    );
    expect(
      keys.indexOf('crane-rail'),
      lessThan(keys.indexOf('crane-claw')),
      reason: 'rail must paint behind the claw raster',
    );
  });
}
