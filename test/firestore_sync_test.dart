import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/meal_record.dart';
import 'package:macro_snap/services/meal_sync_service.dart';
import 'package:macro_snap/services/sync_status_service.dart';

/// Behavioral tests for the Phase-3 Firestore migration of [MealSyncService].
///
/// In the test environment Firebase is never initialized, so
/// [MealSyncService]'s UID resolution returns null — the same state as a
/// guest user (or a fresh app before auth restores). The contract that must
/// hold: a guest is NOT a cloud failure, so every sync method returns its
/// "no cloud account" value WITHOUT raising the sync banner.
void main() {
  final meal = MealRecord(
    id: 'test-meal-1',
    date: DateTime(2026, 8, 4, 9, 30),
    name: 'Idli',
    category: 'Breakfast',
    calories: 200,
    protein: 5.0,
    carbs: 35.0,
    fats: 2.0,
    fiber: 3.0,
    serving: '2 pieces',
  );

  setUp(() {
    // Fresh singleton state per test.
    SyncStatusService.instance.dismiss();
  });

  test('guest (no Firebase) syncMeal is a silent no-op — no banner', () async {
    final ok = await MealSyncService.syncMeal(meal);
    expect(ok, false);
    expect(SyncStatusService.instance.backendUnreachable, false);
  });

  test(
    'guest (no Firebase) removeMeal is a silent no-op — no banner',
    () async {
      final ok = await MealSyncService.removeMeal('test-meal-1');
      expect(ok, false);
      expect(SyncStatusService.instance.backendUnreachable, false);
    },
  );

  test('guest fetchMeals returns empty list — no banner', () async {
    final meals = await MealSyncService.fetchMeals();
    expect(meals, isEmpty);
    expect(SyncStatusService.instance.backendUnreachable, false);
  });

  test('guest fetchHabits returns null — no banner', () async {
    final habits = await MealSyncService.fetchHabits();
    expect(habits, isNull);
    expect(SyncStatusService.instance.backendUnreachable, false);
  });

  test('guest syncHabits is a silent no-op — no banner', () async {
    final ok = await MealSyncService.syncHabits(
      habitsJson: const [],
      waterLog: const {},
      waterGoal: 8,
    );
    expect(ok, false);
    expect(SyncStatusService.instance.backendUnreachable, false);
  });

  test('a guest restore read reports itself as unavailable, not empty', () async {
    // The restart path must never read "guest" as "this account has no meals":
    // that answer is what the remote-deletion sweep acts on. ok=false keeps it
    // out of any destructive decision.
    final cloud = await MealSyncService.fetchMealsDetailed();
    expect(cloud.ok, false);
    expect(cloud.complete, false);
    expect(cloud.meals, isEmpty);
    expect(SyncStatusService.instance.backendUnreachable, false);
  });

  test('meal restore follows a full page with a cursor', () async {
    final cursors = <String?>[];
    final cloud = await MealSyncService.readMealRestorePages<String>(
      pageSize: 2,
      fetch: (cursor) async {
        cursors.add(cursor);
        return (
          documents: cursor == null ? ['a', 'b'] : ['c'],
          authoritative: true,
        );
      },
      decode: (id) =>
          MealSyncService.mealFromMap({...meal.toJson(), 'id': id}, id),
    );

    expect(cursors, [null, 'b']);
    expect(cloud.meals.map((meal) => meal.id), containsAll(['a', 'b', 'c']));
    expect(cloud.complete, isTrue);
  });

  test('a malformed cloud meal prevents remote deletion', () async {
    final cloud = await MealSyncService.readMealRestorePages<String>(
      fetch: (_) async => (documents: ['valid', 'broken'], authoritative: true),
      decode: (id) {
        if (id == 'broken') throw const FormatException('Invalid cloud meal');
        return meal;
      },
    );

    expect(cloud.meals, [meal]);
    expect(cloud.ok, isTrue);
    expect(cloud.complete, isFalse);
  });

  test(
    'a later page failure keeps earlier meals without permitting deletion',
    () async {
      final cloud = await MealSyncService.readMealRestorePages<String>(
        pageSize: 1,
        fetch: (cursor) async {
          if (cursor != null) throw StateError('Offline');
          return (documents: ['a'], authoritative: true);
        },
        decode: (_) => meal,
      );

      expect(cloud.meals, [meal]);
      expect(cloud.ok, isTrue);
      expect(cloud.complete, isFalse);
    },
  );

  test('a page with local pending writes cannot authorize deletion', () async {
    final cloud = await MealSyncService.readMealRestorePages<String>(
      fetch: (_) async => (documents: <String>[], authoritative: false),
      decode: (_) => meal,
    );
    expect(cloud.ok, isTrue);
    expect(cloud.complete, isFalse);
  });
}
