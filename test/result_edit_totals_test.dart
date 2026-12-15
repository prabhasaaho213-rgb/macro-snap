import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/screens/result_screen.dart';
import 'package:macro_snap/services/gemini_service.dart';

void main() {
  testWidgets('editing nutrition preserves the multi-item breakdown', (
    tester,
  ) async {
    const result = NutritionResult(
      grams: 300,
      dishes: [
        DishItem(
          name: 'Rice',
          grams: 100,
          caloriesPer100g: 130,
          proteinPer100g: 3,
          carbsPer100g: 28,
          fatsPer100g: 1,
        ),
        DishItem(
          name: 'Tofu',
          grams: 200,
          caloriesPer100g: 80,
          proteinPer100g: 8,
          carbsPer100g: 2,
          fatsPer100g: 4,
        ),
      ],
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultScreen(imagePath: '', reviewResult: result),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '580');
    await tester.tap(find.text('Apply'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('580'), findsWidgets);
    expect(find.text('Rice'), findsWidgets);
    expect(find.text('Tofu'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing a drink volume updates the meal total', (tester) async {
    const result = NutritionResult(
      grams: 300,
      dishes: [
        DishItem(
          name: 'Milk drink (tea / coffee / Boost)',
          grams: 200,
          caloriesPer100g: 50,
          proteinPer100g: 2,
          carbsPer100g: 7,
          fatsPer100g: 2,
        ),
        DishItem(
          name: 'Rice',
          grams: 100,
          caloriesPer100g: 130,
          proteinPer100g: 3,
          carbsPer100g: 28,
          fatsPer100g: 1,
        ),
      ],
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultScreen(imagePath: '', reviewResult: result),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    final volume = find.byIcon(Icons.add_rounded);
    await tester.ensureVisible(volume.first);
    await tester.tap(volume.first);
    await tester.pump();
    expect(find.text('210 ml'), findsWidgets);
    await tester.pump(const Duration(seconds: 3));
    expect(
      find.text('235'),
      findsWidgets,
    ); // 210 ml tea at 50 kcal/100 ml + rice.
    expect(tester.takeException(), isNull);
  });
}
