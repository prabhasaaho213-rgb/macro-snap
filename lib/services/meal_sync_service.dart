import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/meal_record.dart';
import '../models/water_history.dart';
import 'account_backup_queue.dart';
import 'account_partition.dart';
import 'badge_merge.dart';
import 'crash_reporting.dart';
import 'diet_field_merge.dart';
import 'firebase_identity.dart';
import 'sync_status_service.dart';

/// Cloud Firestore storage for meals and structured account data.
///
/// Firestore is the storage layer: every meal, habit and water write lands
/// directly in Firestore, keyed by the Firebase Auth UID, so a reinstall or a
/// new device can restore these records directly. The app server owns the
/// separate image backups, payments, and scan limits.
///
/// Collection layout (matches docs/firestore-migration.md):
///   meals/{mealId}      — one doc per meal, uid field for security rules
///   habitData/{uid}     — one doc per user: habits[], waterLog{}, waterGoal
///
/// Guests (no Firebase Auth account) have no cloud storage and are skipped
/// silently — exactly like the old flow skipped `guest_*` identifiers.
///
/// The outcome of one restore read: the meals it brought back, and whether the
/// answer can be trusted as the account's COMPLETE cloud history.
///
/// A failed or partial read is not an error to the caller — the local copy is
/// still the primary one — but it must never be treated as "the cloud has
/// nothing else", because that is what a deletion sweep would act on.
@immutable
class CloudMeals {
  final List<MealRecord> meals;

  /// The read succeeded (as opposed to failing offline).
  final bool ok;

  /// [meals] is the whole account, not a truncated page.
  final bool complete;

  const CloudMeals({
    required this.meals,
    required this.ok,
    required this.complete,
  });

  const CloudMeals.unavailable()
    : meals = const [],
      ok = false,
      complete = false;
}

class MealSyncService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static final WaterHistoryArchiveWriteCache _waterArchiveWriteCache =
      WaterHistoryArchiveWriteCache();
  static final _backupQueue = AccountBackupQueue(_writeAccountBackup);

  static Future<String> _activeAccount() async {
    try {
      return AccountPartition.activeFromPrefs(
        await SharedPreferences.getInstance(),
      );
    } catch (_) {
      return '';
    }
  }

  static Future<void> retryAccountBackups() async =>
      _backupQueue.drain(await _activeAccount());

  static Future<bool> hasPendingBackup(String account, BackupSection section) =>
      _backupQueue.contains(account, section);

  static Future<bool> _writeAccountBackup(
    String account,
    BackupSection section,
    Map<String, dynamic> data,
  ) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (uid == null || uid.isEmpty || await _activeAccount() != account) {
      return false;
    }
    return switch (section) {
      BackupSection.habits => _writeHabits(
        uid,
        data['habits'] as List<dynamic>,
        _readWaterLog(data['waterLog']),
        (data['waterGoal'] as num).toInt(),
        waterUpdatedAt: _readWaterLog(data['waterUpdatedAt']),
        waterGoalUpdatedAt: (data['waterGoalUpdatedAt'] as num?)?.toInt() ?? 0,
        deletedHabits: _readWaterLog(data['deletedHabits']),
      ),
      BackupSection.recentFoods => _writeRecentFoods(
        uid,
        data['foods'] as List,
      ),
      BackupSection.preferences => _writePreferences(uid, data),
    };
  }

  /// Resolves the current Firebase Auth UID (see [FirebaseIdentity.currentUid]).
  static Future<String?> _uid() => FirebaseIdentity.currentUid();

  static bool _isGuestUid(String? uid) => uid == null || uid.isEmpty;

  /// The maximum number of documents in a single Firestore restore request.
  static const int restorePageSize = 600;

  // ─── Payload ceiling, mirrored from firestore.rules ─────────────────────
  //
  // `validMeal()` in firestore.rules REJECTS a meal whose name is over 80
  // bytes, calories are outside 0..10000, or a macro is outside 0..1000. A
  // rejected write fails on its own; inside a bulk batch it takes every other
  // operation in that batch down with it. Names come from the AI scan, so an
  // unusually long dish name was enough to break sync for the whole account.
  // The rules and these limits must stay in step.
  static const int _maxNameBytes = 80;
  static const int _maxServingBytes = 200;
  static const int _maxCategoryBytes = 40;
  static const int _maxCalories = 10000;
  static const double _maxMacro = 1000;

  /// Trims [text] and cuts it to at most [maxBytes] UTF-8 bytes.
  ///
  /// Rules measure string size in BYTES, so two emoji take 8, not 4 — a
  /// character count would still let a name of emoji through. The cut never
  /// lands in the middle of a multi-byte character, so the result is always
  /// valid UTF-8 and can be re-read by every restore path.
  @visibleForTesting
  static String clampText(String text, int maxBytes, {String fallback = ''}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return fallback;
    if (utf8.encode(trimmed).length <= maxBytes) return trimmed;
    final buffer = <int>[];
    for (final rune in trimmed.runes) {
      final bytes = utf8.encode(String.fromCharCode(rune));
      if (buffer.length + bytes.length > maxBytes) break;
      buffer.addAll(bytes);
    }
    final cut = utf8.decode(buffer).trim();
    return cut.isEmpty ? fallback : cut;
  }

  static double _clampMacro(double value) {
    if (value.isNaN || value.isInfinite) return 0;
    return value.clamp(0, _maxMacro).toDouble();
  }

  /// The document body written for [meal] — [MealRecord.toJson] with every
  /// value pulled back inside the limits firestore.rules enforces.
  ///
  /// Only the UPLOAD is clamped: the local record keeps the original numbers,
  /// so a restore on a new device brings back the clamped copy. That is a
  /// deliberate trade — one clamped meal is better than an account that
  /// cannot back up at all — and the clamp only bites on values no real food
  /// produces (a name over 80 bytes, 10,000+ kcal, a macro over 1 kg).
  @visibleForTesting
  static Map<String, dynamic> mealDoc(
    MealRecord meal,
    String uid, {
    int revision = 1,
  }) {
    // `imagePath` is a path inside THIS device's app storage. Uploaded, it was
    // dead weight every other device had to carry and a restore into a
    // directory that does not exist — so it never leaves the phone.
    final json = Map<String, dynamic>.from(meal.toJson())..remove('imagePath');
    json['updatedAt'] = meal.updatedAt.toUtc().toIso8601String();
    // Rules require an int: clamp() returns num, so convert back explicitly.
    final calories = meal.calories.clamp(0, _maxCalories).toInt();
    final doc = <String, dynamic>{
      ...json,
      'name': clampText(meal.name, _maxNameBytes, fallback: 'Meal'),
      'category': clampText(meal.category, _maxCategoryBytes),
      'serving': clampText(meal.serving, _maxServingBytes),
      'calories': calories,
      'protein': _clampMacro(meal.protein),
      'carbs': _clampMacro(meal.carbs),
      'fats': _clampMacro(meal.fats),
      'fiber': _clampMacro(meal.fiber),
      'uid': uid,
      'revision': revision,
    };
    // Meal writes use merge:true. An omitted nullable property therefore
    // leaves its old Firestore value untouched. Send delete transforms when a
    // record no longer has these optional values, so a restore cannot revive
    // stale serving-size or tastiness data from an earlier version of it.
    doc['tastiness'] = meal.tastiness ?? FieldValue.delete();
    doc['servingGrams'] = meal.servingGrams ?? FieldValue.delete();
    // `date` is an ISO-8601 string, well under the rule's 40-byte cap; trim it
    // defensively in case a malformed record ever reaches a write.
    doc['date'] = clampText(meal.date.toIso8601String(), 40, fallback: '');
    if ((doc['date'] as String).isEmpty) {
      doc['date'] = DateTime.now().toIso8601String();
    }
    return doc;
  }

  // ═══════════════════════════════════════════════════════════════
  // MEALS
  // ═══════════════════════════════════════════════════════════════

  /// Sync a single meal to Firestore (upsert by meal id).
  static Future<bool> syncMeal(MealRecord meal, {String? account}) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return false;
    final owner = uid!; // promoted: _isGuestUid only rejects null/empty
    try {
      final mealRef = _db.collection('meals').doc(meal.id);
      final tombstoneRef = _db
          .collection('mealTombstones')
          .doc(owner)
          .collection('meals')
          .doc(meal.id);
      await _db
          .runTransaction((transaction) async {
            final remote = await transaction.get(mealRef);
            final tombstone = await transaction.get(tombstoneRef);
            final localAt = meal.updatedAt.microsecondsSinceEpoch;
            final deletedAt = _timestampMillis(tombstone.data()?['deletedAt']);
            if (deletedAt * 1000 >= localAt && deletedAt > 0) return;
            final remoteAt = _timestampMicros(remote.data()?['updatedAt']);
            if (remote.exists && remoteAt >= localAt) return;
            final remoteRevision =
                (remote.data()?['revision'] as num?)?.toInt() ?? 0;
            transaction.set(
              mealRef,
              mealDoc(meal, owner, revision: remoteRevision + 1),
              SetOptions(merge: true),
            );
            if (tombstone.exists) transaction.delete(tombstoneRef);
          })
          .timeout(const Duration(seconds: 12));
      SyncStatusService.instance.reportSuccess();
      return true;
    } catch (e, st) {
      logError('MealSyncService.syncMeal', e, st);
      SyncStatusService.instance.reportFailure('Meal sync failed');
      return false;
    }
  }

  /// Remove a meal from Firestore.
  static Future<bool> removeMeal(String mealId, {String? account}) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return false;
    try {
      final mealRef = _db.collection('meals').doc(mealId);
      final owner = uid!;
      final tombstoneRef = _db
          .collection('mealTombstones')
          .doc(owner)
          .collection('meals')
          .doc(mealId);
      await _db
          .runTransaction((transaction) async {
            final previous = await transaction.get(tombstoneRef);
            final meal = await transaction.get(mealRef);
            final deletedAt = DateTime.now().millisecondsSinceEpoch;
            final oldDeletedAt = _timestampMillis(
              previous.data()?['deletedAt'],
            );
            transaction.set(tombstoneRef, {
              'uid': owner,
              'deletedAt': max(deletedAt, oldDeletedAt),
            });
            if (meal.exists) transaction.delete(mealRef);
          })
          .timeout(const Duration(seconds: 12));
      SyncStatusService.instance.reportSuccess();
      return true;
    } catch (e, st) {
      logError('MealSyncService.removeMeal', e, st);
      SyncStatusService.instance.reportFailure('Meal remove failed');
      return false;
    }
  }

  /// Confirms a deletion observed in a complete restore. A meal may have
  /// been restored on another device since that read, so never delete it here.
  static Future<bool> recordRemoteMealDeletion(
    String mealId, {
    String? account,
  }) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return false;
    try {
      final owner = uid!;
      final mealRef = _db.collection('meals').doc(mealId);
      final marker = _db
          .collection('mealTombstones')
          .doc(owner)
          .collection('meals')
          .doc(mealId);
      return await _db
          .runTransaction((tx) async {
            final meal = await tx.get(mealRef);
            final tombstone = await tx.get(marker);
            if (meal.exists) return false;
            if (!tombstone.exists) {
              tx.set(marker, {
                'uid': owner,
                'deletedAt': DateTime.now().millisecondsSinceEpoch,
              });
            }
            return true;
          })
          .timeout(const Duration(seconds: 12));
    } catch (e, st) {
      logError('MealSyncService.recordRemoteMealDeletion', e, st);
      return false;
    }
  }

  /// Fetch the signed-in user's meals, reporting whether the read succeeded and
  /// whether it was complete (see [restorePageSize]).
  ///
  /// Normalizes both app-written docs (ISO-string `date`, explicit `id`) and
  /// backend/backfill-written docs (Timestamp `date`, no `id` field) so old
  /// cloud data reads cleanly after the migration.
  static Future<List<MealRecord>> fetchMeals() async =>
      (await fetchMealsDetailed()).meals;

  /// [fetchMeals] with the completeness signal the reconcile needs.
  static Future<CloudMeals> fetchMealsDetailed() async {
    final uid = await _uid();
    if (_isGuestUid(uid)) return const CloudMeals.unavailable();
    final query = _db
        .collection('meals')
        .where('uid', isEqualTo: uid)
        .orderBy('date', descending: true);
    final result = await readMealRestorePages(
      fetch: (QueryDocumentSnapshot<Map<String, dynamic>>? cursor) async {
        final page =
            await (cursor == null ? query : query.startAfterDocument(cursor))
                .limit(restorePageSize)
                .get(const GetOptions(source: Source.server))
                .timeout(const Duration(seconds: 15));
        return (
          documents: page.docs,
          authoritative:
              !page.metadata.isFromCache && !page.metadata.hasPendingWrites,
        );
      },
      decode: _mealFromDoc,
    );
    if (result.complete) {
      SyncStatusService.instance.reportSuccess();
    } else {
      SyncStatusService.instance.reportFailure(
        'Meal history restore incomplete',
      );
    }
    return result;
  }

  @visibleForTesting
  static Future<CloudMeals> readMealRestorePages<T>({
    required Future<({List<T> documents, bool authoritative})> Function(T?)
    fetch,
    required MealRecord Function(T) decode,
    int pageSize = restorePageSize,
  }) async {
    final mealsById = <String, MealRecord>{};
    T? cursor;
    var readAnyPage = false;
    var complete = true;

    try {
      while (true) {
        final page = await fetch(cursor);
        readAnyPage = true;
        complete = complete && page.authoritative;
        for (final document in page.documents) {
          try {
            final meal = decode(document);
            mealsById.putIfAbsent(meal.id, () => meal);
          } catch (e, st) {
            // A malformed record may still exist remotely. Do not use this
            // result to delete any local meals.
            complete = false;
            logError('MealSyncService.decodeRestoreMeal', e, st);
          }
        }
        if (page.documents.length < pageSize) break;
        cursor = page.documents.last;
      }
    } catch (e, st) {
      // Successfully decoded pages are still useful if a later request fails.
      complete = false;
      logError('MealSyncService.fetchMeals', e, st);
    }
    final meals = mealsById.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return CloudMeals(meals: meals, ok: readAnyPage, complete: complete);
  }

  static MealRecord _mealFromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return mealFromMap(Map<String, dynamic>.from(doc.data()), doc.id);
  }

  /// Converts a Firestore meal doc map into a [MealRecord], normalizing both
  /// app-written docs (ISO-string `date`, explicit `id` field) and
  /// backend/backfill-written docs (Firestore [Timestamp] `date`, no `id`
  /// field, possible null optional strings) so old cloud data reads cleanly
  /// after the migration. Exposed for testing; prefer [_mealFromDoc] when a
  /// snapshot is available.
  @visibleForTesting
  static MealRecord mealFromMap(Map<String, dynamic> data, String docId) {
    final normalized = Map<String, dynamic>.from(data);
    normalized['id'] = normalized['id'] ?? docId;
    final date = normalized['date'];
    if (date is Timestamp) {
      normalized['date'] = date.toDate().toIso8601String();
    } else if (date is DateTime) {
      normalized['date'] = date.toIso8601String();
    }
    final updatedAt = normalized['updatedAt'];
    if (updatedAt is Timestamp) {
      normalized['updatedAt'] = updatedAt.toDate().toIso8601String();
    } else if (updatedAt is DateTime) {
      normalized['updatedAt'] = updatedAt.toIso8601String();
    }
    return MealRecord.fromJson(normalized);
  }

  static int _timestampMillis(Object? value) {
    if (value is Timestamp) return value.millisecondsSinceEpoch;
    if (value is DateTime) return value.millisecondsSinceEpoch;
    if (value is num) return value.toInt();
    if (value is String) {
      return DateTime.tryParse(value)?.millisecondsSinceEpoch ?? 0;
    }
    return 0;
  }

  static int _timestampMicros(Object? value) {
    if (value is Timestamp) return value.microsecondsSinceEpoch;
    if (value is DateTime) return value.microsecondsSinceEpoch;
    if (value is num) return value.toInt() * 1000;
    if (value is String) {
      return DateTime.tryParse(value)?.microsecondsSinceEpoch ?? 0;
    }
    return 0;
  }

  // ═══════════════════════════════════════════════════════════════
  // HABITS & WATER
  // ═══════════════════════════════════════════════════════════════

  /// Sync habits and the current water window to the user document. Older
  /// water days are stored in year-sized subcollection docs, so the complete
  /// history remains restorable without growing `waterLog` past its rule cap.
  static Future<bool> syncHabits({
    required List<Map<String, dynamic>> habitsJson,
    required Map<String, int> waterLog,
    required int waterGoal,
    Map<String, int> waterUpdatedAt = const {},
    int waterGoalUpdatedAt = 0,
    Map<String, int> deletedHabits = const {},
    String? account,
  }) async => _backupQueue
      .save(account ?? await _activeAccount(), BackupSection.habits, {
        'habits': habitsJson,
        'waterLog': waterLog,
        'waterGoal': waterGoal,
        'waterUpdatedAt': waterUpdatedAt,
        'waterGoalUpdatedAt': waterGoalUpdatedAt,
        'deletedHabits': deletedHabits,
      });

  static Future<bool> _writeHabits(
    String userId,
    List<dynamic> habitsJson,
    Map<String, int> waterLog,
    int waterGoal, {
    required Map<String, int> waterUpdatedAt,
    required int waterGoalUpdatedAt,
    required Map<String, int> deletedHabits,
  }) async {
    try {
      final ref = _db.collection('habitData').doc(userId);
      final water = WaterHistory.partition(waterLog);
      final currentWaterUpdatedAt = {
        for (final day in water.current.keys)
          if (waterUpdatedAt[day] != null) day: waterUpdatedAt[day]!,
      };
      final parentData = <String, dynamic>{
        'habits': habitsJson,
        'habitsUpdatedAt': _latestHabitTimestamp(habitsJson),
        'waterLog': water.current,
        'waterUpdatedAt': currentWaterUpdatedAt,
        'waterGoal': waterGoal,
        'waterGoalUpdatedAt': waterGoalUpdatedAt,
        'deletedHabits': deletedHabits,
        'updatedAt': DateTime.now(),
      };
      await _db
          .runTransaction((transaction) async {
            final remote = await transaction.get(ref);
            final remoteData = remote.data() ?? const <String, dynamic>{};
            final merged = mergeHabitBackup(parentData, remoteData);
            // A legacy remote parent can contain more than the rolling window.
            // Archive the *merged* days before removing them from the parent.
            final mergedWater = WaterHistory.partition(
              _readWaterLog(merged['waterLog']),
            );
            final times = _readWaterLog(merged['waterUpdatedAt']);
            final archives = <String, Map<String, int>>{
              ..._waterArchiveWriteCache.archivesNeedingWrite(
                userId,
                water.archivesByYear,
                updatedAt: waterUpdatedAt,
              ),
            };
            for (final archive in mergedWater.archivesByYear.entries) {
              archives[archive.key] = {
                ...?archives[archive.key],
                ...archive.value,
              };
            }
            final archiveWrites =
                <
                  DocumentReference<Map<String, dynamic>>,
                  Map<String, dynamic>
                >{};
            for (final archive in archives.entries) {
              final archiveRef = ref
                  .collection('waterHistory')
                  .doc(archive.key);
              final snap = await transaction.get(archiveRef);
              final data = snap.data() ?? const <String, dynamic>{};
              final days = _readWaterLog(data['days']);
              final oldTimes = _readWaterLog(data['dayUpdatedAt']);
              final combined = _mergeWater(
                archive.value,
                {
                  for (final day in archive.value.keys)
                    if (times[day] != null || waterUpdatedAt[day] != null)
                      day: times[day] ?? waterUpdatedAt[day]!,
                },
                days,
                oldTimes,
                remoteFallbackAt: _timestampMillis(data['updatedAt']),
              );
              if (!_sameIntMap(combined.values, days) ||
                  !_sameIntMap(combined.updatedAt, oldTimes)) {
                archiveWrites[archiveRef] = {
                  'days': combined.values,
                  'dayUpdatedAt': combined.updatedAt,
                  'updatedAt': FieldValue.serverTimestamp(),
                };
              }
            }
            merged['waterLog'] = mergedWater.current;
            merged['waterUpdatedAt'] = {
              for (final day in mergedWater.current.keys)
                if (times[day] != null) day: times[day]!,
            };
            final remoteHabitsAt =
                (remoteData['habitsUpdatedAt'] as num?)?.toInt() ?? 0;
            merged['habitsUpdatedAt'] = max(
              _latestHabitTimestamp(
                merged['habits'] as List<dynamic>? ?? const [],
              ),
              remoteHabitsAt + 1,
            );
            merged['updatedAt'] = DateTime.now();
            for (final entry in archiveWrites.entries) {
              transaction.set(entry.key, entry.value);
            }
            transaction.set(ref, merged);
          })
          .timeout(const Duration(seconds: 12));

      _waterArchiveWriteCache.markWritten(
        userId,
        water.archivesByYear,
        updatedAt: waterUpdatedAt,
      );
      SyncStatusService.instance.reportSuccess();
      return true;
    } catch (e, st) {
      // Habit sync failing used to print and vanish, so a user whose habits
      // stopped backing up left no trace anywhere. It is a real failure with a
      // user-visible consequence, so it goes to Crashlytics.
      logError('MealSyncService.syncHabits', e, st);
      SyncStatusService.instance.reportFailure('Habit sync failed');
      return false;
    }
  }

  static int _latestHabitTimestamp(List<dynamic> records) {
    var latest = 0;
    for (final record in records) {
      if (record is! Map) continue;
      final value = record['updatedAt'];
      final timestamp = value is num
          ? value.toInt()
          : DateTime.tryParse(
                  value?.toString() ?? '',
                )?.millisecondsSinceEpoch ??
                0;
      if (timestamp > latest) latest = timestamp;
    }
    return latest;
  }

  /// Fetch habits + the complete water history from Firestore.
  /// Returns a map with 'habits', 'waterLog', 'waterGoal' keys, or null when
  /// the user has never backed up (or on failure).
  static Future<Map<String, dynamic>?> fetchHabits({String? account}) async =>
      (await fetchHabitsBackup(account: account)).data;

  static Future<({bool available, Map<String, dynamic>? data})>
  fetchHabitsBackup({String? account}) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return (available: false, data: null);
    try {
      final ref = _db.collection('habitData').doc(uid);
      final doc = await ref
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      final archive = await ref
          .collection('waterHistory')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      if (!doc.exists && archive.docs.isEmpty) {
        return (available: true, data: null);
      }
      final data = doc.data() ?? const <String, dynamic>{};
      var waterLog = _readWaterLog(data['waterLog']);
      var waterUpdatedAt = _readWaterLog(data['waterUpdatedAt']);
      final rootUpdatedAt = _timestampMillis(data['updatedAt']);
      for (final yearDoc in archive.docs) {
        final yearData = yearDoc.data();
        final merged = _mergeWater(
          waterLog,
          waterUpdatedAt,
          _readWaterLog(yearData['days']),
          _readWaterLog(yearData['dayUpdatedAt']),
          remoteFallbackAt: _timestampMillis(yearData['updatedAt']),
          localFallbackAt: rootUpdatedAt,
        );
        waterLog = merged.values;
        waterUpdatedAt = merged.updatedAt;
      }
      SyncStatusService.instance.reportSuccess();
      return (
        available: true,
        data: {
          'habits':
              (data['habits'] as List?)?.cast<Map<String, dynamic>>() ?? [],
          'waterLog': waterLog,
          'waterUpdatedAt': waterUpdatedAt,
          'waterGoal': (data['waterGoal'] as num?)?.toInt() ?? 8,
          'waterGoalUpdatedAt':
              (data['waterGoalUpdatedAt'] as num?)?.toInt() ?? rootUpdatedAt,
          'deletedHabits': _readWaterLog(data['deletedHabits']),
        },
      );
    } catch (e, st) {
      logError('MealSyncService.fetchHabits', e, st);
      SyncStatusService.instance.reportFailure('Habit restore failed');
      return (available: false, data: null);
    }
  }

  static Map<String, int> _readWaterLog(Object? value) {
    if (value is! Map) return <String, int>{};
    final result = <String, int>{};
    value.forEach((key, amount) {
      if (key is String && amount is num) result[key] = amount.toInt();
    });
    return result;
  }

  static bool _sameIntMap(Map<String, int> left, Map<String, int> right) {
    if (left.length != right.length) return false;
    return left.entries.every((entry) => right[entry.key] == entry.value);
  }

  @visibleForTesting
  static Map<String, dynamic> mergeHabitBackup(
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) {
    final localDeleted = _readWaterLog(local['deletedHabits']);
    final remoteDeleted = _readWaterLog(remote['deletedHabits']);
    final tombstones = <String, int>{
      for (final id in {...localDeleted.keys, ...remoteDeleted.keys})
        id: max(localDeleted[id] ?? 0, remoteDeleted[id] ?? 0),
    };
    final deleted = tombstones.length <= 400
        ? tombstones
        : (tombstones.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value)))
              .take(400)
              .fold<Map<String, int>>({}, (map, entry) {
                map[entry.key] = entry.value;
                return map;
              });
    final habitsById = <String, Map<String, dynamic>>{};
    for (final value in (remote['habits'] as List? ?? const [])) {
      if (value is Map && value['id'] is String) {
        habitsById[value['id'] as String] = Map<String, dynamic>.from(value);
      }
    }
    for (final value in (local['habits'] as List? ?? const [])) {
      if (value is! Map || value['id'] is! String) continue;
      final habit = Map<String, dynamic>.from(value);
      final id = habit['id'] as String;
      final current = habitsById[id];
      if (current == null ||
          _habitTimestamp(habit) > _habitTimestamp(current)) {
        habitsById[id] = habit;
      }
    }
    final habits =
        habitsById.values
            .where(
              (habit) => (deleted[habit['id']] ?? 0) < _habitTimestamp(habit),
            )
            .toList()
          ..sort(
            (a, b) => ((a['order'] as num?)?.toInt() ?? 0).compareTo(
              (b['order'] as num?)?.toInt() ?? 0,
            ),
          );
    final water = _mergeWater(
      _readWaterLog(local['waterLog']),
      _readWaterLog(local['waterUpdatedAt']),
      _readWaterLog(remote['waterLog']),
      _readWaterLog(remote['waterUpdatedAt']),
      localFallbackAt: _timestampMillis(local['updatedAt']),
      remoteFallbackAt: _timestampMillis(remote['updatedAt']),
    );
    final localGoalAt =
        (local['waterGoalUpdatedAt'] as num?)?.toInt() ??
        _timestampMillis(local['updatedAt']);
    final remoteGoalAt =
        (remote['waterGoalUpdatedAt'] as num?)?.toInt() ??
        _timestampMillis(remote['updatedAt']);
    final useLocalGoal = localGoalAt > remoteGoalAt;
    return {
      'habits': habits,
      'waterLog': water.values,
      'waterUpdatedAt': water.updatedAt,
      'waterGoal': useLocalGoal
          ? (local['waterGoal'] as num?)?.toInt() ?? 8
          : (remote['waterGoal'] as num?)?.toInt() ?? 8,
      'waterGoalUpdatedAt': useLocalGoal ? localGoalAt : remoteGoalAt,
      'deletedHabits': deleted,
    };
  }

  static int _habitTimestamp(Map<String, dynamic> habit) =>
      _timestampMillis(habit['updatedAt']).toInt() > 0
      ? _timestampMillis(habit['updatedAt'])
      : _timestampMillis(habit['createdAt']);

  static ({Map<String, int> values, Map<String, int> updatedAt}) _mergeWater(
    Map<String, int> local,
    Map<String, int> localTimes,
    Map<String, int> remote,
    Map<String, int> remoteTimes, {
    int localFallbackAt = 0,
    int remoteFallbackAt = 0,
  }) {
    final values = <String, int>{};
    final updatedAt = <String, int>{};
    for (final day in {...local.keys, ...remote.keys}) {
      final localAt = localTimes[day] ?? localFallbackAt;
      final remoteAt = remoteTimes[day] ?? remoteFallbackAt;
      final useRemote =
          remote.containsKey(day) &&
          (!local.containsKey(day) || remoteAt >= localAt);
      final hasVersion = localAt > 0 || remoteAt > 0;
      values[day] =
          !hasVersion && local.containsKey(day) && remote.containsKey(day)
          ? max(local[day]!, remote[day]!)
          : useRemote
          ? (remote[day] ?? 0)
          : (local[day] ?? remote[day] ?? 0);
      final stamp = useRemote ? remoteAt : localAt;
      if (stamp > 0) updatedAt[day] = stamp;
    }
    return (values: values, updatedAt: updatedAt);
  }

  // ═══════════════════════════════════════════════════════════════
  // DIET PROFILE
  // ═══════════════════════════════════════════════════════════════

  /// Sync diet profile to Firestore.
  static Future<bool> syncDietProfile(
    Map<String, dynamic> profileJson, {
    required String account,
    Map<String, int> fieldTimes = const {},
  }) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return false;
    try {
      final ref = _db.collection('dietProfiles').doc(uid);
      await _db.runTransaction((tx) async {
        final existing = (await tx.get(ref)).data() ?? <String, dynamic>{};
        final rawTimes = existing['fieldUpdatedAt'];
        final times = <String, int>{
          if (rawTimes is Map)
            for (final entry in rawTimes.entries)
              if (entry.key is String && entry.value is num)
                entry.key as String: (entry.value as num).toInt(),
        };
        final merged = mergeDietFields(
          remote: existing,
          remoteTimes: times,
          legacyTime: _timestampMicros(existing['updatedAt']),
          local: profileJson,
          localTimes: fieldTimes,
        );
        if (merged.fields.isNotEmpty) {
          tx.set(ref, {
            ...merged.fields,
            'uid': uid,
            'updatedAt': FieldValue.serverTimestamp(),
            'fieldUpdatedAt': merged.times,
          }, SetOptions(merge: true));
        }
      });
      SyncStatusService.instance.reportSuccess();
      return true;
    } catch (e, st) {
      logError('MealSyncService.syncDietProfile', e, st);
      SyncStatusService.instance.reportFailure('Diet profile sync failed');
      return false;
    }
  }

  /// A failed read must stay distinct from a confirmed missing profile.
  static Future<({bool available, Map<String, dynamic>? data})>
  fetchDietProfile({required String account}) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return (available: false, data: null);
    try {
      final doc = await _db
          .collection('dietProfiles')
          .doc(uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      SyncStatusService.instance.reportSuccess();
      return (available: true, data: doc.data());
    } catch (e, st) {
      logError('MealSyncService.fetchDietProfile', e, st);
      SyncStatusService.instance.reportFailure('Diet profile restore failed');
      return (available: false, data: null);
    }
  }

  /// Merge the private weight log alongside the profile so reinstalling can
  /// restore the trend without needing a new Firestore collection or rule.
  static Future<List<Map<String, dynamic>>?> mergeWeightHistory({
    required String account,
    required List<Map<String, dynamic>> local,
    required int limit,
    Map<String, dynamic>? reading,
  }) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return null;
    final doc = _db.collection('dietProfiles').doc(uid);
    try {
      return await _db
          .runTransaction((transaction) async {
            final snapshot = await transaction.get(doc);
            final raw = snapshot.data()?['weightHistory'];
            final remote = raw is List
                ? raw.whereType<Map<String, dynamic>>().toList()
                : <Map<String, dynamic>>[];
            final byDay = <String, Map<String, dynamic>>{};
            for (final entry in [...local, ...remote, ?reading]) {
              final date = entry['date'];
              final kg = entry['kg'];
              if (date is! String || kg is! num || kg <= 0) continue;
              final day = DateTime.tryParse(
                date,
              )?.toIso8601String().split('T').first;
              if (day == null) continue;
              final previous = byDay[day];
              if (previous != null) {
                final seeded = entry['seeded'] == true;
                final previousSeeded = previous['seeded'] == true;
                if (seeded && !previousSeeded) continue;
                final recordedAt = entry['recordedAt'];
                final previousAt = previous['recordedAt'];
                if (seeded == previousSeeded &&
                    previousAt is num &&
                    (recordedAt is! num || recordedAt < previousAt)) {
                  continue;
                }
              }
              byDay[day] = entry;
            }
            final days = byDay.keys.toList()..sort();
            final merged = days.reversed
                .take(limit)
                .toList()
                .reversed
                .map((day) => byDay[day]!)
                .toList();
            if (local.isNotEmpty || reading != null) {
              transaction.set(doc, {
                'weightHistory': merged,
              }, SetOptions(merge: true));
            }
            return merged;
          })
          .timeout(const Duration(seconds: 12));
    } catch (e, st) {
      logError('MealSyncService.mergeWeightHistory', e, st);
      return null;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // RECENT FOODS
  // ═══════════════════════════════════════════════════════════════

  /// Sync recent foods list to Firestore.
  static Future<bool> syncRecentFoods(
    List<Map<String, dynamic>> foodsJson, {
    String? account,
  }) async => _backupQueue.save(
    account ?? await _activeAccount(),
    BackupSection.recentFoods,
    {'foods': foodsJson},
  );

  static Future<bool> _writeRecentFoods(String uid, List<dynamic> foods) async {
    try {
      await _db
          .collection('recentFoods')
          .doc(uid)
          .set({'foods': foods, 'updatedAt': DateTime.now()})
          .timeout(const Duration(seconds: 12));
      SyncStatusService.instance.reportSuccess();
      return true;
    } catch (e, st) {
      logError('MealSyncService.syncRecentFoods', e, st);
      SyncStatusService.instance.reportFailure('Recent foods sync failed');
      return false;
    }
  }

  /// Fetch recent foods from Firestore.
  static Future<List<Map<String, dynamic>>?> fetchRecentFoods({
    String? account,
  }) async => (await fetchRecentFoodsBackup(account: account)).data;

  static Future<({bool available, List<Map<String, dynamic>>? data})>
  fetchRecentFoodsBackup({String? account}) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return (available: false, data: null);
    try {
      final doc = await _db
          .collection('recentFoods')
          .doc(uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      if (!doc.exists) return (available: true, data: null);
      final data = doc.data();
      SyncStatusService.instance.reportSuccess();
      return (
        available: true,
        data: (data?['foods'] as List?)?.cast<Map<String, dynamic>>(),
      );
    } catch (e, st) {
      logError('MealSyncService.fetchRecentFoods', e, st);
      SyncStatusService.instance.reportFailure('Recent foods restore failed');
      return (available: false, data: null);
    }
  }

  // USER PREFERENCES (theme, name, etc.)
  // ═══════════════════════════════════════════════════════════════

  /// Sync user preferences (theme, name, etc.) to Firestore.
  static Future<bool> syncPreferences(
    Map<String, dynamic> prefs, {
    String? account,
  }) async => _backupQueue.save(
    account ?? await _activeAccount(),
    BackupSection.preferences,
    prefs,
  );

  static Future<bool> _writePreferences(
    String uid,
    Map<String, dynamic> prefs,
  ) async {
    try {
      // MERGE, not replace: a plain set() writes exactly these keys and drops
      // every other preference on the document. Adding `streakDates` to this
      // call would otherwise have deleted the user's saved name.
      final ref = _db.collection('userPreferences').doc(uid);
      if (prefs.containsKey('badges')) {
        await _db
            .runTransaction((tx) async {
              final current = await tx.get(ref);
              tx.set(ref, {
                ...prefs,
                'badges': mergeBadgeJson(
                  current.data()?['badges'],
                  prefs['badges'],
                ),
                'uid': uid,
                'updatedAt': DateTime.now(),
              }, SetOptions(merge: true));
            })
            .timeout(const Duration(seconds: 12));
      } else {
        await ref
            .set({
              ...prefs,
              'uid': uid,
              'updatedAt': DateTime.now(),
            }, SetOptions(merge: true))
            .timeout(const Duration(seconds: 12));
      }
      SyncStatusService.instance.reportSuccess();
      return true;
    } catch (e, st) {
      logError('MealSyncService.syncPreferences', e, st);
      SyncStatusService.instance.reportFailure('Preferences sync failed');
      return false;
    }
  }

  /// Fetch user preferences from Firestore.
  static Future<Map<String, dynamic>?> fetchPreferences({
    String? account,
  }) async => (await fetchPreferencesBackup(account: account)).data;

  static Future<({bool available, Map<String, dynamic>? data})>
  fetchPreferencesBackup({String? account}) async {
    final uid = await FirebaseIdentity.currentUid(account: account);
    if (_isGuestUid(uid)) return (available: false, data: null);
    try {
      final doc = await _db
          .collection('userPreferences')
          .doc(uid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15));
      if (!doc.exists) return (available: true, data: null);
      SyncStatusService.instance.reportSuccess();
      return (available: true, data: doc.data());
    } catch (e, st) {
      logError('MealSyncService.fetchPreferences', e, st);
      SyncStatusService.instance.reportFailure('Preferences restore failed');
      return (available: false, data: null);
    }
  }
}
