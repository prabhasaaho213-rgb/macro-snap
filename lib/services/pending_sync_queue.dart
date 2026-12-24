import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:shared_preferences/shared_preferences.dart';

import 'account_partition.dart';
import 'crash_reporting.dart';
import 'firebase_identity.dart';
import 'meal_photo_sync.dart';
import 'meal_sync_service.dart';
import '../models/meal_record.dart';

/// Durable retry queue for cloud writes that failed.
///
/// The app's cloud backup used to be strictly fire-and-forget: `MealStore.add`
/// called [MealSyncService.syncMeal] without awaiting it and dropped the
/// result. A meal logged in a lift, on flaky data, or while the backend was
/// briefly down therefore lived ONLY on that phone, while the privacy policy
/// promises meals are "saved to the cloud automatically". Reinstalling then
/// lost them, with nothing on screen ever having said so.
///
/// This queue records the meal ids whose write did not land and replays them
/// later: after the next launch, whenever the app returns to the foreground,
/// and after a later write succeeds (a success is proof the network is back).
/// Entries live in prefs under the account partition, so switching accounts
/// neither drains nor mixes another account's pending work.
///
/// It also remembers which meal ids this device has successfully uploaded
/// ([isSynced]). That record is what makes remote deletions safe to apply:
/// a local meal can only be considered "deleted on another device" once we
/// know it really did reach the cloud once. Meals written before this bookkeeping
/// existed are never eligible for that prune, so an upgrade can never delete
/// anyone's history.
class PendingSyncQueue with WidgetsBindingObserver {
  PendingSyncQueue._();
  static final PendingSyncQueue instance = PendingSyncQueue._();

  /// Base prefs key for the pending map. Partitioned per account.
  static const String _pendingBase = 'pending_sync';

  /// Base prefs key for the ids this device has confirmed in the cloud.
  static const String _syncedBase = 'synced_meal_ids';
  static const String _photosBase = 'synced_photo_ids';

  /// How many confirmed ids are remembered. Each is a 36-char uuid, so this is
  /// roughly 18 KB of prefs — enough to cover months of logging, and bounded so
  /// the value can never grow without limit.
  static const int maxSyncedIds = 500;

  /// How long one drain may keep retrying before giving up for this attempt.
  /// A dead network fails fast; this only bounds a pathological backend.
  static const Duration drainBudget = Duration(seconds: 20);

  /// Supplies the meals of the active account. Wired once from `main()` so
  /// this service never has to import the store (and create an import cycle).
  List<MealRecord>? Function(String account)? mealSource;
  Future<void> Function()? retryAdditionalBackups;

  Completer<void>? _drainCompleter;
  bool _runAgain = false;
  bool _observing = false;
  Timer? _retryTimer;
  int _revision = 0;

  /// Serialises every read-modify-write of the queue and of the confirmed-id
  /// list. Both are stored as one JSON string / one string list in prefs, so
  /// two overlapping operations otherwise lose one another's writes — and the
  /// overlap is exactly the failure this queue exists for: a write that fails
  /// while a drain is running.
  Future<void> _lock = Future<void>.value();

  /// Runs [action] after every earlier critical section has finished. Actions
  /// must not call [_synchronized] again (that would deadlock on itself).
  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Starts replaying pending writes when the app returns to the foreground.
  /// Called once at startup; safe to call again.
  void start() {
    if (_observing) return;
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
    if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _startRetryTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _retryTimer?.cancel();
      _retryTimer = null;
      return;
    }
    _startRetryTimer();
    unawaited(drain());
  }

  void _startRetryTimer() {
    _retryTimer ??= Timer.periodic(
      const Duration(seconds: 45),
      (_) => unawaited(drain()),
    );
  }

  static Future<(SharedPreferences, String)> _partition([
    String? account,
  ]) async {
    final prefs = await SharedPreferences.getInstance();
    final suffix = AccountPartition.suffix(
      account ?? AccountPartition.activeFromPrefs(prefs),
    );
    return (prefs, suffix);
  }

  Future<Map<String, String>> _readPending([String? account]) async {
    try {
      final (prefs, suffix) = await _partition(account);
      final raw = prefs.getString(AccountPartition.key(_pendingBase, suffix));
      if (raw == null || raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final e in decoded.entries)
          if (e.value is String && e.key is String)
            e.key as String: e.value as String,
      };
    } catch (e, st) {
      logError('PendingSyncQueue._readPending', e, st);
      return {};
    }
  }

  Future<void> _writePending(
    Map<String, String> pending,
    String account,
  ) async {
    try {
      final (prefs, suffix) = await _partition(account);
      final key = AccountPartition.key(_pendingBase, suffix);
      if (pending.isEmpty) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, jsonEncode(pending));
      }
    } catch (e, st) {
      logError('PendingSyncQueue._writePending', e, st);
    }
  }

  /// Marks [mealId] as needing an upload (create or update).
  Future<void> enqueueUpsert(String mealId, {String? account}) =>
      _put(mealId, 'set', account);

  /// Marks [mealId] as needing a cloud delete.
  Future<void> enqueueDelete(String mealId, {String? account}) =>
      _put(mealId, 'del', account);

  Future<void> _put(String mealId, String op, String? account) async {
    if (mealId.isEmpty) return Future<void>.value();
    final prefs = await SharedPreferences.getInstance();
    final owner = account ?? AccountPartition.activeFromPrefs(prefs);
    // Locked: an unlocked read-modify-write could drop an entry that a drain
    // or another failing upload wrote in between.
    return _synchronized(() async {
      final pending = await _readPending(owner);
      // A delete always wins over a queued upload of the same id.
      if (pending[mealId]?.split(':').first == 'del' && op == 'set') return;
      pending[mealId] =
          '$op:${DateTime.now().microsecondsSinceEpoch}:${_revision++}';
      await _writePending(pending, owner);
    });
  }

  /// Gives an upgraded install a chance to back up still-retained photos.
  /// Existing queued edits and deletes always take priority.
  Future<void> enqueueExistingPhotos(
    String account,
    Iterable<MealRecord> meals,
  ) async {
    if (!await MealPhotoSyncService.enabled(account: account)) return;
    await _synchronized(() async {
      final (prefs, suffix) = await _partition(account);
      final backedUp =
          prefs
              .getStringList(AccountPartition.key(_photosBase, suffix))
              ?.toSet() ??
          {};
      final pending = await _readPending(account);
      var changed = false;
      for (final meal in meals) {
        if (meal.imagePath?.isNotEmpty != true ||
            backedUp.contains(meal.id) ||
            pending.containsKey(meal.id)) {
          continue;
        }
        pending[meal.id] = 'photo';
        changed = true;
      }
      if (changed) await _writePending(pending, account);
    });
  }

  /// The ids currently waiting to be replayed.
  Future<Set<String>> ids({String? account}) async => {
    for (final entry in (await _readPending(account)).entries)
      if (entry.value != 'photo') entry.key,
  };

  Future<Set<String>> pendingDeletes(String account) async => {
    for (final entry in (await _readPending(account)).entries)
      if (entry.value.split(':').first == 'del') entry.key,
  };

  /// The image cache is shared by the installation. Keep pending uploads
  /// from other signed-in partitions when the current account prunes it.
  Future<Set<String>> retainedPhotoIds() async {
    final prefs = await SharedPreferences.getInstance();
    final ids = <String>{};
    const prefix = '${_pendingBase}_';
    for (final key in prefs.getKeys().where((key) => key.startsWith(prefix))) {
      final suffix = key.substring(prefix.length);
      if (prefs.getBool(
            AccountPartition.key(MealPhotoSyncService.prefKey, suffix),
          ) ==
          false) {
        continue;
      }
      try {
        final pending = jsonDecode(prefs.getString(key) ?? '{}');
        if (pending is Map<String, dynamic>) {
          ids.addAll(
            pending.entries
                .where(
                  (entry) =>
                      entry.value is String &&
                      (entry.value as String).split(':').first != 'del',
                )
                .map((entry) => entry.key),
          );
        }
      } on FormatException {
        continue;
      }
    }
    return ids;
  }

  /// Whether anything is waiting right now (used by tests and the reconcile).
  Future<bool> get isEmpty async => (await _readPending()).isEmpty;

  /// Records that [mealId] is in the cloud. Called after a successful upload.
  Future<void> markSynced(String mealId, {String? account}) {
    if (mealId.isEmpty) return Future<void>.value();
    // Locked: markSynced and forget both rewrite the whole id list, and a drain
    // can interleave with an upload's confirmation.
    return _synchronized(() async {
      try {
        final (prefs, suffix) = await _partition(account);
        final key = AccountPartition.key(_syncedBase, suffix);
        final list = prefs.getStringList(key) ?? <String>[];
        if (list.contains(mealId)) return;
        list.add(mealId);
        // Keep the newest [maxSyncedIds]: the oldest confirmations stop
        // mattering long before they fall off the end of this window.
        final trimmed = list.length > maxSyncedIds
            ? list.sublist(list.length - maxSyncedIds)
            : list;
        await prefs.setStringList(key, trimmed);
      } catch (e, st) {
        logError('PendingSyncQueue.markSynced', e, st);
      }
    });
  }

  /// Whether this device has ever confirmed [mealId] in the cloud.
  Future<bool> isSynced(String mealId, {String? account}) async {
    try {
      final (prefs, suffix) = await _partition(account);
      final list =
          prefs.getStringList(AccountPartition.key(_syncedBase, suffix)) ??
          const <String>[];
      return list.contains(mealId);
    } catch (_) {
      return false;
    }
  }

  /// Forgets [mealId]'s confirmation — used once a meal is gone, so the list
  /// does not accumulate ids of meals that no longer exist anywhere.
  Future<void> forget(String mealId, {String? account}) {
    return _synchronized(() async {
      try {
        final (prefs, suffix) = await _partition(account);
        for (final base in [_syncedBase, _photosBase]) {
          final key = AccountPartition.key(base, suffix);
          final list = prefs.getStringList(key);
          if (list != null && list.remove(mealId)) {
            await prefs.setStringList(key, list);
          }
        }
      } catch (e, st) {
        logError('PendingSyncQueue.forget', e, st);
      }
    });
  }

  /// Replays every queued write. Safe to call repeatedly and concurrently: a
  /// second call while a drain is running is a no-op.
  ///
  /// Failed entries stay queued while independent entries can still sync.
  /// The drain budget bounds work when the device is offline.
  Future<void> drain() {
    final running = _drainCompleter;
    if (running != null) {
      _runAgain = true;
      return running.future;
    }
    final completed = Completer<void>();
    _drainCompleter = completed;
    return _runDrain(completed);
  }

  Future<void> _runDrain(Completer<void> completed) async {
    try {
      do {
        _runAgain = false;
        await _drainOnce();
      } while (_runAgain);
    } finally {
      _drainCompleter = null;
      completed.complete();
    }
  }

  Future<void> _drainOnce() async {
    try {
      // No signed-in account: leaving the queue untouched is correct, and it
      // is what lets those writes upload once an account is active again.
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      if (AccountPartition.suffix(account).isEmpty) return;
      final uid = await FirebaseIdentity.currentUid(account: account);
      if (uid == null || uid.isEmpty) return;
      unawaited(MealSyncService.retryAccountBackups());
      unawaited(retryAdditionalBackups?.call());
      final pending = await _readPending(account);
      if (pending.isEmpty) return;

      final meals = mealSource?.call(account);
      if (meals == null) return;
      final byId = {for (final m in meals) m.id: m};
      final started = DateTime.now();

      for (final entry in pending.entries) {
        if (AccountPartition.activeFromPrefs(prefs) != account) break;
        if (DateTime.now().difference(started) > drainBudget) break;
        final id = entry.key;
        try {
          final operation = entry.value.split(':').first;
          if (operation == 'del') {
            final ok = await MealSyncService.removeMeal(id, account: account);
            if (!ok) continue;
            if (!await MealPhotoSyncService.removeForMeal(id, uid: uid)) {
              continue;
            }
            await forget(id, account: account);
          } else {
            final meal = byId[id];
            if (meal != null) {
              if (operation != 'photo') {
                final ok = await MealSyncService.syncMeal(
                  meal,
                  account: account,
                );
                if (!ok) continue;
                await markSynced(id, account: account);
              }
              if (!await _backupPhoto(meal, account, uid)) continue;
            }
          }
          await _synchronized(() async {
            final current = await _readPending(account);
            if (current[id] != entry.value) return;
            current.remove(id);
            await _writePending(current, account);
          });
        } catch (e, st) {
          logError('PendingSyncQueue.entry', e, st);
          // Keep this entry queued and attempt the remaining independent writes.
        }
      }
    } catch (e, st) {
      logError('PendingSyncQueue.drain', e, st);
    }
  }

  Future<bool> _backupPhoto(MealRecord meal, String account, String uid) async {
    if (meal.imagePath?.isNotEmpty != true ||
        !await MealPhotoSyncService.enabled(account: account)) {
      return true;
    }
    final (prefs, suffix) = await _partition(account);
    final key = AccountPartition.key(_photosBase, suffix);
    if (prefs.getStringList(key)?.contains(meal.id) == true) return true;
    if (!await MealPhotoSyncService.uploadForMeal(
      meal,
      account: account,
      uid: uid,
    )) {
      return false;
    }
    await markPhotoSynced(meal.id, account: account);
    return true;
  }

  Future<void> markPhotoSynced(String mealId, {required String account}) =>
      _synchronized(() async {
        final (prefs, suffix) = await _partition(account);
        final key = AccountPartition.key(_photosBase, suffix);
        final ids = prefs.getStringList(key) ?? [];
        if (!ids.contains(mealId)) {
          await prefs.setStringList(key, [...ids, mealId]);
        }
      });

  /// Test seam: drops the in-memory guard so a test can run a second drain.
  @visibleForTesting
  void resetForTest() {
    _drainCompleter = null;
    _runAgain = false;
  }
}
