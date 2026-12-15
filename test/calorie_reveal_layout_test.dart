import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/widgets/calorie_reveal.dart';

void main() {
  testWidgets('counting calories keeps the adjacent title in place', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              Expanded(child: Text('Vegetable and rice bowl')),
              CalorieReveal(
                calories: 1234,
                protein: 12,
                celebrate: false,
                haptics: false,
              ),
            ],
          ),
        ),
      ),
    );
    final title = find.text('Vegetable and rice bowl');
    final initial = tester.getRect(title);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(title), initial);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.getRect(title), initial);
  });
}
