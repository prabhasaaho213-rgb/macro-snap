import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Schedules a zoned notification with Android's INEXACT wake-up mode.
///
/// Reminders used to prefer `exactAllowWhileIdle` and fall back to inexact when
/// the platform refused. That preference is gone on purpose: exact alarms need
/// `SCHEDULE_EXACT_ALARM`, which Google Play only allows for apps whose core
/// function is an alarm clock or a calendar. A meal or habit reminder is not
/// that, so keeping the permission in the manifest was a release risk — a
/// rejected update costs every user, while a reminder that lands a few minutes
/// late costs nothing. The app now ships without the permission and never asks
/// for it, which also removes the "Alarms & reminders" settings hop from
/// notification setup.
///
/// Inexact scheduling with `allowWhileIdle` still fires in Doze (it is the
/// mode Android provides for exactly this) and drifts by minutes, not hours,
/// outside of deep battery savers.
Future<void> scheduleZoned({
  required FlutterLocalNotificationsPlugin plugin,
  required int id,
  required String? title,
  required String? body,
  required tz.TZDateTime when,
  required NotificationDetails details,
  DateTimeComponents? matchDateTimeComponents,
  String? payload,
}) async {
  await plugin.zonedSchedule(
    id,
    title,
    body,
    when,
    details,
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: matchDateTimeComponents,
    uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
    payload: payload,
  );
}

/// A missing platform timezone must not prevent notification initialization.
void setDeviceTimezone(String name) {
  try {
    tz.setLocalLocation(tz.getLocation(name));
  } on tz.LocationNotFoundException {
    tz.setLocalLocation(tz.UTC);
  }
}

/// Stable IDs for the seven weekly alarms used after suppressing today.
int reminderDayId(int base, int weekday) =>
    0x40000000 | ((base & 0x07ffffff) << 3) | (weekday - 1);

Future<void> cancelReminderDays(
  FlutterLocalNotificationsPlugin plugin,
  int base,
) async {
  for (var day = 1; day <= 7; day++) {
    await plugin.cancel(reminderDayId(base, day));
  }
}

Future<void> scheduleReminderDays({
  required FlutterLocalNotificationsPlugin plugin,
  required int base,
  required int hour,
  required int minute,
  required String title,
  required String body,
  required NotificationDetails details,
  String? payload,
}) async {
  await plugin.cancel(base);
  await cancelReminderDays(plugin, base);
  final now = tz.TZDateTime.now(tz.local);
  for (var offset = 1; offset <= 7; offset++) {
    final when = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day + offset,
      hour,
      minute,
    );
    await scheduleZoned(
      plugin: plugin,
      id: reminderDayId(base, when.weekday),
      title: title,
      body: body,
      when: when,
      details: details,
      // Weekly repeats keep working when the app is not opened again.
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: payload,
    );
  }
}
