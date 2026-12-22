import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show kDebugMode, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'services/admin_dashboard_service.dart';
import 'app.dart';
import 'l10n/app_localizations.dart';
import 'services/currency_service.dart';
import 'services/meal_image_store.dart';
import 'services/meal_store.dart';
import 'models/diet_profile.dart';
import 'services/notification_service.dart';
import 'services/razorpay_service.dart';
import 'services/play_billing_service.dart';
import 'services/billing_distribution.dart';
import 'services/app_locale.dart';
import 'services/habit_store.dart';
import 'services/weight_store.dart';
import 'services/measurement_units.dart';
import 'services/subscription_service.dart';
import 'services/recent_food_service.dart';
import 'services/meal_sync_service.dart';
import 'services/account_preferences_backup.dart';
import 'services/crash_reporting.dart';
import 'services/badge_service.dart';
import 'services/meal_streak_service.dart';
import 'services/scan_gate.dart';
import 'services/pending_sync_queue.dart';
import 'services/leaderboard_remote.dart';
import 'services/league_invite.dart';
import 'services/friends_league_service.dart';
import 'services/leaderboard_service.dart';
import 'services/step_counter_service.dart';
import 'services/account_partition.dart';
import 'services/onboarding_recovery_store.dart';
import 'core/app_nav.dart';
import 'core/theme.dart';

Future<void> main() async {
  // ── Global crash safety net ────────────────────────────────────────
  // Last line of defense behind the guarded startup steps: any framework
  // error and any uncaught platform/zone error is logged and swallowed
  // instead of terminating the isolate. Previously an unhandled error at
  // launch left the app stuck on a black screen, unable to open.
  //
  // Both handlers also forward to Crashlytics, so a release crash leaves a
  // trace instead of vanishing into a `debugPrint` nobody reads.
  // These three handlers all SWALLOW the error and let the app keep running,
  // so they are reported as NON-fatal. Marking them fatal inflated the crash
  // count with errors that never crashed anything and dragged the crash-free
  // rate down for every user who hit a single failed frame build. A genuinely
  // fatal crash is still reported as fatal by the platform itself.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    CrashReporting.record(
      details.exception,
      details.stack,
      reason: details.context?.toString() ?? 'Flutter framework error',
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    CrashReporting.record(error, stack, reason: 'Uncaught platform error');
    // Swallow in release (the app must never die for users) but tell the user
    // something failed: swallowing alone left the app running with a broken
    // feature and nothing on screen to explain it.
    if (kReleaseMode) _announceUncaughtError();
    // Rethrow in debug so developers still see uncaught errors loudly.
    return kReleaseMode;
  };
  await runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // ── First frame first ─────────────────────────────────────────
      // Startup work used to be awaited *before* `runApp`, so the app showed
      // nothing but the native launch window (black in dark mode) until
      // Firebase, the notification plugin and every local store had finished
      // — several seconds on a cold start or a busy device. The splash now
      // paints immediately and `_bootstrap()` runs behind it.
      runApp(MacroSnapApp(startup: Future<void>(_bootstrap)));

      // One quick platform call for the portrait lock. It used to be AWAITED
      // ahead of runApp — "it decides how the first frame is laid out" — but
      // it is a platform channel like any other: on a handful of devices the
      // answer simply never comes on some launches, and until runApp ran the
      // window showed nothing but the native background. Eight seconds of
      // black for a sidebar of code that does not need to precede the first
      // frame is a bad trade, so it now runs in the background, guarded.
      unawaited(
        _guardStartup(
          () => SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
          ]),
          'orientation lock',
        ),
      );
    },
    (error, stack) {
      CrashReporting.record(error, stack, reason: 'Uncaught zone error');
    },
  );
}

/// Everything that used to block `runApp()`.
///
/// Every step is guarded so a corrupted local file, an unreachable backend,
/// or a plugin failure can never leave the user stuck on the splash. The
/// independent steps of each phase run together: the phases themselves stay
/// ordered (plugins → local data → background restore) because later steps
/// assume the earlier ones are ready.
Future<void> _bootstrap() async {
  await _guardStartup(AppLocale.instance.load, 'AppLocale.load');
  await _guardStartup(() async {
    final prefs = await SharedPreferences.getInstance();
    await AccountPartition.migrateLegacyAccountIdentifierPreference(prefs);
  }, 'account identifier preference migration');

  // ── Phase 1: plugins and account state ───────────────────────────
  await Future.wait<void>([
    _guardStartup(_initFirebase, 'Firebase.initializeApp'),
    // Which currency the Pro price is shown in. Read once here so every
    // submit price label on the paywall (and in the reminder copy) is already
    // resolved when the first screen builds.
    _guardStartup(
      () => CurrencyService.instance.refresh(),
      'CurrencyService.refresh',
    ),
    _guardStartup(
      () => MealImageStore.loadRetention(),
      'MealImageStore.loadRetention',
    ),
  ]);

  await _guardStartup(
    () => SubscriptionService.instance.load(resolveAdmin: false),
    'SubscriptionService.load',
  );

  // The Play Install Referrer, read in the background at launch. An invite for
  // someone without the app arrives as `referrer=join_code=CODE` on the
  // install, and this is what turns it into the pending invite MainShell
  // applies once the shell is up. Started here, awaited there — a fresh
  // install signs in long before this finishes, and the read is memoised.
  unawaited(
    _guard(
      LeagueInvite.captureInstallReferrer,
      'LeagueInvite.captureInstallReferrer',
    ),
  );

  // Bind the admin-claim listener: Firebase restores the session after
  // `load()` has already run, so this is what grants lifetime Pro to the
  // owner (and strips a leaked marker when someone else signs in).
  SubscriptionService.instance.bindAuth();

  // Verify the paid subscription against the server (Firestore user doc, then
  // the backend as a backfill fallback) — the source of truth — so paying
  // users get Pro restored on reinstall/device change even before opening the
  // subscription screen. (Fire-and-forget, so a slow network never delays the
  // first screen.)
  unawaited(
    _guard(
      () => SubscriptionService.instance.verifyServerSubscription(),
      'SubscriptionService.verifyServerSubscription',
    ),
  );

  // ── Phase 2: local data ──────────────────────────────────────────
  // Move the active account's stored data onto its current partition suffix
  // BEFORE any store reads it: this is what carries an existing install
  // through the collision fix, and onboarding's pre-login data into the
  // account that has since signed in.
  await _guardStartup(
    () async =>
        AccountPartition.ensureCurrent(await SharedPreferences.getInstance()),
    'AccountPartition.ensureCurrent',
  );

  // One identity, two keys. Older builds set only one of them — login wrote
  // `nickname`, the profile editor wrote `name` — so a name could look saved on
  // one screen and lost on another (and on the leaderboard). Heal whichever is
  // missing from the other, once, before any screen reads it.
  await _guardStartup(() async {
    final prefs = await SharedPreferences.getInstance();
    final setupRecovery = await OnboardingRecoveryStore.recover(
      prefs,
      AccountPartition.suffix(AccountPartition.activeFromPrefs(prefs)),
    );
    final recoveredName = setupRecovery?['name'];
    final name = (recoveredName is String && recoveredName.isNotEmpty
        ? recoveredName
        : prefs.getString('name') ?? '').trim();
    final nickname = (prefs.getString('nickname') ?? '').trim();
    if (name.isEmpty && nickname.isNotEmpty) {
      await prefs.setString('name', nickname);
    } else if (nickname.isEmpty && name.isNotEmpty) {
      await prefs.setString('nickname', name);
    }
    // Publish the healed name before the shell exists, so Home's first frame
    // already has it instead of painting a placeholder and swapping.
    userNameNotifier.value = name.isNotEmpty ? name : nickname;
  }, 'Name reconciliation');

  // Each of these is an independent prefs/file read, so they run together
  // instead of one after another. Local data is what the first real screen
  // draws; cloud restore stays in the background.
  await Future.wait<void>([
    _guardStartup(
      () => MeasurementUnits.instance.load(),
      'MeasurementUnits.load',
    ),
    _guardStartup(() => MealStore.instance.load(), 'MealStore.load'),
    _guardStartup(
      () => RecentFoodService.instance.load(),
      'RecentFoodService.load',
    ),
    _guardStartup(
      () => DietPlanService.instance.load(restoreCloud: false),
      'DietPlanService.load',
    ),
    _guardStartup(() => HabitStore.instance.load(), 'HabitStore.load'),
    _guardStartup(() => WeightStore.instance.load(), 'WeightStore.load'),
    // Read before the shell exists so the surfaces that show these on the
    // first frame have a real value instead of a placeholder that swaps a
    // moment later: the streak flame, the scan badge and the week's points.
    _guardStartup(() => MealStreakService.load(), 'MealStreakService.load'),
    _guardStartup(
      () => ScanGate.getScansRemaining(),
      'ScanGate.getScansRemaining',
    ),
    _guardStartup(
      () => LeaderboardService.instance.load(),
      'LeaderboardService.load',
    ),
  ]);

  unawaited(_guard(DietPlanService.instance.load, 'DietPlanService restore'));
  if (BillingDistribution.razorpayCheckoutSupported) {
    unawaited(_guard(() async => RazorpayService.init(), 'RazorpayService.init'));
  }
  if (BillingDistribution.playBillingSupported) {
    unawaited(_guard(() async => PlayBillingService.instance.start(), 'PlayBillingService.start'));
  }

  // Cloud writes that failed in an earlier session are replayed from here on:
  // the queue needs the loaded history to do it, and it re-arms itself on
  // every resume so a phone that comes back onto WiFi catches up on its own.
  PendingSyncQueue.instance.mealSource = MealStore.instance.mealsForBackup;
  PendingSyncQueue.instance.retryAdditionalBackups = () => _guard(() async {
    await Future.wait<void>([
      HabitStore.instance.retryBackup(),
      RecentFoodService.instance.retryBackup(),
      WeightStore.instance.retryBackup(),
      LeaderboardRemote.instance.syncSteps().then((_) {}),
      _restoreUserPreferences(),
      _retryDietProfileBackup(),
    ]);
  }, 'Account backup retry');
  PendingSyncQueue.instance.start();

  // The phone's own step counter — NOT Health Connect. It is started on every
  // launch so a day's walking is counted and scored even for a user who never
  // installed or authorised a health app; the permission dialog itself belongs
  // to the Health tab, so this only resumes a grant that already exists.
  unawaited(
    _guard(() async {
      await StepCounterService.instance.start();
    }, 'StepCounterService.start'),
  );

  // Leaderboard points are derived from the stores loaded above (meals,
  // habits, water, weigh-ins), so it is attached once they are ready and then
  // keeps itself current by listening to them and to the step sensor.
  unawaited(
    _guard(
      LeaderboardService.instance.attach,
      'LeaderboardService.attach',
    ).then(
      // Restore the join from the server first (a reinstall has no local
      // flag, and asking a joined account to join again was the bug), then push
      // this device's activity so the week is scored server-side.
      (_) => _guard(() async {
        // Steps are the account's data whether or not it joined a board, so
        // this pull runs for every signed-in account — it is what brings a
        // reinstall's step history back.
        await LeaderboardRemote.instance.restoreSteps();
        await LeaderboardRemote.instance.restoreFromServer();
        await LeaderboardRemote.instance.syncWithServer();
      }, 'LeaderboardRemote.restore+sync'),
    ),
  );
  // Every point change (a meal, a habit, water, a weigh-in, a step batch) is
  // pushed to the server shortly after it happens. Without this the server only
  // heard from a device that opened the Rank page, so a user who never opened
  // it lost yesterday's movement when the app was reinstalled.
  LeaderboardService.instance.addListener(_scheduleLeaderboardPush);

  unawaited(_guard(PendingSyncQueue.instance.drain, 'PendingSyncQueue.drain'));

  // Achievements shipped after these users had already been logging, so their
  // history holds milestones the badge store has no record of. Re-apply them
  // silently (no toast for something earned weeks ago); this also repairs a
  // device change, where the local trophy case starts empty.
  final localBadges = _guard(_backfillBadges, 'BadgeService.backfill');

  // ── Phase 3: background restore (never blocks the UI) ────────────
  // Run the achievements backfill again once the cloud merge lands: on a new
  // phone the local meal list is empty at launch, so the check in Phase 2 has
  // nothing to count. Idempotent, so the second pass only adds what the merge
  // brought in.
  unawaited(
    _guard(() async {
      await MealStore.instance.cloudSynced;
      await localBadges;
      await _backfillBadges();
    }, 'BadgeService.backfill after cloud restore'),
  );

  // One-time local cleanup for versions pre-1.5: the recipe feature is gone,
  // but a device that upgraded carries its leftover keys — the legacy
  // 'recipes' store and one 'recipes_<account>' blob per signed-in account —
  // and nothing else ever deletes them. Remove them all; now that nothing
  // reads them, they are dead data (the privacy policy promises no custom
  // recipes are collected, so nothing should linger either).
  // Remove preferences from previous appearance experiments.
  unawaited(
    _guard(() async {
      final prefs = await SharedPreferences.getInstance();
      final leftovers = prefs.getKeys().where((k) {
        return k == 'recipes' ||
            k.startsWith('recipes_') ||
            k == 'theme_mode' ||
            k == 'appearance_dark';
      }).toList();
      for (final key in leftovers) {
        await prefs.remove(key);
      }
      if (leftovers.isNotEmpty) {
        logDiagnostic(
          '🧹 removed ${leftovers.length} obsolete prefs: $leftovers',
        );
      }
    }, 'Remove obsolete recipe/theme prefs'),
  );

  unawaited(_restoreUserPreferences());

  // Restore ALL reminders every launch — the OS drops scheduled alarms
  // on reinstall/update/force-stop, and without this, reminders
  // silently stop working. (Fire-and-forget, error-guarded.)
  unawaited(
    _guard(() async {
      await NotificationService().init();
      logDiagnostic(
        '📋 Reminder plan:\n${NotificationService.debugDescribe().join('\n')}',
      );
      await NotificationService().restoreAllReminders(
        HabitStore.instance.habits,
        subscribedDate: SubscriptionService.instance.subscribedAt,
      );
      // Best-effort diagnostic: plan-vs-OS mismatch visibility (e.g.
      // "plan says 5, OS holds 0" when alarms were silently dropped).
      await NotificationService().logPendingCount();
    }, 'NotificationService reminders'),
  );
}

Timer? _leaderboardPushTimer;

/// Debounced push of this week's activity to the server.
///
/// Debounced on purpose: three water glasses, a meal and a step batch are one
/// request, and the backend rate-limits the route to 12/minute. A user who has
/// not joined sends nothing — browsing a board must not publish a score.
void _scheduleLeaderboardPush() {
  final service = LeaderboardService.instance;
  _leaderboardPushTimer?.cancel();
  _leaderboardPushTimer = Timer(const Duration(seconds: 8), () {
    // The account owns its step history whether or not it joined a board, so
    // the upload is unconditional for a signed-in user — browsing a board must
    // not publish a SCORE, but losing the steps was never intended.
    unawaited(LeaderboardRemote.instance.syncSteps());
    // The private league row is scored from the same facts. A no-op for an
    // account that belongs to no league (a cached flag short-circuits it).
    unawaited(FriendsLeagueService.instance.syncScore());
    if (!service.optIn || !service.hasLocation) return;
    unawaited(LeaderboardRemote.instance.syncWithServer());
  });
}

/// Rebuilds the trophy case from what is already on this device.
///
/// Badges are stored locally, so a new phone starts with an empty case even
/// for an account that has logged a hundred meals. Recomputing from the store
/// each launch makes the board self-healing: the same check awards the badge
/// on the next launch after a reinstall, with no server round-trip.
Future<void> _backfillBadges() async {
  await BadgeService.instance.backfillFromHistory(
    totalMeals: MealStore.instance.allMeals.length,
    streakDays: await MealStreakService.getCurrent(),
    // Not `entries.isNotEmpty`: the BMI screen seeds the profile weight, and
    // counting a seed would award "First Weigh-In" on the next launch — the
    // badge fix would have been undone here instead of at the seed.
    hasWeighIn: WeightStore.instance.hasRealWeighIn,
    // Streak badges record the day the run was completed, not the day this
    // launch noticed it.
    hitDates: await MealStreakService.bankedDates(),
  );
  // Push the case even when the backfill found nothing new: an account whose
  // trophies were all earned before this build shipped has a complete local
  // map and no cloud copy at all, so an award-only upload would leave the
  // reinstall hole open for exactly the people who have the most to lose.
  // A guest (or an offline device) is a no-op inside this call.
  unawaited(BadgeService.instance.syncToCloud());
}

Future<void> _initFirebase() async {
  await Firebase.initializeApp();
  logDiagnostic('✅ Firebase initialized successfully');
  // Crash reporting needs a live Firebase app, so it starts here rather than
  // in `main()`. Release-only and best-effort by design (see CrashReporting).
  unawaited(_guard(CrashReporting.init, 'CrashReporting.init'));
  await _initAppCheck();
  unawaited(AdminDashboardService.reportPlayLaunch());
}

bool _uncaughtErrorAnnounced = false;

/// Tells the user that something failed while the app kept running.
///
/// Once per session — a burst of uncaught async errors must not bury the screen
/// in snackbars — and only when the app is actually mounted, so an error during
/// startup says nothing rather than leaving a message nobody is there to read.
void _announceUncaughtError() {
  if (_uncaughtErrorAnnounced) return;
  final messenger = appMessengerKey.currentState;
  if (messenger == null) return;
  _uncaughtErrorAnnounced = true;
  messenger.showSnackBar(
    SnackBar(
      content: Text((AppLocalizations.of(messenger.context) ?? lookupAppLocalizations(const Locale('en'))).unexpectedAppError),
    ),
  );
}

/// Attests that requests come from this app, not from a script holding the
/// Firebase API key (which ships inside `google-services.json` and is therefore
/// public). Releases use Play Integrity; debug builds use the debug provider,
/// whose token must be added in Firebase Console → App Check → Manage debug
/// tokens.
///
/// **Enforcement is a console setting, not this call.** Until App Check is
/// enforced for Firestore/Authentication, this only *collects* attestation.
/// Check the console metrics for the Play build and direct APK before changing
/// enforcement. Activation is best-effort and never blocks startup.
Future<void> _initAppCheck() async {
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (e, st) {
    logError('main._initAppCheck', e, st);
  }
}

/// Runs a single startup step, swallowing any error so one failure can
/// never block the app. Returns normally even when [fn] throws.
///
/// No timeout here: this is used for background work (cloud restore, reminder
/// rescheduling) that is allowed to take its time.
Future<void> _guard(Future<void> Function() fn, String label) async {
  try {
    await fn();
  } catch (e, st) {
    logError('main._guard($label)', e, st);
  }
}

/// A step the first screen actually waits for.
///
/// Bounded per step, so one wedged platform channel fails on its own after
/// [limit] instead of holding the splash until the app-level safety timeout —
/// which used to let every screen build on half-loaded data. The app-level
/// timeout in `app.dart` is now only a last resort.
Future<void> _guardStartup(
  Future<void> Function() fn,
  String label, {
  Duration limit = const Duration(seconds: 8),
}) async {
  try {
    await fn().timeout(limit);
  } on TimeoutException catch (e, st) {
    logError(
      'main._guardStartup($label) timed out after ${limit.inSeconds}s',
      e,
      st,
    );
  } catch (e, st) {
    logError('main._guardStartup($label)', e, st);
  }
}

final _restoredPreferenceAccounts = <String>{};
final _restoringPreferenceAccounts = <String>{};

Future<void> _retryDietProfileBackup() async {
  if (!await DietPlanService.instance.syncToCloud()) {
    await DietPlanService.instance.load();
  }
}

Future<void> _restoreUserPreferences() => _guard(() async {
  final prefs = await SharedPreferences.getInstance();
  final account = AccountPartition.activeFromPrefs(prefs);
  if (AccountPartition.suffix(account).isEmpty ||
      _restoredPreferenceAccounts.contains(account) ||
      !_restoringPreferenceAccounts.add(account)) {
    return;
  }
  try {
    final backup = await MealSyncService.fetchPreferencesBackup(
      account: account,
    );
    if (!backup.available ||
        AccountPartition.activeFromPrefs(prefs) != account) {
      return;
    }
    final cloud = backup.data;
    await restoreAccountPreferences(prefs, account, cloud);
    if (AccountPartition.activeFromPrefs(prefs) != account) return;
    final cloudName = cloud?['name'];
    final localName = prefs.getString('name');
    if (localName == null && cloudName is String) {
      await prefs.setString('name', cloudName);
      userNameNotifier.value = cloudName;
    } else if (cloudName == null && localName != null) {
      await MealSyncService.syncPreferences({
        'name': localName,
      }, account: account);
    }
    final cloudStreak = cloud?['streakDates'];
    if (cloudStreak is String && cloudStreak.isNotEmpty) {
      await MealStreakService.mergeCloudDates(
        MealStreakService.jsonList(cloudStreak),
      );
    }
    await BadgeService.instance.load();
    await BadgeService.instance.mergeFromCloud(cloud?['badges']);
    _restoredPreferenceAccounts.add(account);
  } finally {
    _restoringPreferenceAccounts.remove(account);
  }
}, 'Preferences cloud restore');
