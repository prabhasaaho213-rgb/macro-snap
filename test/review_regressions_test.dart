import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/meal_record.dart';
import 'package:macro_snap/services/badge_merge.dart';
import 'package:macro_snap/services/notification_scheduler.dart';
import 'package:macro_snap/services/notification_service.dart';
import 'package:macro_snap/services/reminder_registry.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('edited meal details use the new totals', () {
    final meal = MealRecord(
      id: 'meal',
      date: DateTime(2026),
      name: 'Rice',
      category: 'Lunch',
      calories: 200,
      protein: 4,
      carbs: 40,
      fats: 2,
      fiber: 0,
      serving: '200 g',
      items: const [
        MealItem(
          name: 'Rice',
          grams: 200,
          calories: 100,
          protein: 2,
          carbs: 20,
          fats: 1,
        ),
      ],
    );
    final items = meal.rescaleItems(
      name: 'Brown rice',
      calories: 300,
      protein: 6,
      carbs: 60,
      fats: 3,
    );
    expect(items.single.name, 'Brown rice');
    expect(items.single.calories, 150);
    expect(items.single.protein, 3);
    expect(items.single.carbs, 30);
    expect(items.single.fats, 1.5);
  });

  test('badge union preserves both devices and earliest award dates', () {
    final merged = jsonDecode(
      mergeBadgeJson(
        '{"a":"2026-01-01","b":"2026-03-01"}',
        '{"a":"2026-02-01","c":"2026-04-01","bad":"invalid"}',
      ),
    );
    expect(merged, {'a': '2026-01-01', 'b': '2026-03-01', 'c': '2026-04-01'});
  });

  test('legacy and unknown timezone names do not break initialization', () {
    tz_data.initializeTimeZones();
    setDeviceTimezone('Asia/Calcutta');
    expect(tz.local.name, 'Asia/Calcutta');
    setDeviceTimezone('unknown/device-zone');
    expect(tz.local, tz.UTC);
    setDeviceTimezone('UTC');
  });

  test('dated built-in reminders retain their tap destination', () {
    for (var day = 1; day <= 7; day++) {
      expect(
        NotificationService.notificationTapDestination(
          reminderDayId(ReminderRegistry.dailyMealId, day),
        ),
        NotificationTapDestination.home,
      );
    }
  });
}
