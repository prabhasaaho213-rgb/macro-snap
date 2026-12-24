import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_badge.dart';
import 'account_partition.dart';
import 'crash_reporting.dart';
import 'meal_sync_service.dart';

/// Awards and stores achievements.
///
/// The rules live here (not in the widgets) and are all triggered by a *user
/// action that already happened* — a meal was added, a weigh-in was saved, a
/// streak day was banked. Nothing in this file reads the scale's value or the
/// user's weight: the weigh-in badge fires the first time they record one,
/// whatever the number is.
///
/// Storage is per account (`badges_<suffix>`), so two accounts on one phone do
/// not share a trophy case. Guests keep the legacy unprefixed key, like every
/// other local store.
class BadgeService extends ChangeNotifier {
  static final BadgeService _instance = BadgeService._();
  static BadgeService get instance => _instance;
  BadgeService._();

  static const _prefsKey = 'badges';

  /// The streak length that earns [AppBadge.weekWarrior] / the fortnight one.
  static const int weekStreak = 7;
  static const int fortnightStreak = 14;

  /// How many meals earn [AppBadge.tenPlates].
  static const int tenPlatesCount = 10;

  /// id → ISO date it was earned. A map (not a set) so the board can say
  /// "earned on 21 Oct" without a second store.
  final Map<String, String> _earnedAt = {};

  bool _loaded = false;
  bool get isLoaded => _loaded;

  /// The single in-flight load, so two concurrent first calls share ONE read.
  ///
  /// Without this, `load()` ran twice: the second read cleared [_earnedAt]
  /// after the first had finished, so a badge awarded while the slower read
  /// was still in flight was wiped from memory (and then re-saved as absent).
  Future<void>? _loadFuture;

  /// Fires once per newly earned badge, so the shell can celebrate it. A
  /// ValueNotifier rather than a stream: the celebration is a one-shot UI
  /// event, and the last value is all anyone needs.
  final ValueNotifier<AppBadge?> justEarned = ValueNotifier(null);

  bool isEarned(String id) => _earnedAt.containsKey(id);

  /// When [id] was earned, or null.
  DateTime? earnedOn(String id) => DateTime.tryParse(_earnedAt[id] ?? '');

  /// Earned badges in [AppBadge.all] order.
  List<AppBadge> get earned =>
      AppBadge.all.where((b) => isEarned(b.id)).toList();

  /// Not-yet-earned badges, same order.
  List<AppBadge> get locked =>
      AppBadge.all.where((b) => !isEarned(b.id)).toList();

  int get earnedCount => earned.length;

  static Future<String> _suffix() async {
    final prefs = await SharedPreferences.getInstance();
    return AccountPartition.suffix(AccountPartition.activeFromPrefs(prefs));
  }

  Future<void> load() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _loadOnce();
  }

  Future<void> _loadOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(
        AccountPartition.key(_prefsKey, await _suffix()),
      );
      _earnedAt.clear();
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            // Skip ids this build no longer ships, and anything malformed:
            // a stale trophy must never break the board.
            if (AppBadge.byId(key.toString()) != null && value is String) {
              _earnedAt[key.toString()] = value;
            }
          });
        }
      }
    } catch (e, st) {
      // Corrupt storage resets the board instead of crashing a screen that
      // opens on every visit to Profile.
      _earnedAt.clear();
      logError('BadgeService.load', e, st);
    }
    _loaded = true;
    notifyListeners();
  }

  /// Re-reads for a newly active account (login / logout).
  Future<void> reload() async {
    _loaded = false;
    _loadFuture = null;
    _earnedAt.clear();
    justEarned.value = null;
    await load();
  }

  /// Forgets the trophy case entirely — storage AND the in-memory copy.
  ///
  /// Account deletion already clears SharedPreferences, but this singleton
  /// kept the deleted account's badges in memory and would have shown them to
  /// whoever signed in next, then saved them under the new account's key.
  Future<void> clear() async {
    _earnedAt.clear();
    _loaded = false;
    _loadFuture = null;
    justEarned.value = null;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AccountPartition.key(_prefsKey, await _suffix()));
    } catch (e, st) {
      logError('BadgeService.clear', e, st);
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AccountPartition.key(_prefsKey, await _suffix()),
        jsonEncode(_earnedAt),
      );
    } catch (e, st) {
      logError('BadgeService._save', e, st);
    }
  }

  /// Records [badge] if it is new. Returns true when it was just earned.
  Future<bool> _award(AppBadge badge) async {
    if (isEarned(badge.id)) return false;
    _earnedAt[badge.id] = DateTime.now().toIso8601String();
    await _save();
    notifyListeners();
    justEarned.value = badge;
    unawaited(syncToCloud());
    return true;
  }

  /// Key this account's trophy case is mirrored under in `userPreferences`.
  static const String cloudKey = 'badges';

  /// Uploads the whole trophy case to the account.
  ///
  /// Achievements were stored only on the phone, so a reinstall (or a second
  /// device) started with an empty case even though the account had earned
  /// them. The whole map is sent, merged on the server document, so a badge
  /// earned on one device survives on the next.
  Future<void> syncToCloud() async {
    if (_earnedAt.isEmpty) return; // never overwrite a cloud copy with nothing
    try {
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      final backup = await MealSyncService.fetchPreferencesBackup(
        account: account,
      );
      if (!backup.available) return;
      if (AccountPartition.activeFromPrefs(prefs) != account) return;
      await mergeFromCloud(backup.data?[cloudKey]);
      await MealSyncService.syncPreferences({
        cloudKey: jsonEncode(_earnedAt),
      }, account: account);
    } catch (e, st) {
      logError('BadgeService.syncToCloud', e, st);
    }
  }

  /// Unions badges saved on the ACCOUNT into the local trophy case.
  ///
  /// [raw] is the JSON string stored under [cloudKey] (or anything else; a
  /// malformed value is ignored rather than allowed to break the board). When
  /// both copies hold the same badge the EARLIER date wins, so the card keeps
  /// saying when it was really earned.
  Future<bool> mergeFromCloud(Object? raw) async {
    if (raw is! String || raw.trim().isEmpty) return false;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return false;
    }
    if (decoded is! Map) return false;
    await load();
    var changed = false;
    decoded.forEach((key, value) {
      final id = key.toString();
      if (AppBadge.byId(id) == null || value is! String) return;
      final local = _earnedAt[id];
      if (local == null) {
        _earnedAt[id] = value;
        changed = true;
        return;
      }
      final localDate = DateTime.tryParse(local);
      final cloudDate = DateTime.tryParse(value);
      if (localDate != null &&
          cloudDate != null &&
          cloudDate.isBefore(localDate)) {
        _earnedAt[id] = value;
        changed = true;
      }
    });
    if (!changed) return false;
    await _save();
    notifyListeners();
    return true;
  }

  /// Pulls the account's trophy case and merges it in. Best effort: offline is
  /// not an error here, because the local copy still stands on its own.
  Future<void> restoreFromCloud() async {
    try {
      final cloud = await MealSyncService.fetchPreferences();
      await mergeFromCloud(cloud?[cloudKey]);
    } catch (e, st) {
      logError('BadgeService.restoreFromCloud', e, st);
    }
  }

  /// Called after a meal is stored. [totalMeals] is the new total, so the
  /// caller (MealStore) does not have to be imported here.
  Future<void> noteMealLogged(int totalMeals) async {
    await load();
    if (totalMeals <= 0) return;
    await _award(AppBadge.firstBite);
    if (totalMeals >= tenPlatesCount) await _award(AppBadge.tenPlates);
  }

  /// Called after a weigh-in is saved. The value is never inspected — one
  /// recorded weight earns the badge, and no weight ever loses it.
  Future<void> noteWeighIn() async {
    await load();
    await _award(AppBadge.firstWeighIn);
  }

  /// Called when the macro-target streak advances.
  Future<void> noteStreak(int days) async {
    await load();
    if (days >= weekStreak) await _award(AppBadge.weekWarrior);
    if (days >= fortnightStreak) await _award(AppBadge.fortnightFlame);
  }

  /// Re-applies badges the user has ALREADY qualified for but has no record
  /// of — everyone who was logging before achievements shipped.
  ///
  /// Deliberately silent: nothing pops up for a milestone reached weeks ago.
  /// The earning date is "now", because the real date was never stored; the
  /// board uses it as "when we noticed", which is why it is only ever shown
  /// on earned cards.
  Future<void> backfillFromHistory({
    required int totalMeals,
    required int streakDays,
    required bool hasWeighIn,

    /// The calorie-goal days on record, so a streak badge can carry the day the
    /// run was actually completed instead of today.
    List<String> hitDates = const [],
  }) async {
    await load();
    final before = _earnedAt.length;
    if (totalMeals > 0) _recordSilently(AppBadge.firstBite);
    if (totalMeals >= tenPlatesCount) _recordSilently(AppBadge.tenPlates);
    if (hasWeighIn) _recordSilently(AppBadge.firstWeighIn);
    if (streakDays >= weekStreak) {
      _recordSilently(
        AppBadge.weekWarrior,
        earnedOn: _streakReachedOn(hitDates, weekStreak),
      );
    }
    if (streakDays >= fortnightStreak) {
      _recordSilently(
        AppBadge.fortnightFlame,
        earnedOn: _streakReachedOn(hitDates, fortnightStreak),
      );
    }
    if (_earnedAt.length != before) {
      await _save();
      notifyListeners();
      // The backfill is how an account that earned badges before this build
      // ever existed gets a cloud copy to restore from: every award path below
      // pushes the whole map, so the first launch after updating uploads it.
      unawaited(syncToCloud());
    }
  }

  void _recordSilently(AppBadge badge, {DateTime? earnedOn}) {
    _earnedAt.putIfAbsent(
      badge.id,
      () => (earnedOn ?? DateTime.now()).toIso8601String(),
    );
  }

  /// The day a run of [length] consecutive banked days was completed, or null
  /// when the history never reached it.
  static DateTime? _streakReachedOn(List<String> hitDates, int length) {
    final days =
        hitDates
            .map(DateTime.tryParse)
            .whereType<DateTime>()
            .map((d) => DateTime(d.year, d.month, d.day))
            .toList()
          ..sort();
    if (days.isEmpty) return null;
    var run = 1;
    if (run >= length) return days.first;
    for (var i = 1; i < days.length; i++) {
      run = days[i].difference(days[i - 1]).inDays == 1 ? run + 1 : 1;
      if (run >= length) return days[i];
    }
    return null;
  }

  /// Test hook: forget everything loaded so the next [load] re-reads prefs.
  @visibleForTesting
  void resetForTest() {
    _earnedAt.clear();
    _loaded = false;
    _loadFuture = null;
    justEarned.value = null;
  }
}
