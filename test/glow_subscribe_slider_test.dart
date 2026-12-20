import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/widgets/glow_subscribe_slider.dart';

void main() {
  Widget demo(
    VoidCallback? confirm, {
    TextDirection direction = TextDirection.ltr,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: direction,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 340,
                child: GlowSubscribeSlider(
                  label: 'Slide to subscribe',
                  onConfirm: confirm,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('partial slide resets; complete slide opens checkout once', (
    tester,
  ) async {
    var confirmations = 0;
    await tester.pumpWidget(demo(() => confirmations++));
    final slider = find.byType(GlowSubscribeSlider);
    await tester.drag(slider, const Offset(100, 0));
    await tester.pump();
    expect(confirmations, 0);
    await tester.drag(slider, const Offset(315, 0));
    await tester.pump();
    expect(confirmations, 1);
  });

  testWidgets('tap and keyboard provide alternatives to sliding', (
    tester,
  ) async {
    var confirmations = 0;
    await tester.pumpWidget(demo(() => confirmations++));
    await tester.tap(find.byType(GlowSubscribeSlider));
    await tester.pump();
    expect(confirmations, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(confirmations, 2);
  });

  testWidgets('RTL slides left and disabled control does nothing', (
    tester,
  ) async {
    var confirmations = 0;
    await tester.pumpWidget(
      demo(() => confirmations++, direction: TextDirection.rtl),
    );
    await tester.drag(find.byType(GlowSubscribeSlider), const Offset(-315, 0));
    await tester.pump();
    expect(confirmations, 1);
    await tester.pumpWidget(demo(null));
    await tester.tap(find.byType(GlowSubscribeSlider));
    await tester.pump();
    expect(confirmations, 1);
  });
}
