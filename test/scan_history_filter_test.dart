import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/meal_record.dart';
import 'package:macro_snap/screens/scan_history_screen.dart';

MealRecord meal(String id, {List<MealItem> items = const []}) => MealRecord(
  id: id,
  date: DateTime(2026, 12, 5),
  name: 'Test meal',
  category: '',
  calories: 200,
  protein: 20,
  carbs: 20,
  fats: 5,
  fiber: 1,
  serving: '1 plate',
  items: items,
);

void main() {
  test('scan history includes photo and barcode scans, not manual meals', () {
    final photo = meal(
      'photo-uuid',
      items: const [
        MealItem(name: 'Rice', calories: 130, protein: 3, carbs: 28, fats: 1),
      ],
    );
    expect(isScanHistoryMeal(photo), isTrue);
    expect(isScanHistoryMeal(meal('barcode_123')), isTrue);
    expect(
      isScanHistoryMeal(meal('a3db6986-9f46-4b09-9300-71e26d3ef6ea')),
      isTrue,
    );
    expect(isScanHistoryMeal(meal('manual_123')), isFalse);
  });
}
