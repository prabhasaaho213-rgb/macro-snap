import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/meal_record.dart';
import 'package:macro_snap/services/meal_merge.dart';

void main() {
  final time = DateTime.utc(2026, 12, 15, 10);
  MealRecord meal(String id, String name, DateTime updated, {String? image}) =>
      MealRecord(
        id: id,
        date: time,
        updatedAt: updated,
        name: name,
        category: 'Lunch',
        calories: 200,
        protein: 10,
        carbs: 25,
        fats: 5,
        fiber: 2,
        serving: '1 plate',
        imagePath: image,
      );

  test('newer cloud edits replace local data and retain the local photo', () {
    final result = mergeMealRecords(
      local: [meal('a', 'Old', time, image: '/local/photo.jpg')],
      cloud: [
        meal('a', 'Edited elsewhere', time.add(const Duration(seconds: 1))),
      ],
      pendingDeletes: {},
    );
    expect(result.meals.single.name, 'Edited elsewhere');
    expect(result.meals.single.imagePath, '/local/photo.jpg');
    expect(result.localNewer, isEmpty);
  });

  test('newer local edits are retained and queued for upload', () {
    final result = mergeMealRecords(
      local: [meal('a', 'Edited here', time.add(const Duration(seconds: 1)))],
      cloud: [meal('a', 'Old', time), meal('b', 'Other meal', time)],
      pendingDeletes: {},
    );
    expect(result.meals.map((m) => m.name), ['Edited here', 'Other meal']);
    expect(result.localNewer, {'a'});
    expect(result.added, {'b'});
  });

  test('a stale cloud response cannot resurrect a locally deleted meal', () {
    final result = mergeMealRecords(
      local: [],
      cloud: [meal('a', 'Deleted', time)],
      pendingDeletes: {'a'},
    );
    expect(result.meals, isEmpty);
    expect(result.changed, isFalse);
  });

  test('equal timestamps favor the cloud and edits advance a future clock', () {
    final result = mergeMealRecords(
      local: [meal('a', 'Local', time)],
      cloud: [meal('a', 'Cloud', time)],
      pendingDeletes: {},
    );
    expect(result.meals.single.name, 'Cloud');
    final next = nextMealEditTime(time, time.subtract(const Duration(days: 1)));
    expect(next.isAfter(time), isTrue);
    expect(
      nextMealEditTime(time, time.add(const Duration(seconds: 1))),
      time.add(const Duration(seconds: 1)),
    );
  });
}
