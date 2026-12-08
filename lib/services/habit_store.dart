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
      if (suffix.isEmpty ||
          await MealSyncService.hasPendingBackup(
            account,
            BackupSection.habits,
          )) {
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

        // Restore habits not already present locally
        final cloudHabits =
            (cloud['habits'] as List?)
                ?.whereType<Map>()
                .map((e) => Habit.tryFromJson(Map<String, dynamic>.from(e)))
                .whereType<Habit>()
                .toList() ??
            const <Habit>[];
        final localIds = habits.map((h) => h.id).toSet();
        for (final habit in cloudHabits) {
          if (!localIds.contains(habit.id)) {
            habits.add(habit);
            changed = true;
          }
        }

        // Restore water log entries not already present locally
        final cloudWaterLog = cloud['waterLog'] as Map<String, int>;
        final localWaterKeys = _waterLog.keys.toSet();
        for (final entry in cloudWaterLog.entries) {
          if (!localWaterKeys.contains(entry.key)) {
            _waterLog[entry.key] = entry.value;
            changed = true;
          }
        }

        final goal = cloud['waterGoal'];
        if (goal is int &&
            !prefs.containsKey(AccountPartition.key('water_goal', suffix))) {
          waterGoal = goal;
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
    if (backup && revision == _backupRevision) {
      await MealSyncService.syncHabits(
        account: account,
        habitsJson: snapshot,
        waterLog: water,
        waterGoal: goal,
      );
    }
    if (notify) notifyListeners();
  }

  Future<void> add(Habit h) async {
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
    if (index >= 0 && !identical(habits[index], h)) habits[index] = h;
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
    final key = dateKey(DateTime.now());
    if (!h.completedDates.contains(key)) {
      h.completedDates.add(key);
      h.skippedDates.remove(key);
    }
    await save();
  }

  /// Water tracking
  void addWater() {
    final key = dateKey(DateTime.now());
    _waterLog[key] = (_waterLog[key] ?? 0) + 1;
    notifyListeners();
    save(notify: false);
  }

  void removeWater() {
    final key = dateKey(DateTime.now());
    if ((_waterLog[key] ?? 0) > 0) {
      _waterLog[key] = (_waterLog[key] ?? 1) - 1;
      notifyListeners();
      save(notify: false);
    }
  }

  void setWaterGoal(int goal) {
    waterGoal = goal;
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
    return true;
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
