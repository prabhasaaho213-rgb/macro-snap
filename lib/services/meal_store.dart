import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:io';

import '../models/meal_record.dart';
import 'account_partition.dart';
import 'badge_service.dart';
import 'in_app_review_service.dart';
import 'meal_image_store.dart';
import 'meal_merge.dart';
import 'meal_photo_sync.dart';
import 'meal_sync_service.dart';
import 'pending_sync_queue.dart';
import 'crash_reporting.dart';

// Large histories are decoded and encoded off the UI isolate. Small snapshots
// stay on the current isolate to avoid the overhead of starting another one.
({List<MealRecord> meals, int skipped}) _decodeMealSnapshot(String raw) {
  final data = jsonDecode(raw);
  if (data is! List) return (meals: <MealRecord>[], skipped: 0);
  final parsed = data
      .whereType<Map>()
      .map((e) => MealRecord.tryFromJson(Map<String, dynamic>.from(e)))
      .toList();
  final meals = parsed.whereType<MealRecord>().toList();
  return (meals: meals, skipped: parsed.length - meals.length);
}

String _encodeMealSnapshot(List<MealRecord> meals) =>
    jsonEncode(meals.map((meal) => meal.toJson()).toList());

class MealStore {
  static final MealStore _instance = MealStore._();
  static MealStore get instance => _instance;
  MealStore._();

  final ValueNotifier<int> changeNotifier = ValueNotifier(0);

  /// Fires only when a meal is actually ADDED (not on generic refresh bumps
  /// like subscription activation). Notification suppression listens to this
  /// so a "scan counts changed" bump can never accidentally silence
  /// reminders.
  final ValueNotifier<int> mealAddedNotifier = ValueNotifier(0);

  List<MealRecord> _meals = [];
  final Set<String> _locallyRemoved = {};
  bool _loaded = false;

  /// The account whose local partition is loaded. Null until [load] runs
  /// (a signed-out or unknown state uses the legacy `meals.json` file).
  String? _activeAccount;
  String get _suffix => AccountPartition.suffix(_activeAccount ?? '');

  /// Local file for the active account's partition: `meals.json` when nobody
  /// is signed in, `meals_{suffix}.json` for signed-in accounts — one device
  /// holds many accounts without any data leaking between them.
  String get _fileName => '${AccountPartition.key('meals', _suffix)}.json';

  Iterable<MealRecord> get _mealsToday {
    final now = DateTime.now();
    return _meals.where(
      (meal) =>
          meal.date.year == now.year &&
          meal.date.month == now.month &&
          meal.date.day == now.day,
    );
  }

  List<MealRecord> get todayMeals =>
      _mealsToday.toList()..sort((a, b) => b.date.compareTo(a.date));

  List<MealRecord> get allMeals => List.unmodifiable(_meals);
  List<MealRecord>? mealsForBackup(String account) =>
      _loaded && _activeAccount == account ? allMeals : null;

  int get todayCalories => _mealsToday.fold(0, (sum, m) => sum + m.calories);
  double get todayProtein => _mealsToday.fold(0.0, (sum, m) => sum + m.protein);
  double get todayCarbs => _mealsToday.fold(0.0, (sum, m) => sum + m.carbs);
  double get todayFats => _mealsToday.fold(0.0, (sum, m) => sum + m.fats);

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _activeAccount = AccountPartition.activeFromPrefs(prefs);
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$_fileName');
      if (!await file.exists() && _suffix.isNotEmpty) {
        // Migration chain, newest first: a signed-in user updating the app
        // keeps their meals no matter which naming scheme wrote them.
        //   1. `meals_<sanitised>.json` — the suffix used before the collision
        //      fix (two accounts could share it).
        //   2. `meals.json` — pre-partitioning, and the signed-out partition,
        //      which becomes an account's as soon as one signs in.
        // Renaming (not copying) means a later different account can never
        // inherit the file.
        final legacySuffix = AccountPartition.legacySuffix(
          _activeAccount ?? '',
        );
        final candidates = <String>[
          if (legacySuffix.isNotEmpty && legacySuffix != _suffix)
            '${AccountPartition.key("meals", legacySuffix)}.json',
          'meals.json',
        ];
        for (final name in candidates) {
          final legacy = File('${dir.path}/$name');
          if (await legacy.exists()) {
            await legacy.rename(file.path);
            break;
          }
        }
      }
      if (await file.exists()) {
        _meals = await _parseSnapshot(file);
      }
    } catch (e, st) {
      // The snapshot could not be read at all. Before this, that reset the
      // history to empty — and the next save then overwrote the file, making
      // the loss permanent. Recover the previous good write instead.
      logError('MealStore.load', e, st);
      _meals = await _recoverFromBackup();
    }
    _loaded = true;
    final account = _activeAccount ?? '';
    final queue = PendingSyncQueue.instance;
    await queue.enqueueExistingPhotos(account, allMeals);
    // Meal photos only live a day. Sweeping them here — once per launch —
    // frees the disk and clears the stale path from any record whose file has
    // just aged out, so nothing ever points at a picture that is gone.
    await _pruneMealImages(await queue.retainedPhotoIds());
    // Announce completion: anything that started listening before the load
    // finished (Home builds as soon as the startup gate opens) must repaint
    // with the real history. Without this a load that finished late — e.g.
    // after the startup splash hit its safety timeout — never reached the UI,
    // which then showed zeros for the rest of the session.
    changeNotifier.value++;
    // Replay any write a previous session could not upload, then merge the
    // cloud. Both run in the background so a slow or sleeping backend never
    // blocks the app from opening.
    unawaited(PendingSyncQueue.instance.drain());
    unawaited(_syncFromCloud());
  }

  /// Force a full reload from local + cloud. Awaits any in-flight cloud
  /// merge from the previous account first so its late completion can never
  /// pollute the freshly loaded state.
  Future<void> reload() async {
    await _syncFuture;
    _loaded = false;
    _meals = [];
    _locallyRemoved.clear();
    await load();
    changeNotifier.value++;
  }

  /// The in-flight cloud merge, so [reload] can await it before clearing for
  /// a newly active account (mirrors HabitStore's restore guard).
  Future<void>? _syncFuture;

  /// Completes when the background restore triggered by [load] has settled.
  ///
  /// For work that has to run on the restored history rather than on whatever
  /// was on the device — achievements backfill is the case that needs it: a
  /// new phone has no local meals, so a backfill run before the merge sees
  /// zero and awards nothing.
  Future<void> get cloudSynced => _syncFuture ?? Future<void>.value();

  /// Reconciles this device with changes made while it was in the background.
  Future<void> refreshCloudBackup() => _syncFromCloud();

  /// Sync meals from cloud backup. Reentrant-safe: returns the in-flight
  /// future if a merge is already running.
  Future<void> _syncFromCloud() {
    if (_syncFuture != null) return _syncFuture!;
    final f = _doSyncFromCloud().whenComplete(() => _syncFuture = null);
    _syncFuture = f;
    return f;
  }

  Future<void> _doSyncFromCloud() async {
    try {
      // Flush anything a previous session could not upload BEFORE reading the
      // cloud back. Otherwise this read would look complete while missing meals
      // that are still sitting in the retry queue.
      await PendingSyncQueue.instance.drain();

      final beforeFetch = Set<MealRecord>.identity()..addAll(_meals);
      final cloud = await MealSyncService.fetchMealsDetailed();
      if (!cloud.ok) return; // Offline: local data is primary, change nothing.
      final prefs = await SharedPreferences.getInstance();
      if (AccountPartition.activeFromPrefs(prefs) != _activeAccount) return;

      final account = _activeAccount ?? '';
      final deleted = await PendingSyncQueue.instance.pendingDeletes(account);
      if (AccountPartition.activeFromPrefs(prefs) != _activeAccount) return;
      // Read the current list after the await and merge without yielding.
      // An edit made during the cloud read must participate in the merge.
      final merged = mergeMealRecords(
        local: _meals,
        cloud: cloud.meals,
        pendingDeletes: {...deleted, ..._locallyRemoved},
      );
      if (merged.changed) {
        _meals = merged.meals;
        await _save();
        changeNotifier.value++;
      }
      for (final id in merged.localNewer) {
        await PendingSyncQueue.instance.enqueueUpsert(id, account: account);
      }

      if (cloud.complete) {
        await _applyRemoteDeletions(cloud.meals, beforeFetch);
        // Once a complete read no longer contains a deleted meal, a later
        // intentional restore of that ID may be accepted from another device.
        final cloudIds = cloud.meals.map((meal) => meal.id).toSet();
        _locallyRemoved.removeWhere((id) => !cloudIds.contains(id));
      }
      // A cloud edit can lose to a newer offline edit on this device. Upload
      // that winner now; merely queuing it would leave the cloud stale until a
      // later launch or unrelated meal write.
      if (merged.localNewer.isNotEmpty) await PendingSyncQueue.instance.drain();
      final photoCandidates = {
        ...merged.added,
        for (final meal in _meals)
          if (meal.imagePath == null &&
              DateTime.now().difference(meal.date) < MealImageStore.retention)
            meal.id,
      };
      if (photoCandidates.isNotEmpty) {
        unawaited(_restoreCloudPhotos(photoCandidates, account));
      }
    } catch (e, st) {
      logError('MealStore._doSyncFromCloud', e, st);
    } // Silently fail — local data is primary
  }

  /// Applies deletions made on ANOTHER device.
  ///
  /// The merge above only ever added cloud meals, so a meal deleted on a
  /// second phone came straight back on this one and stayed for good — nothing
  /// in the app could tell the difference between "deleted elsewhere" and
  /// "never uploaded", which is why the sweep did not exist.
  ///
  /// [PendingSyncQueue.isSynced] is the distinction: an id this device has
  /// confirmed in the cloud, that is no longer in the cloud, and that has no
  /// queued write was deleted remotely. Meals logged before that bookkeeping
  /// existed are never eligible, so this can never remove history it does not
  /// understand.
  Future<void> _applyRemoteDeletions(
    List<MealRecord> cloudMeals,
    Set<MealRecord> beforeFetch,
  ) async {
    final account = _activeAccount;
    if (account == null || account.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    bool sameAccount() =>
        _activeAccount == account &&
        AccountPartition.activeFromPrefs(prefs) == account;
    if (!sameAccount()) return;
    final cloudIds = cloudMeals.map((m) => m.id).toSet();
    final pending = await PendingSyncQueue.instance.ids(account: account);
    final deleted = <MealRecord>[];
    for (final meal in List<MealRecord>.from(_meals)) {
      if (!sameAccount()) return;
      if (!beforeFetch.contains(meal)) continue;
      if (cloudIds.contains(meal.id)) continue;
      if (pending.contains(meal.id)) continue;
      if (!await PendingSyncQueue.instance.isSynced(meal.id, account: account)) {
        continue;
      }
      if (!await MealSyncService.recordRemoteMealDeletion(
        meal.id,
        account: account,
      )) {
        continue;
      }
      if (!sameAccount()) return;
      deleted.add(meal);
    }
    if (deleted.isEmpty) return;
    for (final meal in deleted) {
      if (!sameAccount()) return;
      if (!_meals.remove(meal)) continue;
      unawaited(MealImageStore.instance.remove(meal.imagePath));
      await PendingSyncQueue.instance.forget(meal.id, account: account);
    }
    await _save();
    changeNotifier.value++;
  }

  /// Brings cloud-backed photos down for meals this device had never seen.
  /// Runs after the meal merge, only for meals that were just restored and
  /// still lack a local photo: a fresh device shows the meal immediately,
  /// and the picture arrives moments later without blocking the load.
  Future<void> _restoreCloudPhotos(
    Iterable<String> mealIds,
    String account,
  ) async {
    for (final id in mealIds) {
      if (_activeAccount != account) return;
      await restorePhoto(id, recentOnly: true);
    }
  }

  /// Fetches a backed-up photo on demand when it is no longer in the cache.
  Future<MealRecord?> restorePhoto(String id, {bool recentOnly = false}) async {
    final account = _activeAccount ?? '';
    final index = _meals.indexWhere((meal) => meal.id == id);
    if (index < 0) return null;
    final meal = _meals[index];
    final local = meal.imagePath;
    if (local != null && local.isNotEmpty && await File(local).exists()) {
      return meal;
    }
    final path = await MealPhotoSyncService.downloadForMeal(
      meal,
      account: account,
      recentOnly: recentOnly,
    );
    if (path == null) return null;
    final current = _meals.indexWhere((entry) => entry.id == id);
    if (_activeAccount != account || current < 0) {
      await MealImageStore.instance.remove(path);
      return null;
    }
    final restored = _meals[current].withImagePath(path);
    _meals[current] = restored;
    await PendingSyncQueue.instance.markPhotoSynced(id, account: account);
    await _save();
    changeNotifier.value++;
    return restored;
  }

  Future<void> add(MealRecord meal) async {
    final account = _activeAccount ?? '';
    _locallyRemoved.remove(meal.id);
    _meals.add(meal);
    // Announce before persisting: the list is the source of truth for the UI,
    // and a slow (or wedged) disk write must not delay the calorie ring, the
    // "first meal" moment or the meal card appearing.
    changeNotifier.value++;
    mealAddedNotifier.value++;
    await _save();
    // Achievements are a side effect of logging, never a gate on it: the meal
    // is already stored and on screen by the time this runs.
    unawaited(BadgeService.instance.noteMealLogged(_meals.length));
    await PendingSyncQueue.instance.enqueueUpsert(meal.id, account: account);
    unawaited(PendingSyncQueue.instance.drain());
    // The rating ask rides on the log too, and is not awaited: the meal is
    // already saved and on screen, so a review sheet that fails (or is
    // dismissed by Play's own rules) can never delay or undo the save.
    unawaited(InAppReviewService.maybeAfterMealSave(_meals.length));
  }

  Future<void> remove(String id) async {
    final account = _activeAccount ?? '';
    final index = _meals.indexWhere((m) => m.id == id);
    final imagePath = index >= 0 ? _meals[index].imagePath : null;
    if (index >= 0) _locallyRemoved.add(id);
    _meals.removeWhere((m) => m.id == id);
    // Same rule as add(): the row leaves the screen now, the write follows.
    changeNotifier.value++;
    await _save();
    // The photo goes with the meal: with no record left, a kept picture is
    // just a photo of someone's food sitting on their phone for a day.
    unawaited(MealImageStore.instance.remove(imagePath));
    await PendingSyncQueue.instance.enqueueDelete(id, account: account);
    unawaited(PendingSyncQueue.instance.drain());
  }

  /// Replaces the stored record with the same id (an edited meal) and pushes
  /// the change to the cloud.
  ///
  /// A logged meal used to be read-only: the only way to fix a wrong AI
  /// estimate was to delete it and scan again, spending another of the three
  /// daily scans. This is the store half of the Edit action; the UI edits a
  /// copy through [MealRecord.copyWith] and hands the result here.
  Future<void> update(MealRecord meal) async {
    final index = _meals.indexWhere((m) => m.id == meal.id);
    if (index < 0) return;
    final account = _activeAccount ?? '';
    final updated = meal.copyWith(
      updatedAt: nextMealEditTime(_meals[index].updatedAt, DateTime.now()),
    );
    _meals[index] = updated;
    changeNotifier.value++;
    await _save();
    await PendingSyncQueue.instance.enqueueUpsert(updated.id, account: account);
    unawaited(PendingSyncQueue.instance.drain());
  }

  /// Deletes every meal photo past its 24-hour life and strips the dead path
  /// from the records that pointed at it. Best-effort: a failure here must
  /// never stop the meal history from loading.
  Future<void> _pruneMealImages(Set<String> pendingBackups) async {
    try {
      final live = await MealImageStore.instance.prune(
        keepMealIds: pendingBackups,
      );
      var changed = false;
      for (var i = 0; i < _meals.length; i++) {
        final path = _meals[i].imagePath;
        if (path == null || live.contains(path)) continue;
        _meals[i] = _meals[i].withImagePath(null);
        changed = true;
      }
      if (changed) await _save();
    } catch (e, st) {
      logError('MealStore._pruneMealImages', e, st);
    }
  }

  /// Parses one snapshot file. Per-record: a single corrupt entry is skipped
  /// instead of aborting the rest of the history.
  Future<List<MealRecord>> _parseSnapshot(File file) async {
    final raw = await file.readAsString();
    if (raw.trim().isEmpty) return [];
    final decoded = raw.length > 64 * 1024
        ? await compute(_decodeMealSnapshot, raw)
        : _decodeMealSnapshot(raw);
    final meals = decoded.meals;
    // A skipped record used to vanish without a trace.
    final skipped = decoded.skipped;
    if (skipped > 0) {
      logError(
        'MealStore.load: skipped $skipped unreadable meal record(s)',
        StateError('unreadable meal record'),
        StackTrace.current,
      );
    }
    return meals;
  }

  /// The previous good snapshot, written on every save (see [_writeSnapshot]).
  /// Only used when the live file cannot be parsed at all.
  Future<List<MealRecord>> _recoverFromBackup() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final bak = File('${dir.path}/$_fileName.bak');
      if (!await bak.exists()) return [];
      final meals = await _parseSnapshot(bak);
      logError(
        'MealStore.load: recovered ${meals.length} meal(s) from .bak',
        StateError('recovered from backup'),
        StackTrace.current,
      );
      return meals;
    } catch (e, st) {
      logError('MealStore._recoverFromBackup', e, st);
      return [];
    }
  }

  /// Serialises writes. add/remove/update and the cloud merge can overlap, and
  /// two interleaved whole-file writes are how a truncated file happens; a
  /// queued chain means the last full snapshot always wins.
  Future<void> _saveChain = Future<void>.value();

  Future<void> _save() {
    final next = _saveChain.then((_) => _writeSnapshot());
    // Keep the chain alive after a failure: one bad write must not stop every
    // later save for the rest of the session.
    _saveChain = next.catchError((Object _) {});
    return next;
  }

  /// Writes the snapshot atomically: a temp file is flushed and then renamed
  /// over the real one, and the previous good file is kept as `.bak`. A crash
  /// mid-write therefore leaves a complete file behind (either the old one or
  /// the new one) instead of a half-written JSON array that cannot be parsed.
  Future<void> _writeSnapshot() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$_fileName');
      final snapshot = List<MealRecord>.of(_meals);
      final json = snapshot.length > 100
          ? await compute(_encodeMealSnapshot, snapshot)
          : _encodeMealSnapshot(snapshot);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(json, flush: true);
      if (await file.exists()) {
        try {
          await file.copy('${file.path}.bak');
        } catch (_) {
          // A missing backup only costs one generation of recovery.
        }
      }
      try {
        await tmp.rename(file.path);
      } on FileSystemException {
        // Some Windows configurations refuse a rename onto an existing file.
        // Deleting first reopens the same (tiny) window as before, so it is
        // only the fallback path.
        await file.delete();
        await tmp.rename(file.path);
      }
    } catch (e, st) {
      logError('MealStore._save', e, st);
    }
  }
}
