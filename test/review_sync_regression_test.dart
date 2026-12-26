import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/services/diet_field_merge.dart';
import 'package:macro_snap/services/health_record_aggregation.dart';

void main() {
  test('a failed partition copy keeps the original preference', () async {
    final prefs = _FailingPreferences();
    await AccountPartition.ensureCurrent(prefs);
    expect(prefs.values['meals'], 'original meals');
    expect(prefs.removed, isNot(contains('meals')));
    prefs.failWrites = false;
    await AccountPartition.ensureCurrent(prefs);
    final destination = AccountPartition.key(
      'meals',
      AccountPartition.suffix('a@example.com'),
    );
    expect(prefs.values[destination], 'original meals');
    expect(prefs.values.containsKey('meals'), isFalse);
  });
  test(
    'health fallback combines separate periods and deduplicates overlaps',
    () {
      final start = DateTime(2026, 1, 1);
      DateTime hour(int n) => start.add(Duration(hours: n));
      final total = aggregateHealthIntervals(
        [
          HealthInterval('watch', hour(0), hour(1), 3000),
          HealthInterval('phone', hour(0), hour(1), 2800),
          HealthInterval('phone', hour(4), hour(5), 2500),
        ],
        start: start,
        end: hour(6),
      );
      expect(total, closeTo(5500, 0.001));
    },
  );

  test('health fallback clips records to the requested period', () {
    final start = DateTime(2026, 1, 1);
    DateTime hour(int n) => start.add(Duration(hours: n));
    expect(
      aggregateHealthIntervals(
        [
          HealthInterval('watch', hour(-1), hour(1), 2000),
          HealthInterval('bad', hour(0), hour(1), double.nan),
        ],
        start: start,
        end: hour(2),
      ),
      closeTo(1000, 0.001),
    );
  });

  test(
    'older offline edits cannot replace newer fields; independent edits merge',
    () {
      final merged = mergeDietFields(
        remote: {'weightKg': 72, 'diet': 'vegan'},
        remoteTimes: {'weightKg': 200, 'diet': 100},
        legacyTime: 0,
        local: {'weightKg': 70, 'diet': 'vegetarian', 'age': 25},
        localTimes: {'weightKg': 150, 'diet': 300, 'age': 90},
      );
      expect(merged.fields, {'diet': 'vegetarian', 'age': 25});
      expect(merged.times, {'weightKg': 200, 'diet': 300, 'age': 90});
    },
  );

  test('legacy profile timestamp protects existing values', () {
    final merged = mergeDietFields(
      remote: {'age': 30},
      remoteTimes: {},
      legacyTime: 200,
      local: {'age': 25},
      localTimes: {'age': 100},
    );
    expect(merged.fields, isEmpty);
  });
}

class _FailingPreferences implements SharedPreferences {
  final values = <String, Object>{
    'account_identifier': 'a@example.com',
    'meals': 'original meals',
  };
  final removed = <String>[];
  bool failWrites = true;

  @override
  Object? get(String key) => values[key];
  @override
  String? getString(String key) => values[key] as String?;
  @override
  bool containsKey(String key) => values.containsKey(key);
  @override
  Future<bool> setString(String key, String value) async {
    if (failWrites) return false;
    values[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    removed.add(key);
    values.remove(key);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
