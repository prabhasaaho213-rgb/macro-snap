import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/habit.dart';
import '../models/water_history.dart';
import 'account_partition.dart';
import 'account_backup_queue.dart';
import 'meal_sync_service.dart';
import 'subscription_service.dart';
import 'crash_reporting.dart';

class HabitStore extends ChangeNotifier {
  static final HabitStore _instance = HabitStore._();
  static HabitStore get instance => _instance;
  HabitStore._();

  /// Fires when the habit REMINDER PLAN changes — a habit is added, edited,
  /// toggled on/off, removed, or merged from cloud. NotificationService
  /// listens to this and reconciles the plan (applyHabitPlan), so the store
  /// never has to reach into the notification layer itself. Completion
  /// toggles (swipe/tap on a mission card) do NOT fire it — they change a
  /// date marker, not the schedule, so re-arming on every swipe would churn
  /// zonedSchedule needlessly.
  final ValueNotifier<int> remindersChangedNotifier = ValueNotifier(0);

  final List<Habit> habits = [];
  bool _loaded = false;

  /// Water intake tracking (glasses per day)
  int waterGoal = 8;
  int get waterToday => _waterLog[dateKey(DateTime.now())] ?? 0;
  final Map<String, int> _waterLog = {};
  final Map<String, int> _waterUpdatedAt = {};
  final Map<String, int> _deletedHabits = {};
  int _waterGoalUpdatedAt = 0;

  /// Public read-only view of the water log (for cloud sync).
  Map<String, int> get waterLog => Map.unmodifiable(_waterLog);

  /// Whether cloud restore has been attempted
  bool _cloudRestored = false;

  /// Whether a cloud restore is currently in progress
  bool _restoring = false;

  /// The in-flight restore, so [reload] can await it before re-fetching
  /// for a newly active account.
  Future<void>? _restoreFuture;
  int _backupRevision = 0;

  Future<void> load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    try {
      await p.reload();
    } catch (e, st) {
      logError('HabitStore.reloadPreferences', e, st);
    }
    final suffix = AccountPartition.suffix(AccountPartition.activeFromPrefs(p));
    await _migrateLegacy(p, suffix);

    // Habits — parsed defensively: a corrupted JSON string must reset the
    // list, never crash the app at launch (a throw here used to kill main()
    // before runApp(), leaving the app unable to open).
    try {
      final raw = p.getString(AccountPartition.key('habits', suffix));
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          // Per-entry parsing: skipping one bad habit is far better than the
          // old all-or-nothing behaviour, where a single malformed entry hit
          // the catch and cleared every habit the user had.
          habits
            ..clear()
            ..addAll(
              decoded
                  .whereType<Map>()
                  .map((e) => Habit.tryFromJson(Map<String, dynamic>.from(e)))
                  .whereType<Habit>(),
            );
        }
      }
    } catch (e, st) {
      // Clearing is right (a broken blob must not crash the tab), but it wipes
      // every habit, so it has to be visible rather than silent.
      habits.clear();
      logError('HabitStore.load(habits)', e, st);
    }

    // Water log — same defensive parsing.
    try {
      final waterRaw = p.getString(AccountPartition.key('water_log', suffix));
      if (waterRaw != null && waterRaw.isNotEmpty) {
        final decoded = jsonDecode(waterRaw);
        if (decoded is Map) {
          _waterLog.clear();
          decoded.forEach((k, v) {
            if (v is num) _waterLog[k.toString()] = v.toInt();
          });
        }
      }
    } catch (e, st) {
      _waterLog.clear();
      logError('HabitStore.load(water)', e, st);
    }
    if (_pruneWaterLog()) {
      try {
        await p.setString(
          AccountPartition.key('water_log', suffix),
          jsonEncode(_waterLog),
        );
      } catch (e, st) {
        // Pruning in memory still keeps the next cloud sync within the rule
        // cap if local storage is temporarily unavailable.
        logError('HabitStore.load(prune water)', e, st);
      }
    }
    waterGoal = p.getInt(AccountPartition.key('water_goal', suffix)) ?? 8;
    _waterUpdatedAt
      ..clear()
      ..addAll(
        _readIntMap(
          p.getString(AccountPartition.key('water_updated_at', suffix)),
        ),
      );
    _deletedHabits
      ..clear()
      ..addAll(
        _readIntMap(
          p.getString(AccountPartition.key('deleted_habits', suffix)),
        ),
      );
    _waterGoalUpdatedAt =
        p.getInt(AccountPartition.key('water_goal_updated_at', suffix)) ?? 0;

    _loaded = true;

    // Announce completion — both to the habit UI and to the reminder registry.
    // The Launch gate shows the app even if this load is still running (a
    // slow device, or the startup safety timeout), and without these bumps
    // that late data would never reach the screen or get scheduled.
    notifyListeners();
    remindersChangedNotifier.value++;

    // Restore from cloud backup in the background so a slow or sleeping
    // backend never blocks the app from opening.
    unawaited(_restoreFromCloud());
  }

  /// One-shot migration of the legacy (pre-partitioning) prefs keys into the
  /// active account's partition. A signed-in user who updates the app keeps
  /// their existing habits/water; the legacy keys are then removed so a
  /// different account signing in later can never inherit them. Guests (no
  /// account) already own the legacy keys and need no migration.
  static Future<void> _migrateLegacy(SharedPreferences p, String suffix) async {
    if (suffix.isEmpty) return;
    final hasPartition =
        p.containsKey('habits_$suffix') ||
        p.containsKey('water_log_$suffix') ||
        p.containsKey('water_goal_$suffix');
    if (hasPartition) return;
    final legacyHabits = p.getString('habits');
    if (legacyHabits != null && legacyHabits.isNotEmpty) {
      await p.setString('habits_$suffix', legacyHabits);
    }
    final legacyWater = p.getString('water_log');
    if (legacyWater != null && legacyWater.isNotEmpty) {
      await p.setString('water_log_$suffix', legacyWater);
    }
    if (p.containsKey('water_goal')) {
      await p.setInt('water_goal_$suffix', p.getInt('water_goal') ?? 8);
    }
    await p.remove('habits');
    await p.remove('water_log');
    await p.remove('water_goal');
  }

  /// Force a full reload from local + cloud (used after login/logout so
  /// the cloud data for the newly active account is pulled in).
  Future<void> reload() async {
    // If a background restore is still in flight from the previous account,
    // let it finish before clearing — otherwise its late merge would pollute
    // the freshly loaded state AND set `_cloudRestored`, blocking the new
    // account's own cloud fetch until the next restart.
    await _restoreFuture;
    _loaded = false;
    _cloudRestored = false;
    habits.clear();
    _waterLog.clear();
    _waterUpdatedAt.clear();
    _deletedHabits.clear();
    _waterGoalUpdatedAt = 0;
    await load();
    notifyListeners();
  }

  /// Merge habits + water log from cloud backup (only adds missing data).
  /// Reentrant-safe: returns the in-flight future if a restore is already
  /// running, so concurrent callers can await the same operation.
  Future<void> _restoreFromCloud() {
    if (_cloudRestored || _restoring) {
      return _restoreFuture ?? Future.value();
    }
    _restoring = true;
    _restoreFuture = _doRestoreFromCloud();
    return _restoreFuture!;
  }

  Future<void> _doRestoreFromCloud() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      final suffix = AccountPartition.suffix(account);
      final revision = _backupRevision;
      if (suffix.isEmpty) return;
      if (await MealSyncService.hasPendingBackup(
        account,
        BackupSection.habits,
      )) {
        // A previous offline write must land before the authoritative read.
        // Otherwise this restore can run ahead of the merged cloud update and
        // leave independent edits from the other device invisible here.
        await MealSyncService.retryAccountBackups();
        if (await MealSyncService.hasPendingBackup(
          account,
          BackupSection.habits,
        )) {
          return;
        }
      }
      if (AccountPartition.activeFromPrefs(prefs) != account ||
          revision != _backupRevision) {
        return;
      }
      final result = await MealSyncService.fetchHabitsBackup(account: account);
      if (!result.available ||
          AccountPartition.activeFromPrefs(prefs) != account ||
          revision != _backupRevision) {
        return;
      }
      _cloudRestored = true;
      final cloud = result.data;
      if (cloud != null) {
        bool changed = false;

        // Merge each habit as its own versioned record. Different habits can
        // change independently on two devices; the newest edit wins only when
        // both devices edited the same habit.
        final cloudHabits =
            (cloud['habits'] as List?)
                ?.whereType<Map>()
                .map((e) => Habit.tryFromJson(Map<String, dynamic>.from(e)))
                .whereType<Habit>()
                .toList() ??
            const <Habit>[];
        final localDeleted = Map<String, int>.from(_deletedHabits);
        final cloudDeleted = _readIntMap(cloud['deletedHabits']);
        final mergedDeleted = _mergeIntMaps(localDeleted, cloudDeleted);
        final mergedHabits = _mergeHabits(habits, cloudHabits, mergedDeleted);
        if (!_sameHabits(habits, mergedHabits) ||
            !_sameIntMap(_deletedHabits, mergedDeleted)) {
          habits
            ..clear()
            ..addAll(mergedHabits);
          _deletedHabits
            ..clear()
            ..addAll(mergedDeleted);
          changed = true;
        }

        final cloudWaterLog = _readIntMap(cloud['waterLog']);
        final cloudWaterUpdatedAt = _readIntMap(cloud['waterUpdatedAt']);
        final mergedWater = _mergeWater(
          _waterLog,
          _waterUpdatedAt,
          cloudWaterLog,
          cloudWaterUpdatedAt,
        );
        if (!_sameIntMap(_waterLog, mergedWater.values) ||
            !_sameIntMap(_waterUpdatedAt, mergedWater.updatedAt)) {
          _waterLog
            ..clear()
            ..addAll(mergedWater.values);
          _waterUpdatedAt
            ..clear()
            ..addAll(mergedWater.updatedAt);
          changed = true;
        }

        final goal = cloud['waterGoal'];
        final cloudGoalAt = (cloud['waterGoalUpdatedAt'] as num?)?.toInt() ?? 0;
        final goalLocalExists = prefs.containsKey(
          AccountPartition.key('water_goal', suffix),
        );
        if (goal is int &&
            (!goalLocalExists || cloudGoalAt > _waterGoalUpdatedAt)) {
          waterGoal = goal;
          _waterGoalUpdatedAt = cloudGoalAt;
          changed = true;
        }
        if (changed) await save(backup: false);
      } else if (habits.isNotEmpty ||
          _waterLog.isNotEmpty ||
          prefs.containsKey(AccountPartition.key('water_goal', suffix))) {
        // The server confirmed this account has no copy. Seed existing data
        // from installs that predate the durable backup queue.
        await save();
      }

      remindersChangedNotifier.value++;
    } catch (e, st) {
      logError('HabitStore._doRestoreFromCloud', e, st);
    } finally {
      _restoring = false;
      _restoreFuture = null;
    }
  }

  Future<void> retryBackup() => _loaded ? _restoreFromCloud() : Future.value();

  /// Pulls the latest account backup when the app returns to the foreground.
  /// The cloud writer merges independent versioned records, so this refresh is
  /// safe even when this device had offline edits.
  Future<void> refreshBackup() {
    if (!_loaded) return Future<void>.value();
    _cloudRestored = false;
    return _restoreFromCloud();
  }

  Future<void> save({bool notify = true, bool backup = true}) async {
    if (backup) _backupRevision++;
    final revision = _backupRevision;
    _pruneWaterLog();
    final snapshot = habits.map((habit) => habit.toJson()).toList();
    final water = Map<String, int>.from(_waterLog);
    final goal = waterGoal;
    final p = await SharedPreferences.getInstance();
    final account = AccountPartition.activeFromPrefs(p);
    final suffix = AccountPartition.suffix(account);
    await p.setString(
      AccountPartition.key('habits', suffix),
      jsonEncode(snapshot),
    );
    await p.setString(
      AccountPartition.key('water_log', suffix),
      jsonEncode(water),
    );
    await p.setInt(AccountPartition.key('water_goal', suffix), goal);
    await p.setString(
      AccountPartition.key('water_updated_at', suffix),
      jsonEncode(_waterUpdatedAt),
    );
    await p.setString(
      AccountPartition.key('deleted_habits', suffix),
      jsonEncode(_deletedHabits),
    );
    await p.setInt(
      AccountPartition.key('water_goal_updated_at', suffix),
      _waterGoalUpdatedAt,
    );
    if (backup && revision == _backupRevision) {
      await MealSyncService.syncHabits(
        account: account,
        habitsJson: snapshot,
        waterLog: water,
        waterGoal: goal,
        waterUpdatedAt: Map<String, int>.from(_waterUpdatedAt),
        waterGoalUpdatedAt: _waterGoalUpdatedAt,
        deletedHabits: Map<String, int>.from(_deletedHabits),
      );
    }
    if (notify) notifyListeners();
  }

  Future<void> add(Habit h) async {
    h.updatedAt = DateTime.now();
    _deletedHabits.remove(h.id);
    habits.add(h);
    await save();
    // Notify the reminder layer to reconcile the plan (arms the new habit,
    // cancels any disabled one) — the single funnel for every plan change.
    remindersChangedNotifier.value++;
  }

  Future<void> update(Habit h, {bool syncReminder = true}) async {
    // Replace the stored copy in place when the caller hands over an edited
    // COPY instead of mutating the instance it got from [habits] — otherwise
    // the edit was accepted and silently thrown away. Keeping the index
    // preserves the user's drag order, and an in-place mutation passes the
    // identical instance, so that path stays a no-op here.
    final index = habits.indexWhere((x) => x.id == h.id);
    if (index >= 0) {
      h.updatedAt = DateTime.now();
      if (!identical(habits[index], h)) habits[index] = h;
    }
    await save();
    // Re-sync the reminder plan when the habit's schedule or toggle changes.
    // Completion toggles (swipe/tap on a mission card) pass syncReminder:
    // false so we don't cancel+recreate the daily zonedSchedule on every
    // swipe — the schedule only changes on edit.
    if (syncReminder) {
      remindersChangedNotifier.value++;
    }
  }

  Future<void> remove(Habit h) async {
    habits.removeWhere((x) => x.id == h.id);
    _deletedHabits[h.id] = DateTime.now().millisecondsSinceEpoch;
    if (_deletedHabits.length > 400) {
      final oldest = _deletedHabits.keys.toList()
        ..sort((a, b) => _deletedHabits[a]!.compareTo(_deletedHabits[b]!));
      for (final id in oldest.take(_deletedHabits.length - 400)) {
        _deletedHabits.remove(id);
      }
    }
    await save();
    // Notify the reminder layer: the orphan sweep cancels this habit's
    // alarm now that it has left the list.
    remindersChangedNotifier.value++;
  }

  /// Mark a habit as completed for today, persist and sync to cloud.
  /// Pure data operation — it does NOT touch the reminder layer (the
  /// notification's "Mark done" handler clears the snooze and pushes the
  /// daily reminder to tomorrow itself; completion is a date marker, not a
  /// schedule change, so the plan reconciliation must NOT re-arm today).
  Future<void> completeToday(Habit h) async {
    h.setDateStatus(DateTime.now(), status: 'completed');
    await save();
  }

  /// Water tracking
  void setWaterToday(int count) {
    final key = dateKey(DateTime.now());
    final next = count < 0 ? 0 : count;
    if ((_waterLog[key] ?? 0) == next) return;
    _waterLog[key] = next;
    _waterUpdatedAt[key] = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    save(notify: false);
  }

  void addWater() {
    final key = dateKey(DateTime.now());
    _waterLog[key] = (_waterLog[key] ?? 0) + 1;
    _waterUpdatedAt[key] = DateTime.now().millisecondsSinceEpoch;
    notifyListeners();
    save(notify: false);
  }

  void removeWater() {
    final key = dateKey(DateTime.now());
    if ((_waterLog[key] ?? 0) > 0) {
      _waterLog[key] = (_waterLog[key] ?? 1) - 1;
      _waterUpdatedAt[key] = DateTime.now().millisecondsSinceEpoch;
      notifyListeners();
      save(notify: false);
    }
  }

  void setWaterGoal(int goal) {
    waterGoal = goal;
    _waterGoalUpdatedAt = DateTime.now().millisecondsSinceEpoch;
    save();
  }

  /// Drops malformed and implausibly future-dated keys. Historical water days
  /// stay in local storage and are archived by year during cloud sync.
  bool _pruneWaterLog({DateTime? now}) {
    final sanitized = WaterHistory.sanitize(_waterLog, now: now);
    if (sanitized.length == _waterLog.length) return false;
    _waterLog
      ..clear()
      ..addAll(sanitized);
    _waterUpdatedAt.removeWhere((key, _) => !sanitized.containsKey(key));
    return true;
  }

  static Map<String, int> _readIntMap(Object? raw) {
    Object? value = raw;
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return <String, int>{};
      }
    }
    if (value is! Map) return <String, int>{};
    return {
      for (final entry in value.entries)
        if (entry.key is String && entry.value is num)
          entry.key as String: (entry.value as num).toInt(),
    };
  }

  static Map<String, int> _mergeIntMaps(
    Map<String, int> local,
    Map<String, int> cloud,
  ) {
    final merged = {
      for (final key in {...local.keys, ...cloud.keys})
        key: max(local[key] ?? 0, cloud[key] ?? 0),
    };
    if (merged.length <= 400) return merged;
    final newest = merged.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(newest.take(400));
  }

  static List<Habit> _mergeHabits(
    List<Habit> local,
    List<Habit> cloud,
    Map<String, int> deletedAt,
  ) {
    final byId = <String, Habit>{for (final habit in cloud) habit.id: habit};
    for (final habit in local) {
      final remote = byId[habit.id];
      // When versions tie, the authoritative cloud copy wins on every device
      // so two simultaneous edits converge instead of each phone keeping its
      // own local value indefinitely.
      if (remote == null || habit.updatedAt.isAfter(remote.updatedAt)) {
        byId[habit.id] = habit;
      }
    }
    final merged =
        byId.values
            .where(
              (habit) =>
                  (deletedAt[habit.id] ?? 0) <
                  habit.updatedAt.millisecondsSinceEpoch,
            )
            .toList()
          ..sort((a, b) => a.order.compareTo(b.order));
    return merged;
  }

  static bool _sameHabits(List<Habit> left, List<Habit> right) =>
      jsonEncode(left.map((habit) => habit.toJson()).toList()) ==
      jsonEncode(right.map((habit) => habit.toJson()).toList());

  static bool _sameIntMap(Map<String, int> left, Map<String, int> right) {
    if (left.length != right.length) return false;
    return left.entries.every((entry) => right[entry.key] == entry.value);
  }

  static ({Map<String, int> values, Map<String, int> updatedAt}) _mergeWater(
    Map<String, int> local,
    Map<String, int> localUpdatedAt,
    Map<String, int> cloud,
    Map<String, int> cloudUpdatedAt,
  ) {
    final values = <String, int>{};
    final updatedAt = <String, int>{};
    for (final day in {...local.keys, ...cloud.keys}) {
      final localAt = localUpdatedAt[day] ?? 0;
      final cloudAt = cloudUpdatedAt[day] ?? 0;
      final chooseCloud =
          cloud.containsKey(day) &&
          (!local.containsKey(day) || cloudAt >= localAt);
      final hasVersion = localAt > 0 || cloudAt > 0;
      values[day] =
          !hasVersion && local.containsKey(day) && cloud.containsKey(day)
          ? max(local[day]!, cloud[day]!)
          : chooseCloud
          ? (cloud[day] ?? 0)
          : (local[day] ?? cloud[day] ?? 0);
      final stamp = chooseCloud ? cloudAt : localAt;
      if (stamp > 0) updatedAt[day] = stamp;
    }
    return (values: values, updatedAt: updatedAt);
  }

  /// Free tier habit limit
  static const int freeHabitLimit = 3;

  /// Check if user is subscribed (Pro)
  static Future<bool> isSubscribed() async {
    await SubscriptionService.instance.load();
    return SubscriptionService.instance.isSubscribed;
  }

  /// Whether the free habit limit has been reached
  bool get habitLimitReached => habits.length >= freeHabitLimit;

  /// Today's active habits (not paused and due today)
  List<Habit> get todayHabits =>
      habits.where((h) => !h.paused && h.isDueOn(DateTime.now())).toList();

  /// Today's completed habits count
  int get todayCompleted =>
      todayHabits.where((h) => h.isCompleted(DateTime.now())).length;

  /// Best current streak across all habits (most consecutive days)
  int get totalStreakPower {
    if (habits.isEmpty) return 0;
    return habits.map((h) => h.currentStreak()).reduce(max);
  }
}
