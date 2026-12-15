import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_partition.dart';
import 'crash_reporting.dart';
import 'meal_sync_service.dart';
import 'step_limit.dart';

/// The user's daily step target, plus the streak of days that target was hit.
///
/// Both live here rather than in the dashboard's State because the dashboard
/// is rebuilt (and re-created) every time the shell comes back, and a streak
/// that resets whenever the tab is rebuilt is not a streak.
///
/// The target uses 1,000-step increments so the activity picker can offer the
/// 6k, 8k, 10k, and 12k goals shown in the app design.
class StepGoalService extends ChangeNotifier {
  StepGoalService._();
  static final StepGoalService instance = StepGoalService._();

  /// Account-scoped keys for the chosen goal and its streak.
  static const String goalKey = 'health_step_goal';
  static const String streakDayKey = 'health_step_streak_day';
  static const String streakCountKey = 'health_step_streak_count';
  static const String streakBestKey = 'health_step_streak_best';
  static const backupKeys = [
    goalKey,
    streakDayKey,
    streakCountKey,
    streakBestKey,
  ];

  /// 10,000 is the target the dashboard shipped with, so an existing install
  /// keeps the ring it already understands.
  static const int defaultGoal = 10000;

  /// The granularity the target is offered in.
  static const int goalStep = 1000;

  static const int minGoal = 5000;
  static const int maxGoal = 50000;

  int _goal = defaultGoal;
  int _streak = 0;
  int _best = 0;
  String? _lastGoalDay;
  bool _loaded = false;
  String? _account;

  /// The daily target in steps, as the user chose it.
  int get goal => _goal;

  /// The target the ring and the streak work toward.
  ///
  /// A free account's target is pinned to the free ceiling (5,000) so it can
  /// still be completed; [goal] keeps the chosen number for the day Pro lifts
  /// the cap.
  int get effectiveGoal => StepLimit.goal(_goal);

  /// Consecutive days the target was reached, counting today once it is hit.
  /// Zero once a whole day has been missed — a streak that survives a skipped
  /// day is not a streak.
  int get streak => _streak;

  /// The longest streak this device has recorded.
  int get bestStreak => _best;

  bool get loaded => _loaded;

  /// Today's target has been reached (only meaningful once [recordToday] has
  /// seen a reading).
  bool get reachedToday => _lastGoalDay == _dayKey(DateTime.now());

  /// The targets offered in the goal picker: 5k, 10k … 30k.
  static List<int> get goalOptions => [
    6000,
    8000,
    10000,
    12000,
    15000,
    20000,
    25000,
    30000,
  ];

  static String _dayKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      _account = account;
      final suffix = AccountPartition.suffix(account);
      String key(String base) => AccountPartition.key(base, suffix);
      final stored = prefs.getInt(key(goalKey));
      _goal = stored != null && stored >= minGoal && stored <= maxGoal
          ? stored
          : defaultGoal;
      _streak = prefs.getInt(key(streakCountKey)) ?? 0;
      _best = prefs.getInt(key(streakBestKey)) ?? 0;
      _lastGoalDay = prefs.getString(key(streakDayKey));
    } catch (e, st) {
      logError('StepGoalService.load', e, st);
    }
    _loaded = true;
    _dropExpiredStreak();
    notifyListeners();
  }

  /// Re-reads the target and streak from disk, discarding what is in memory.
  ///
  /// [load] is once per launch; an account switch needs the store read again,
  /// the same way `LeaderboardService.reload` does.
  Future<void> reload() async {
    _loaded = false;
    await load();
  }

  /// Persists a new daily target.
  ///
  /// The target is snapped to the 1,000-step grid and clamped, so a value from
  /// an older build (or a hand-edited pref) can never leave the ring asking
  /// for 7,483 steps. The streak is deliberately kept: changing tomorrow's
  /// target says nothing about the days already walked.
  Future<void> setGoal(int goal) async {
    final snapped = ((goal / goalStep).round() * goalStep).clamp(
      minGoal,
      maxGoal,
    );
    if (snapped == _goal) return;
    _goal = snapped;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      if (_account != null && _account != account) return;
      await prefs.setInt(
        AccountPartition.key(goalKey, AccountPartition.suffix(account)),
        snapped,
      );
      await MealSyncService.syncPreferences({
        goalKey: snapped,
      }, account: account);
    } catch (e, st) {
      logError('StepGoalService.setGoal', e, st);
    }
  }

  /// Feeds today's step count in, advancing (or breaking) the streak.
  ///
  /// Called from every dashboard read, including the 5-second poll, so the
  /// streak advances the moment the target is crossed rather than at the next
  /// launch. Returns true when the target was reached on this call for the
  /// first time today, which is what the dashboard uses to celebrate.
  Future<bool> recordToday(int steps) async {
    final today = _dayKey(DateTime.now());
    var newlyReached = false;
    var changed = false;

    if (steps >= effectiveGoal) {
      if (_lastGoalDay != today) {
        final yesterday = _dayKey(
          DateTime.now().subtract(const Duration(days: 1)),
        );
        // Consecutive day → extend. A gap of a day or more → start again at 1.
        _streak = _lastGoalDay == yesterday ? _streak + 1 : 1;
        _lastGoalDay = today;
        if (_streak > _best) _best = _streak;
        newlyReached = true;
        changed = true;
      }
    } else if (_lastGoalDay == today) {
      // The target was met earlier today and the read now comes back below it
      // (a record was deleted in Health Connect). Take the day back instead of
      // leaving a streak for a day that no longer qualifies.
      //
      // The run stays recoverable: the last counted day becomes YESTERDAY, so a
      // read that comes back up on the same day extends the run again (5 → 4 →
      // 5). Clearing the day entirely made the recovery restart at 1 — a
      // two-second dip cost the whole streak.
      _lastGoalDay = _dayKey(DateTime.now().subtract(const Duration(days: 1)));
      _streak = _streak > 0 ? _streak - 1 : 0;
      changed = true;
    }

    if (!changed) {
      final before = _streak;
      _dropExpiredStreak();
      changed = _streak != before;
    }
    if (!changed) return false;

    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      if (_account != null && _account != account) return newlyReached;
      final suffix = AccountPartition.suffix(account);
      final streak = _streak;
      final best = _best;
      final last = _lastGoalDay;
      await prefs.setInt(AccountPartition.key(streakCountKey, suffix), streak);
      await prefs.setInt(AccountPartition.key(streakBestKey, suffix), best);
      final dayKey = AccountPartition.key(streakDayKey, suffix);
      if (last == null) {
        await prefs.remove(dayKey);
      } else {
        await prefs.setString(dayKey, last);
      }
      await MealSyncService.syncPreferences({
        streakCountKey: streak,
        streakBestKey: best,
        streakDayKey: last,
      }, account: account);
    } catch (e, st) {
      logError('StepGoalService.recordToday', e, st);
    }
    return newlyReached;
  }

  /// Resets a streak whose last qualifying day is older than yesterday.
  ///
  /// The stored count stays in prefs until the next write so a clock change or
  /// a late-night read cannot wipe history; only the displayed streak is
  /// zeroed, because the run really is over.
  void _dropExpiredStreak() {
    final last = _lastGoalDay;
    if (last == null) {
      _streak = 0;
      return;
    }
    final yesterday = _dayKey(DateTime.now().subtract(const Duration(days: 1)));
    final today = _dayKey(DateTime.now());
    if (last != today && last != yesterday) _streak = 0;
  }
}
