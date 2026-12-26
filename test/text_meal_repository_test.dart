import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:macro_snap/data/text_meal_repository.dart';
import 'package:macro_snap/models/meal_record.dart';

void main() {
  test('maps backend estimates without a network connection', () async {
    String? sent;
    final repository = BackendTextMealRepository(
      sendEstimate: (description) async {
        sent = description;
        return http.Response(
          jsonEncode({
            'estimate': {
              'name': 'Rice',
              'calories': 130,
              'protein': 2.7,
              'carbs': 28,
              'fat': 0.3,
              'grams': 100,
            },
          }),
          200,
        );
      },
    );
    final estimate = await repository.estimate('rice');
    expect(sent, 'rice');
    expect(estimate.name, 'Rice');
    expect(estimate.calories, 130);
    expect(estimate.grams, 100);
  });

  test('preserves backend status for the screen to display', () async {
    final repository = BackendTextMealRepository(
      sendEstimate: (_) async => http.Response('', 429),
    );
    await expectLater(
      repository.estimate('rice'),
      throwsA(
        isA<TextMealEstimateException>().having(
          (error) => error.statusCode,
          'statusCode',
          429,
        ),
      ),
    );
  });

  test('saves through the supplied store', () async {
    MealRecord? saved;
    final repository = BackendTextMealRepository(
      saveMeal: (meal) async {
        saved = meal;
      },
    );
    final meal = MealRecord(
      id: 'test',
      date: DateTime(2026),
      name: 'Rice',
      category: 'Text meal',
      calories: 130,
      protein: 2.7,
      carbs: 28,
      fats: 0.3,
      fiber: 0,
      serving: '100 g',
      servingGrams: 100,
    );
    await repository.save(meal);
    expect(saved, same(meal));
  });
}
