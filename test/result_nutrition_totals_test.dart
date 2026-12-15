import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/gemini_service.dart';

void main() {
  const rice = DishItem(
    name: 'Rice',
    grams: 100,
    caloriesPer100g: 130,
    proteinPer100g: 3,
    carbsPer100g: 28,
    fatsPer100g: 1,
  );
  const tofu = DishItem(
    name: 'Tofu',
    grams: 200,
    caloriesPer100g: 80,
    proteinPer100g: 8,
    carbsPer100g: 2,
    fatsPer100g: 4,
  );

  test('multi-item totals use each item weight and scale with the serving', () {
    const result = NutritionResult(dishes: [rice, tofu], grams: 300);
    expect(result.calories, 290);
    expect(result.protein, closeTo(19, 0.001));
    expect(result.carbs, closeTo(32, 0.001));
    expect(result.fats, closeTo(9, 0.001));
    final half = result.withGrams(150);
    expect(half.calories, 145);
    expect(half.amountFor(0), closeTo(50, 0.001));
    expect(half.amountFor(1), closeTo(100, 0.001));
  });

  test('missing item weights share the remaining serving', () {
    const result = NutritionResult(
      dishes: [
        rice,
        DishItem(
          name: 'Tofu',
          caloriesPer100g: 80,
          proteinPer100g: 8,
          carbsPer100g: 2,
          fatsPer100g: 4,
        ),
      ],
      grams: 300,
    );
    expect(result.amountFor(0), closeTo(100, 0.001));
    expect(result.amountFor(1), closeTo(200, 0.001));
    expect(result.calories, 290);
    final half = result.withGrams(150);
    expect(half.amountFor(0), closeTo(50, 0.001));
    expect(half.amountFor(1), closeTo(100, 0.001));
    expect(half.calories, 145);
  });

  test('single drink and empty results have consistent totals', () {
    const drink = NutritionResult(
      dishes: [
        DishItem(
          name: 'Milk tea',
          grams: 250,
          volumeMl: 250,
          caloriesPer100g: 50,
          proteinPer100g: 2,
          carbsPer100g: 7,
          fatsPer100g: 2,
        ),
      ],
      grams: 250,
    );
    expect(drink.calories, 125);
    expect(drink.withGrams(500).calories, 250);
    const empty = NutritionResult(dishes: []);
    expect(empty.calories, 0);
    expect(empty.amountFor(0), 0);
  });
}
