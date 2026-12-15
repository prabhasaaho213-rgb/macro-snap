import 'package:macro_snap/services/privacy_choices.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/screens/result_screen.dart';
import 'package:macro_snap/services/gemini_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => PrivacyChoices.consentOverride = true);
  tearDown(() => PrivacyChoices.consentOverride = null);
  testWidgets('recheck updates the item and preserves results on failure', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const initial = NutritionResult(
      dishes: [
        DishItem(
          name: 'Tofu',
          caloriesPer100g: 80,
          proteinPer100g: 8,
          carbsPer100g: 2,
          fatsPer100g: 4,
        ),
      ],
      confidence: 0.9,
    );
    final response = Completer<NutritionResult>();
    Map<String, dynamic>? sent;
    GeminiService.mockAnalyze = (_, correction) {
      sent = correction;
      return response.future;
    };
    addTearDown(() => GeminiService.mockAnalyze = null);
    await tester.pumpWidget(
      const MaterialApp(
        home: ResultScreen(imagePath: '', reviewResult: initial),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    final edit = find.byTooltip('Edit Tofu and recheck photo');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Paneer');
    await tester.tap(find.text('Recheck photo'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(sent?['name'], 'Paneer');
    expect(sent?['dishes'], ['Tofu']);
    expect(find.text('Rechecking your photo…'), findsOneWidget);
    response.complete(
      const NutritionResult(
        dishes: [
          DishItem(
            name: 'Paneer',
            caloriesPer100g: 265,
            proteinPer100g: 18,
            carbsPer100g: 3,
            fatsPer100g: 20,
          ),
        ],
        confidence: 0.9,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Paneer'), findsWidgets);
    expect(find.text('Tofu'), findsNothing);

    GeminiService.mockAnalyze = (_, _) async => throw Exception('offline');
    final nextEdit = find.byTooltip('Edit Paneer and recheck photo');
    await tester.ensureVisible(nextEdit);
    await tester.tap(nextEdit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cheese');
    await tester.tap(find.text('Recheck photo'));
    await tester.pumpAndSettle();
    expect(find.text('Paneer'), findsWidgets);
    expect(
      find.textContaining('Your previous result is still here'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
