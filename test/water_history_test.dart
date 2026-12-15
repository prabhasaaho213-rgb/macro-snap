import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/water_history.dart';

void main() {
  final today = DateTime(2026, 12, 6);

  test('keeps a two-day clock-correction grace and removes invalid dates', () {
    final sanitized = WaterHistory.sanitize({
      '2026-12-06': 8,
      '2026-12-07': 7,
      '2026-12-08': 6,
      '2026-12-09': 5,
      '2025-01-01': 3,
      'not-a-date': 2,
      '2026-02-30': 1,
    }, now: today);

    expect(sanitized, {
      '2026-12-06': 8,
      '2026-12-07': 7,
      '2026-12-08': 6,
      '2025-01-01': 3,
    });
  });

  test('keeps 365 days current and archives older days without data loss', () {
    final water = <String, int>{};
    for (var age = 0; age <= 366; age++) {
      final day = today.subtract(Duration(days: age));
      water['${day.year}-${day.month.toString().padLeft(2, '0')}-'
              '${day.day.toString().padLeft(2, '0')}'] =
          age + 1;
    }
    for (var ahead = 1; ahead <= WaterHistory.futureGraceDays; ahead++) {
      final day = today.add(Duration(days: ahead));
      water['${day.year}-${day.month.toString().padLeft(2, '0')}-'
              '${day.day.toString().padLeft(2, '0')}'] =
          20 + ahead;
    }

    final partition = WaterHistory.partition(water, now: today);

    // 365 real days plus the two-day clock correction grace: still below the
    // Firestore rule's 400-key limit.
    expect(partition.current.length, 367);
    expect(partition.current.length, lessThanOrEqualTo(400));
    expect(
      partition.archivesByYear.values.fold<int>(0, (n, m) => n + m.length),
      2,
    );
    expect(
      partition.archivesByYear.values.expand((days) => days.keys),
      containsAll(['2025-12-06', '2025-12-05']),
    );

    final restored = <String, int>{
      ...partition.current,
      for (final year in partition.archivesByYear.values) ...year,
    };
    expect(restored, water);
  });

  test('an old local entry remains eligible for cloud archive and export', () {
    const oldDay = '2019-03-14';
    final partition = WaterHistory.partition({oldDay: 4}, now: today);

    expect(partition.current, isEmpty);
    expect(partition.archivesByYear['2019'], {oldDay: 4});
  });

  test('archive write cache skips unchanged years and isolates users', () {
    final cache = WaterHistoryArchiveWriteCache();
    final first = <String, Map<String, int>>{
      '2023': {'2023-04-01': 3},
      '2024': {'2024-05-02': 4},
    };

    expect(cache.archivesNeedingWrite('uid-a', first), first);
    cache.markWritten('uid-a', first);
    expect(cache.archivesNeedingWrite('uid-a', first), isEmpty);
    expect(cache.archivesNeedingWrite('uid-b', first), first);

    final oneYearChanged = <String, Map<String, int>>{
      ...first,
      '2024': {'2024-05-02': 4, '2024-05-03': 5},
    };
    expect(cache.archivesNeedingWrite('uid-a', oneYearChanged), {
      '2024': {'2024-05-02': 4, '2024-05-03': 5},
    });
    cache.markWritten('uid-a', {'2024': oneYearChanged['2024']!});
    expect(cache.archivesNeedingWrite('uid-a', oneYearChanged), isEmpty);
  });

  test('current water entry wins over duplicate data from an archive', () {
    expect(
      WaterHistory.mergeArchives(
        {'2025-12-06': 7, '2026-12-06': 8},
        [
          {'2025-12-06': 3, '2024-11-30': 2},
          {'2024-11-30': 5},
        ],
      ),
      {'2025-12-06': 7, '2026-12-06': 8, '2024-11-30': 2},
    );
  });
}
