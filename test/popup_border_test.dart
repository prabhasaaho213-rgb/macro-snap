import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/ui/stitch/stitch_tokens.dart';

void main() {
  testWidgets('popup menus use the same bordered shape', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: Scaffold(
          body: PopupMenuButton<String>(
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'settings', child: Text('Settings')),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.shape == StitchTokens.dialogShape,
      ),
      findsWidgets,
    );
  });

  testWidgets('dialogs and modal sheets use the visible popup border', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(title: Text('Dialog')),
                  ),
                  child: const Text('Open dialog'),
                ),
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) =>
                        const SizedBox(height: 100, child: Text('Sheet')),
                  ),
                  child: const Text('Open sheet'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    bool hasShape(Widget widget, ShapeBorder shape) =>
        widget is Material && widget.shape == shape;

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate((w) => hasShape(w, StitchTokens.dialogShape)),
      findsWidgets,
    );
    Navigator.of(tester.element(find.text('Dialog'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate((w) => hasShape(w, StitchTokens.sheetShape)),
      findsWidgets,
    );
    expect(StitchTokens.dialogShape.side, StitchTokens.popupBorder);
    expect(StitchTokens.sheetShape.side, StitchTokens.popupBorder);
    expect(StitchTokens.popupBorder.width, greaterThan(0));
  });
}
