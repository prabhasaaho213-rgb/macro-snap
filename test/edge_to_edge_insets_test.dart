import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/ui/stitch/stitch_widgets.dart';

void main() {
  for (final (name, insets) in [
    ('gesture navigation', const EdgeInsets.only(top: 32, bottom: 24)),
    ('three-button navigation', const EdgeInsets.only(top: 32, bottom: 48)),
    ('landscape cutout', const EdgeInsets.fromLTRB(40, 24, 40, 24)),
  ]) {
    testWidgets('shell controls stay inside $name insets', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(800, 600),
              padding: insets,
              viewPadding: insets,
            ),
            child: Scaffold(
              body: const SafeArea(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text('Screen content'),
                ),
              ),
              bottomNavigationBar: const StitchBottomNav(
                items: [Text('Home'), Text('Health')],
              ),
            ),
          ),
        ),
      );

      final content = tester.getRect(find.text('Screen content'));
      final nav = tester.getRect(find.text('Home'));
      expect(content.left, greaterThanOrEqualTo(insets.left));
      expect(content.top, greaterThanOrEqualTo(insets.top));
      expect(nav.bottom, lessThanOrEqualTo(600 - insets.bottom));
      expect(nav.left, greaterThanOrEqualTo(insets.left));
      expect(nav.right, lessThanOrEqualTo(800 - insets.right));
    });
  }
}
