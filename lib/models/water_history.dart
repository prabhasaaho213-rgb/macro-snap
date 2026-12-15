import 'dart:convert';

import 'habit.dart';

/// Splits a complete local water history into a bounded current window and
/// year-sized cloud archive documents. Older water data stays available for
/// account export and for restore on a new device.
class WaterHistoryPartition {
  final Map<String, int> current;
  final Map<String, Map<String, int>> archivesByYear;

  const WaterHistoryPartition({
    required this.current,
    required this.archivesByYear,
  });
}

class WaterHistory {
  WaterHistory._();

  /// Today's date plus the previous 364 days fits in the main habit document.
  static const int currentWindowDays = 365;

  /// Allow a small clock/time-zone correction without deleting a just-logged
  /// entry. The main map still remains far below Firestore's 400-key cap.
  static const int futureGraceDays = 2;

  /// Remove invalid keys and implausibly distant future entries, while keeping
  /// all historical days locally. Old entries are archived to Firestore rather
  /// than discarded.
  static Map<String, int> sanitize(Map<String, int> source, {DateTime? now}) {
    final today = dayOnly(now ?? DateTime.now());
    final lastAllowedDay = today.add(const Duration(days: futureGraceDays));
    final sanitized = <String, int>{};

    for (final entry in source.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null || dateKey(parsed) != entry.key) continue;
      final day = dayOnly(parsed);
      if (day.isAfter(lastAllowedDay)) continue;
      sanitized[entry.key] = entry.value;
    }
    return sanitized;
  }

  /// Returns a recent map for `habitData/{uid}` and maps of older days keyed
  /// by year for `habitData/{uid}/waterHistory/{year}`.
  static WaterHistoryPartition partition(
    Map<String, int> source, {
    DateTime? now,
  }) {
    final today = dayOnly(now ?? DateTime.now());
    final firstCurrentDay = today.subtract(
      const Duration(days: currentWindowDays - 1),
    );
    final sanitized = sanitize(source, now: today);
    final current = <String, int>{};
    final archives = <String, Map<String, int>>{};

    for (final entry in sanitized.entries) {
      final day = DateTime.parse(entry.key);
      if (!dayOnly(day).isBefore(firstCurrentDay)) {
        current[entry.key] = entry.value;
      } else {
        final year = day.year.toString();
        (archives[year] ??= <String, int>{})[entry.key] = entry.value;
      }
    }

    return WaterHistoryPartition(current: current, archivesByYear: archives);
  }

  /// Combines the main document with archived years while giving the current
  /// rolling window precedence for any duplicate date.
  static Map<String, int> mergeArchives(
    Map<String, int> current,
    Iterable<Map<String, int>> archives,
  ) {
    final merged = Map<String, int>.from(current);
    for (final archive in archives) {
      for (final entry in archive.entries) {
        merged.putIfAbsent(entry.key, () => entry.value);
      }
    }
    return merged;
  }
}

/// Remembers the last successfully uploaded content for each user's archive
/// year, so ordinary habit and water syncs do not rewrite unchanged history.
class WaterHistoryArchiveWriteCache {
  final Map<String, String> _fingerprints = <String, String>{};

  Map<String, Map<String, int>> archivesNeedingWrite(
    String uid,
    Map<String, Map<String, int>> archivesByYear, {
    Map<String, int> updatedAt = const {},
  }) {
    return Map.fromEntries(
      archivesByYear.entries.where((archive) {
        final key = _cacheKey(uid, archive.key);
        return _fingerprints[key] !=
            _fingerprint(archive.value, updatedAt: updatedAt);
      }),
    );
  }

  /// Call only after Firestore confirms the corresponding writes.
  void markWritten(
    String uid,
    Map<String, Map<String, int>> archivesByYear, {
    Map<String, int> updatedAt = const {},
  }) {
    for (final archive in archivesByYear.entries) {
      _fingerprints[_cacheKey(uid, archive.key)] = _fingerprint(
        archive.value,
        updatedAt: updatedAt,
      );
    }
  }

  static String _cacheKey(String uid, String year) => '$uid/$year';

  // JSON of sorted key/value pairs is a deterministic, collision-free content
  // fingerprint for the small archive maps (unlike String.hashCode).
  static String _fingerprint(
    Map<String, int> days, {
    Map<String, int> updatedAt = const {},
  }) {
    final keys = days.keys.toList()..sort();
    return jsonEncode([
      for (final key in keys) [key, days[key], updatedAt[key] ?? 0],
    ]);
  }
}
