import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/widgets/serving_amount_dialog.dart';

void main() {
  testWidgets('cups require a measured weight per cup', (tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      TextButton(onPressed: () async {
        result = await showDialog<int>(context: context, builder: (_) =>
          const ServingAmountDialog(initialGrams: 100));
      }, child: const Text('Open')))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grams').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cups').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter a valid amount'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '240');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(result, 240);
  });
}
