import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/recent_food_service.dart';

void main() {
  test('each reuse creates an independent meal entry', () {
    final food = RecentFood(
      id: 'saved-food',
      name: 'Rice',
      calories: 130,
      protein: 3,
      carbs: 28,
      fats: 1,
      scannedAt: DateTime(2026),
    );
    final first = food.toMealRecord();
    final second = food.toMealRecord();
    expect(first.id, isNot(food.id));
    expect(second.id, isNot(first.id));
    expect(second.calories, first.calories);
    expect(second.name, first.name);
  });
}
