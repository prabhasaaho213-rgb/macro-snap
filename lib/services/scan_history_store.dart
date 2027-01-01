import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/meal_record.dart';
import 'account_partition.dart';
import 'crash_reporting.dart';

/// Local history of successful scans, including scans never added to the food log.
/// Photos are deliberately excluded and existing account partitions are respected.
class ScanHistoryStore {
  ScanHistoryStore._();

  static const _key = 'scan_history';
  static const maxEntries = 50;
  static Future<void> _writes = Future<void>.value();

  static String _accountKey(SharedPreferences prefs) => AccountPartition.key(
    _key,
    AccountPartition.suffix(AccountPartition.activeFromPrefs(prefs)),
  );

  static List<MealRecord> _read(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final rows = <MealRecord>[];
      for (final row in decoded.whereType<Map>()) {
        final meal = MealRecord.tryFromJson(Map<String, dynamic>.from(row));
        if (meal != null) rows.add(meal);
      }
      return rows;
    } catch (error, stack) {
      logError('ScanHistoryStore.read', error, stack);
      return [];
    }
  }

  static Future<String> captureAccountKey() async =>
      _accountKey(await SharedPreferences.getInstance());

  static Future<List<MealRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final key = _accountKey(prefs);
    await _writes;
    return _read(prefs, key)..sort((a, b) => b.date.compareTo(a.date));
  }

  /// Replace the same scan after corrections. Serialize writes to avoid losing
  /// a result when a correction and a new scan are saved close together.
  static Future<void> save(
    MealRecord meal, {
    required Future<String> accountKey,
  }) {
    _writes = _writes.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final key = await accountKey;
        // A late result from a signed-out account must not recreate its data.
        if (_accountKey(prefs) != key) return;
        final rows = _read(prefs, key)..removeWhere((row) => row.id == meal.id);
        rows.insert(0, meal.withImagePath(null));
        rows.sort((a, b) => b.date.compareTo(a.date));
        final ok = await prefs.setString(
          key,
          jsonEncode(rows.take(maxEntries).map((row) => row.toJson()).toList()),
        );
        if (!ok) throw StateError('Could not save scan history');
      } catch (error, stack) {
        logError('ScanHistoryStore.save', error, stack);
      }
    });
    return _writes;
  }
}
