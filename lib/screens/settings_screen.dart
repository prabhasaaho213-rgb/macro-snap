import '../widgets/localized_text.dart';
import '../services/privacy_choices.dart';
import '../widgets/email_auth_dialog.dart';
import '../l10n/app_localizations.dart';
import '../services/app_locale.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

// Keep the explicit relative import for the login screen; onboarding is
// imported further down (see below the widget imports).

import '../services/auth_http.dart';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/haptics.dart';
import '../core/site_links.dart';
import '../widgets/animations.dart';
import '../core/theme.dart';
import '../models/diet_profile.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../widgets/snap_avatar.dart';
import '../services/badge_service.dart';
import '../services/account_partition.dart';
import '../services/account_export_service.dart';
import '../services/meal_streak_service.dart';
import '../services/meal_store.dart';
import '../services/meal_photo_sync.dart';
import '../services/pending_sync_queue.dart';
import '../services/step_goal_service.dart';
import '../services/weight_store.dart';
import '../services/habit_store.dart';
import '../services/leaderboard_service.dart';
import '../services/recent_food_service.dart';
import '../services/rate_us_service.dart';
import '../services/subscription_service.dart';
import '../services/gemini_service.dart';
import 'subscription_screen.dart';
import 'phone_login_screen.dart';
import 'onboarding_screen.dart';
import 'updates_screen.dart';
import 'profile_screen.dart';
import 'diet_plan_screen.dart';
import 'referral_screen.dart';
import '../services/crash_reporting.dart';

/// The account-deletion flow, as top-level functions so it can be opened from
/// BOTH Settings and the Profile quick-action — Profile is a top-level tab now
/// and "delete my account" is exactly the kind of task the brainstorm wanted
/// one tap away there.
///
/// Behaviour is byte-for-byte the old Settings flow: guests only wipe local
/// data, signed-in users confirm, the backend wipes the cloud account and
/// leaves a tombstone, then local data wipes and the app lands on login.
Future<bool?> confirmAccountDeletion(
  BuildContext context,
  bool isDark, {
  required String title,
  required String body,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
      shape: RoundedRectangleBorder(
        side: StitchTokens.popupBorder,
        borderRadius: BorderRadius.circular(20),
      ),
      icon: const Icon(
        Icons.delete_forever_outlined,
        color: StitchTokens.error,
      ),
      title: Text(title),
      content: Text(body, style: const TextStyle(fontSize: 13, height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const LocalizedText(AppText.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(
            backgroundColor: MacroSnapTheme.neonPink,
            foregroundColor: Colors.white,
          ),
          child: const LocalizedText(AppText.delete),
        ),
      ],
    ),
  );
}

/// Removes the ACTIVE account's local data — and nothing else.
///
/// This used to be `prefs.clear()`, which wiped the whole device. Habits,
/// water, weight history, recent foods and badges are stored per account as
/// `<base>_<suffix>` (see [AccountPartition]), so deleting one account also
/// erased every other account's data on the same phone. The two file-backed
/// stores (meals, diet profile) get the same treatment, and the in-memory
/// singletons are reloaded so no deleted account survives in memory.
Future<void> _wipeAccountData(SharedPreferences prefs) async {
  final suffix = AccountPartition.suffix(
    AccountPartition.activeFromPrefs(prefs),
  );

  // The trophy case first, while `phone` still resolves to this account's
  // key — clearing it after the session keys would target the guest slot.
  await BadgeService.instance.clear();

  await AccountPartition.removeAccountData(prefs, suffix: suffix);

  // The two stores that live in files rather than prefs.
  try {
    final dir = await getApplicationDocumentsDirectory();
    for (final base in const ['meals', 'diet_profile']) {
      final file = File(
        '${dir.path}/${AccountPartition.key(base, suffix)}.json',
      );
      if (await file.exists()) await file.delete();
    }
  } catch (e, st) {
    logError('_wipeAccountData(files)', e, st);
  }

  for (final key in _sessionPrefKeys) {
    await prefs.remove(key);
  }
  for (final key
      in prefs.getKeys().where((k) => k.startsWith('nav_ab')).toList()) {
    await prefs.remove(key);
  }

  // The calorie-goal streak is stored globally, so it would otherwise be
  // inherited by the next account on this device.
  await MealStreakService.clear();

  // Drop the in-memory copies too: the singletons would otherwise serve the
  // deleted account's data to whoever signs in next.
  await MealStore.instance.reload();
  await HabitStore.instance.reload();
  await WeightStore.instance.reload();
  await RecentFoodService.instance.reload();
  await LeaderboardService.instance.reload();
  await StepGoalService.instance.reload();
  await DietPlanService.instance.load();
}

/// Keys that belong to whoever is signed in, not to a storage partition.
const List<String> _sessionPrefKeys = [
  AccountPartition.accountIdentifierPreferenceKey,
  AccountPartition.legacyAccountIdentifierPreferenceKey,
  'email',
  'photo_url',
  'name',
  'nickname',
  'last_sync',
  'onboarding_v2_done',
  'subscription_offered',
  'subscribed',
  'subscribed_at',
  'pro_until',
  'trial_ends_at',
  'updates_seen_version',
  'scan_count',
  'scan_day',
  'server_scan_used',
  'server_scan_limit',
  'server_scan_day',
  'server_scan_reset',
  'first_log_celebrated_day',
  'goal_celebrated_day',
];

/// Wipes the active account's local data, signs out of Firebase/Google,
/// and returns to the login screen.
Future<void> wipeLocalAndSignOut(BuildContext context) async {
  try {
    // Firebase Auth has no instance-level deleteUser(); the correct API is
    // delete() on the currently signed-in user.
    await FirebaseAuth.instance.currentUser?.delete();
  } catch (e, st) {
    // delete() needs a recent login; fall back to plain signOut.
    logError('wipeLocalAndSignOut.deleteUser', e, st);
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e2, st2) {
      logError('wipeLocalAndSignOut.signOut', e2, st2);
    }
  }
  try {
    await GoogleSignIn().signOut();
  } catch (e, st) {
    logError('wipeLocalAndSignOut.googleSignOut', e, st);
  }
  // Clear THIS account's local data — not the whole device. This used to be
  // `prefs.clear()`, which also erased every other account's habits, water,
  // weight history and badges on the same phone. See [_wipeAccountData].
  try {
    final prefs = await SharedPreferences.getInstance();
    await _wipeAccountData(prefs);
  } catch (e, st) {
    logError('wipeLocalAndSignOut.wipeAccountData', e, st);
  }
  if (context.mounted) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const PhoneLoginScreen()),
      (route) => false,
    );
  }
}

/// What to tell the user when account deletion did not answer 200.
///
/// [status] is 0 when the request never got a reply at all. Everything else is
/// a real HTTP status, and they are not interchangeable: a 500 is the server's
/// problem, a 401 means the session is gone, and only "no reply" is the case
/// where "check your connection" is true.
String _deleteFailureMessage(int status) {
  if (status == 0) {
    return 'Could not reach the server to delete your account. '
        'Check your connection and try again.';
  }
  if (status == 401 || status == 403) {
    return 'Your sign-in has expired. Sign in again to check whether the '
        'account was deleted.';
  }
  if (status == 429) {
    return 'Too many attempts. Wait a minute and try again.';
  }
  if (status >= 500) {
    return 'The server could not complete the deletion (HTTP $status). '
        'Nothing was deleted — try again in a few minutes.';
  }
  return 'Deletion was refused (HTTP $status) and nothing was deleted. '
      'Email macrosnap7@gmail.com if this keeps happening.';
}

/// In-app self-service account deletion.
///
/// 1. Shows a confirmation dialog explaining this is permanent.
/// 2. Calls the backend `POST /account/delete`, which wipes all cloud data
///    (Firestore docs and the legacy tables) but keeps a tombstone of the
///    identifier (phone / email) — so the same identity cannot be farmed again
///    with a future pricing experiment by deleting and re-registering.
/// 3. Wipes this device's local data and signs out, returning to login.
Future<void> deleteAccountFlow(
  BuildContext context, {
  bool isDark = false,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final phone = AccountPartition.activeFromPrefs(prefs);
  final isGuest = phone.isEmpty || phone.startsWith('guest_');
  if (!context.mounted) return;

  if (isGuest) {
    // Guests have no server account to delete — just clear local data.
    final confirmed = await confirmAccountDeletion(
      context,
      isDark,
      title: appLabel(context, AppText.uiLabel2d0a71427cbe),
      body:
          'This removes all meals, habits and settings stored on this device. '
          'This cannot be undone.',
    );
    if (confirmed != true || !context.mounted) return;
    await wipeLocalAndSignOut(context);
    return;
  }
  final confirmed = await confirmAccountDeletion(
    context,
    isDark,
    title: appLabel(context, AppText.uiLabel2b349464ade6),
    body:
        'This permanently deletes your account and ALL associated data: '
        'meals, habits, diet plans, subscription and personal info. '
        'This cannot be undone. Google Play renewals will be stopped where the subscription is linked. '
        'Your current paid period may remain active in Play; check Google Play subscriptions for its status.\n\n'
        'Note: a one-way fingerprint of your sign-in email and deletion date '
        'stops counting after 24 months, but may remain stored until a later '
        'account deletion triggers cleanup. You can request earlier erasure.',
  );
  if (confirmed != true || !context.mounted) return;

  // Show a blocking progress dialog while we delete.
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ),
  );

  // 0 means "no reply at all"; anything else is the status the server chose.
  var serverStatus = 0;
  // 202 means the server deleted most of the account but could not finish
  // every step (a provider cancellation, a Firestore batch, the sign-in
  // record). `auth_deleted` says whether signing in again is still possible.
  var incomplete = false;
  var authDeleted = false;
  var incompleteMessage = '';

  var timedOut = false;
  Future<({int status, String body})?> sendDelete() async {
    try {
      // The token identifies the account being deleted — nothing else is sent.
      final uri = Uri.parse('${GeminiService.serverUrl}/account/delete');
      final res = await AuthHttp.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(const <String, dynamic>{}),
      ).timeout(const Duration(seconds: 20));
      return (status: res.statusCode, body: utf8.decode(res.bodyBytes));
    } on TimeoutException catch (e, st) {
      timedOut = true;
      logError('deleteAccountFlow.server', e, st);
      return null;
    } catch (e, st) {
      logError('deleteAccountFlow.server', e, st);
      return null;
    }
  }

  var reply = await sendDelete();
  // A timeout does not mean nothing happened: the server can finish wiping the
  // account after the app has stopped waiting, and it deletes the sign-in
  // record last. Asking again is the only way to find out — that retry is
  // refused with 401 once the Auth user is gone.
  var afterTimeout = false;
  if (reply == null && timedOut) {
    afterTimeout = true;
    timedOut = false;
    reply = await sendDelete();
  }
  if (reply != null) {
    serverStatus = reply.status;
    if (afterTimeout && (serverStatus == 401 || serverStatus == 404)) {
      // The first attempt finished the deletion; the retry was rejected because
      // the account no longer exists. Treat it as deleted rather than showing
      // "failed" for work that is already done.
      serverStatus = 200;
    }
    if (serverStatus == 202) {
      incomplete = true;
      try {
        final body = jsonDecode(reply.body);
        if (body is Map) {
          authDeleted = body['auth_deleted'] == true;
          final message = body['message'];
          if (message is String && message.isNotEmpty) {
            incompleteMessage = message;
          }
        }
      } on FormatException catch (_, st) {
        logError(
          'deleteAccountFlow.response',
          const FormatException('Invalid account deletion response'),
          st,
        );
      }
    }
  }

  if (!context.mounted) return;
  Navigator.of(context).pop(); // dismiss progress dialog

  if (incomplete && context.mounted) {
    // Partly deleted. Reporting it as "nothing was deleted" is false, and
    // reporting it as a clean deletion is worse: the user needs to know the
    // deletion is not finished and whether they can still sign in.
    logError(
      'deleteAccountFlow.server',
      StateError('account deletion answered HTTP 202 (incomplete)'),
      StackTrace.current,
    );
    if (authDeleted) {
      // The sign-in identity is gone, so this device has nothing left to keep.
      // Wipe locally so the next launch is a clean login, and say what is left.
      await wipeLocalAndSignOut(context);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            incompleteMessage.isEmpty
                ? 'Your account and sign-in were deleted, but some records are '
                      'still being cleared. Email macrosnap7@gmail.com if this '
                      'does not finish within a day.'
                : incompleteMessage,
          ),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          incompleteMessage.isEmpty
              ? 'Deletion did not finish. Retry in a few minutes, or email '
                    'macrosnap7@gmail.com.'
              : incompleteMessage,
        ),
      ),
    );
    return;
  }

  if (serverStatus == 503 && reply != null && context.mounted) {
    try {
      final data = jsonDecode(reply.body);
      if (data is Map && data['error'] == 'play_cancellation_failed') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: LocalizedText(AppText.uiGooglePlayCancellationCouldNotBeConfirmed55fbf9,
        )));
        return;
      }
    } on FormatException {
      // Fall through to the normal server error message.
    }
  }

  if (serverStatus != 200 || !context.mounted) {
    // Nothing was deleted — not the cloud account, not this device's copy — so
    // the user can retry or keep using the app.
    //
    // A non-200 reply used to be reported ONLY to the local log and shown as
    // "check your connection", which is wrong for every status except "no
    // reply" and invisible to Crashlytics. Report it and say what happened.
    if (serverStatus != 0) {
      logError(
        'deleteAccountFlow.server',
        StateError('account deletion answered HTTP $serverStatus'),
        StackTrace.current,
      );
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_deleteFailureMessage(serverStatus))),
      );
    }
    return;
  }

  await wipeLocalAndSignOut(context);
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// Seeded from the name already resolved this session, so the account card
  /// does not paint "User" and then swap to the real name.
  String _name = userNameNotifier.value.isNotEmpty
      ? userNameNotifier.value
      : 'User';
  String _email = '';

  /// Reads the chosen picture from the same store as Profile.
  String get _avatar => DietPlanService.instance.avatar ?? '';

  /// Seeded from the plan bootstrap already loaded, so the subscription row
  /// does not paint appLabel(context, AppText.uiLabelacb320d7f3e3) and then swap to "Manage Subscription".
  bool _subscribed = SubscriptionService.instance.isSubscribed;
  bool _isAdmin = SubscriptionService.instance.adminKnown == true;
  String? _subscribedDate = SubscriptionService.instance.subscribedAt;
  String? _proUntil = SubscriptionService.instance.proUntil;

  /// True while the newest release has not been opened from here yet —
  /// drives the dot on the "What's New" row. (This used to live on the
  /// bottom-nav Updates tab; the tab is gone, the badge moved with it.)
  bool _hasUnseenUpdate = false;

  /// True when the OS has notifications blocked for this app: reminders are
  /// scheduled but can never be delivered.
  bool _notificationsBlocked = false;
  bool _profileOpen = false;
  bool _backUpMealPhotos = false;

  String get _subscriptionSubtitle {
    if (_isAdmin) return appStrings(context).settingsLifetimePro;
    if (!_subscribed) return appStrings(context).settingsUnlockPro;
    final expiry = DateTime.tryParse(_proUntil ?? '');
    if (expiry != null) {
      return appStrings(context).settingsProUntil(expiry.toIso8601String().split('T').first);
    }
    final started = DateTime.tryParse(_subscribedDate ?? '');
    if (started != null) {
      return appStrings(context).settingsSubscribedSince(started.toIso8601String().split('T').first);
    }
    return appStrings(context).settingsProActive;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadNotificationState());
    // Pro can be granted or expire while this screen is open (server check,
    // admin claim, referral window ending). The account card and the
    // subscription row follow it instead of freezing the first reading.
    SubscriptionService.instance.addListener(_onSubscriptionChanged);
    DietPlanService.instance.addListener(_onProfileChanged);
    unawaited(_load());
    // Read the plan once, unconditionally. "Only when the profile is null"
    // kept whatever the previous account (or the guest before login) left in
    // memory, so the account card showed a stale face after a logout/login.
    unawaited(DietPlanService.instance.load());
  }

  @override
  void dispose() {
    SubscriptionService.instance.removeListener(_onSubscriptionChanged);
    DietPlanService.instance.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onSubscriptionChanged() {
    if (!mounted) return;
    setState(() {
      _subscribed = SubscriptionService.instance.isSubscribed;
      _subscribedDate = SubscriptionService.instance.subscribedAt;
      _proUntil = SubscriptionService.instance.proUntil;
    });
  }

  void _onProfileChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      // Identity first: the card used to paint "User" while the slower
      // subscription read ran, then swap to the real name.
      final prefs = await SharedPreferences.getInstance();
      final account = AccountPartition.activeFromPrefs(prefs);
      final backUpMealPhotos = await MealPhotoSyncService.enabled(
        account: account,
      );
      // _load() does several awaits; the screen can be popped before it
      // finishes, and setState() on a disposed State throws.
      if (!mounted) return;
      setState(() {
        _name =
            prefs.getString('name') ?? prefs.getString('nickname') ?? 'User';
        _email = prefs.getString('email') ?? '';
        _phone = AccountPartition.activeFromPrefs(prefs);
        _backUpMealPhotos = backUpMealPhotos;
        _hasUnseenUpdate =
            (prefs.getString(UpdatesScreen.seenVersionKey) ?? '') !=
            UpdatesScreen.latestVersion;
      });
      await SubscriptionService.instance.load();
      if (!mounted) return;
      setState(() {
        _subscribed = SubscriptionService.instance.isSubscribed;
        _subscribedDate = SubscriptionService.instance.subscribedAt;
        _proUntil = SubscriptionService.instance.proUntil;
      });
      final isAdmin = await SubscriptionService.instance.isAdmin();
      if (mounted) setState(() => _isAdmin = isAdmin);
    } catch (e, st) {
      logError('SettingsScreen._load', e, st);
    }
  }

  bool _hasProvider(String provider) {
    try {
      return FirebaseAuth.instance.currentUser?.providerData
          .any((entry) => entry.providerId == provider) == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _linkGoogle() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final signIn = GoogleSignIn(
      serverClientId: '562037381-u8bkrnf1mcl7k7ed6njq7ag46fefrera.apps.googleusercontent.com',
    );
    try {
      await signIn.signOut();
      final google = await signIn.signIn();
      if (google == null) return;
      if (google.email.toLowerCase() != user.email?.toLowerCase()) {
        throw StateError('Choose the Google account with the same email address.');
      }
      final auth = await google.authentication;
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return;
      await user.linkWithCredential(GoogleAuthProvider.credential(
        accessToken: auth.accessToken, idToken: auth.idToken,
      ));
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: LocalizedText(AppText.uiGoogleSignInLinked96cd28)));
      }
    } catch (error) {
      if (mounted) {
        final message = error is StateError ? error.message : 'Could not link Google sign-in. Try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _openProfile() async {
    if (_profileOpen) return;
    _profileOpen = true;
    try {
      await Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => const ProfileScreen()));
    } finally {
      _profileOpen = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMealPhotoBackup() async {
    final account = _phone;
    final enabled = !_backUpMealPhotos;
    await MealPhotoSyncService.setEnabled(account, enabled);
    if (!mounted || account != _phone) return;
    setState(() => _backUpMealPhotos = enabled);
    if (enabled) {
      final queue = PendingSyncQueue.instance;
      await queue.enqueueExistingPhotos(account, MealStore.instance.allMeals);
      unawaited(queue.drain());
    }
  }

  bool get _isGuest => _phone.isEmpty || _phone.startsWith('guest_');

  String _phone = '';

  Future<void> _upgradeFromGuest() async {
    final phone = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const PhoneLoginScreen()),
    );
    if (phone != null && mounted) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AccountPartition.accountIdentifierPreferenceKey,
        phone,
      );
      // Trigger cloud re-sync with new phone identifier. Every per-account
      // store moves, not just the three that used to be listed here — weight
      // history, recent foods and leaderboard state were left on the guest
      // partition in memory until the next launch.
      await MealStore.instance.reload();
      await HabitStore.instance.reload();
      await BadgeService.instance.reload();
      await WeightStore.instance.reload();
      await RecentFoodService.instance.reload();
      await LeaderboardService.instance.reload();
      // Those three reloads hit the network; the screen can be popped while
      // they run, so re-check before touching State.
      if (!mounted) return;
      // Those three reloads hit the network; the screen can be popped
      // while they run, so re-check before touching State.
      if (!mounted) return;
      setState(() => _phone = phone);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LocalizedText(AppText.uiAccountUpgradedYourDataIsNowLinked74cef4,
            ),
          ),
        );
      }
    }
  }

  Future<void> _logout(BuildContext context, bool isDark) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
        shape: RoundedRectangleBorder(
          side: StitchTokens.popupBorder,
          borderRadius: BorderRadius.circular(20),
        ),
        icon: const Icon(Icons.logout_outlined, color: StitchTokens.primary),
        title: const LocalizedText(AppText.uiSignOutOfMacroSnap),
        content: const LocalizedText(AppText.uiSignInAgainToAccessYourAccount2d5e20),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const LocalizedText(AppText.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: MacroSnapTheme.neonPink,
              foregroundColor: Colors.white,
            ),
            child: const LocalizedText(AppText.signOut),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await FirebaseAuth.instance.signOut();
    } catch (e, st) {
      logError('SettingsScreen._logout (FirebaseAuth)', e, st);
    }
    // Also clear the GoogleSignIn session so the cached account doesn't
    // silently auto-select on the next login — the user must pick again.
    try {
      await GoogleSignIn().signOut();
    } catch (e, st) {
      logError('SettingsScreen._logout (GoogleSignIn)', e, st);
    }
    final prefs = await SharedPreferences.getInstance();
    // Only clear auth/session keys — preserve subscription, habits, meals, settings
    await prefs.remove(AccountPartition.accountIdentifierPreferenceKey);
    await prefs.remove(AccountPartition.legacyAccountIdentifierPreferenceKey);
    await prefs.remove('email');
    await prefs.remove('photo_url');
    // The greeting name belongs to the account that just left; a stale value
    // here is how the next account briefly saw the previous one's name.
    userNameNotifier.value = '';
    await prefs.remove('last_sync');
    await prefs.remove('subscription_offered');
    // Logging out restarts the whole onboarding process (welcome → name →
    // details → goal → …) on the next launch/logout-nav, per spec.
    await prefs.remove('onboarding_v2_done');
    unawaited(MealStore.instance.reload());
    unawaited(HabitStore.instance.reload());
    unawaited(BadgeService.instance.reload());
    unawaited(WeightStore.instance.reload());
    unawaited(RecentFoodService.instance.reload());
    unawaited(LeaderboardService.instance.reload());
    unawaited(DietPlanService.instance.load());
    if (context.mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        // Onboarding first (nextScreen: login), so a returning user goes
        // through the full setup again before signing back in.
        MaterialPageRoute(
          builder: (_) =>
              OnboardingScreen(nextScreen: const PhoneLoginScreen()),
        ),
        (route) => false,
      );
    }
  }

  Future<void> _deleteAccount(BuildContext context, bool isDark) =>
      deleteAccountFlow(context, isDark: isDark);

  @override
  Widget build(BuildContext context) {
    final strings = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                StitchTokens.pageMargin,
                StitchTokens.gutterLg,
                StitchTokens.pageMargin,
                StitchTokens.gutterMd,
              ),
              child: Row(
                children: [
                  StitchIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: appLabel(context, AppText.uiLabel6aadac2f2b7a),
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                  const Expanded(
                    child: LocalizedText(AppText.settings,
                      textAlign: TextAlign.center,
                      style: StitchTokens.headlineMd,
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: appLabel(context, AppText.uiLabelfb39125df6db),
                    onSelected: _handleMoreAction,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'support',
                        child: LocalizedText(AppText.uiContactSupport),
                      ),
                      PopupMenuItem(value: 'rate', child: LocalizedText(AppText.uiRateUs)),
                      PopupMenuItem(
                        value: 'privacy',
                        child: LocalizedText(AppText.uiPrivacyPolicyba445c),
                      ),
                      PopupMenuItem(
                        value: 'export',
                        child: LocalizedText(AppText.exportYourData),
                      ),
                    ],
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: StitchTokens.surfaceContainer,
                        borderRadius: StitchTokens.borderMd,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.more_horiz_rounded,
                        size: 20,
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  StitchTokens.pageMargin,
                  0,
                  StitchTokens.pageMargin,
                  StitchTokens.pageMargin,
                ),
                children: [
                  Tooltip(
                    message: 'Open profile',
                    child: StitchSurface(
                      color: StitchTokens.surfaceContainer,
                      radius: StitchTokens.radiusXl,
                      padding: const EdgeInsets.all(StitchTokens.gutterLg),
                      onTap: _openProfile,
                      child: Row(
                        children: [
                          SnapAvatar(
                            avatar: _avatar,
                            size: 48,
                            fallbackInitial: _name,
                          ),
                          const SizedBox(width: StitchTokens.gutterMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: StitchTokens.gutterSm,
                                  runSpacing: StitchTokens.gutterXs,
                                  children: [
                                    Text(
                                      _name.isEmpty ? 'Profile' : _name,
                                      style: StitchTokens.titleLg,
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: StitchTokens.gutterSm,
                                        vertical: StitchTokens.gutterXs,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            StitchTokens.surfaceContainerHigh,
                                        borderRadius: BorderRadius.circular(
                                          StitchTokens.radiusFull,
                                        ),
                                      ),
                                      child: Text(
                                        _isAdmin || _subscribed
                                            ? 'PRO'
                                            : 'FREE',
                                        style: StitchTokens.labelSm.copyWith(
                                          color: _isAdmin || _subscribed
                                              ? StitchTokens.success
                                              : StitchTokens.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (_phone.isNotEmpty || _email.isNotEmpty)
                                  Text(
                                    _phone.isNotEmpty ? _phone : _email,
                                    style: StitchTokens.monoSm.copyWith(
                                      color: StitchTokens.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  _settingsGroup(appLabel(context, AppText.uiLabel4e45378ad62f), [
                    _settingTile(
                      Icons.workspace_premium_outlined,
                      _isAdmin
                          ? appLabel(context, AppText.uiLabel59f15787398d)
                          : (_subscribed
                                ? appLabel(context, AppText.uiLabel9041c6aa2c3d)
                                : appLabel(context, AppText.uiLabelacb320d7f3e3)),
                      _subscriptionSubtitle,
                      () => Navigator.push(
                        context,
                        habitFlowRoute(const SubscriptionScreen()),
                      ),
                      isDark,
                    ),
                    _settingTile(
                      Icons.auto_awesome_outlined,
                      appStrings(context).settingsWhatsNew(UpdatesScreen.latestVersion),
                      appLabel(context, AppText.uiLabeldcf5aff4a28c),
                      () async {
                        await Navigator.push(
                          context,
                          habitFlowRoute(const UpdatesScreen()),
                        );
                        if (mounted) setState(() => _hasUnseenUpdate = false);
                      },
                      isDark,
                      showBadge: _hasUnseenUpdate,
                    ),
                    if (_isGuest)
                      _settingTile(
                        Icons.person_add_rounded,
                        appLabel(context, AppText.uiLabel2dbf56d247fc),
                        appLabel(context, AppText.uiLabelf3c67a5c5bca),
                        _upgradeFromGuest,
                        isDark,
                      ),
                  ]),
                  _settingsGroup(appLabel(context, AppText.uiLabelbb501d7877eb), [
                    _settingTile(
                      Icons.group_add_rounded,
                      appLabel(context, AppText.inviteFriends),
                      appLabel(context, AppText.uiLabel54dd172cf5e1),
                      () => Navigator.push(
                        context,
                        habitFlowRoute(const ReferralScreen()),
                      ),
                      isDark,
                    ),
                  ]),
                  _settingsGroup(appLabel(context, AppText.uiLabeleff3a08cf341), [
                    if (!_hasProvider('password')) _settingTile(
                      Icons.alternate_email,
                      appLabel(context, AppText.uiLinkEmailSignIn),
                      appLabel(context, AppText.uiLabelaf623bffd693),
                      () => showDialog<bool>(context: context, builder: (_) => const EmailAuthDialog(link: true)),
                      isDark,
                    ),
                    if (!_hasProvider('google.com')) _settingTile(
                      Icons.link,
                      appLabel(context, AppText.uiLabelc9b1c8715eba),
                      appLabel(context, AppText.uiLabelee3ac85800d3),
                      _linkGoogle,
                      isDark,
                    ),
                  ]),
                  _settingsGroup(appLabel(context, AppText.uiLabel66962f72a088), [
                    _settingTile(
                      Icons.privacy_tip_outlined,
                      strings.consent,
                      appLabel(context, AppText.uiLabel1c1242097e7d),
                      () => Navigator.push(context, habitFlowRoute(const PrivacyChoicesScreen())),
                      isDark,
                    ),
                    if (!_isGuest)
                      _settingTile(
                        Icons.cloud_upload_outlined,
                        appLabel(context, AppText.uiLabel867738361b77),
                        '',
                        () => unawaited(_toggleMealPhotoBackup()),
                        isDark,
                        switchValue: _backUpMealPhotos,
                      ),
                    _settingTile(
                      Icons.language,
                      strings.language,
                      AppLocale.choices[AppLocale.instance.locale.value?.languageCode] ?? strings.systemDefault,
                      () async {
                        final selected = await showDialog<String>(
                          context: context,
                          builder: (dialogContext) => SimpleDialog(
                            title: Text(strings.language),
                            children: [
                              SimpleDialogOption(onPressed: () => Navigator.pop(dialogContext, 'system'), child: Text(strings.systemDefault)),
                              for (final entry in AppLocale.choices.entries)
                                SimpleDialogOption(onPressed: () => Navigator.pop(dialogContext, entry.key), child: Text(entry.value)),
                            ],
                          ),
                        );
                        if (selected != null) {
                          await AppLocale.instance.setLanguage(selected == 'system' ? null : selected);
                          if (mounted) setState(() {});
                        }
                      },
                      isDark,
                    ),
                    _settingTile(
                      Icons.dark_mode_outlined,
                      appLabel(context, AppText.uiLabelefb52e7172b7),
                      appLabel(context, AppText.uiLabel5aac96f20bd7),
                      null,
                      isDark,
                    ),
                    _settingTile(
                      Icons.notifications_outlined,
                      appLabel(context, AppText.uiLabel872fba086200),
                      _notificationsBlocked
                          ? appLabel(context, AppText.uiLabel8276fc8f3d9a)
                          : appLabel(context, AppText.uiLabel34a3bb6f0e08),
                      () => unawaited(openAppSettings()),
                      isDark,
                    ),
                    _settingTile(
                      Icons.tune_rounded,
                      appLabel(context, AppText.uiLabel693f0c8eb905),
                      appLabel(context, AppText.uiLabel8547c08a5dbe),
                      () => Navigator.push(
                        context,
                        habitFlowRoute(const DietPlanScreen()),
                      ),
                      isDark,
                    ),
                  ]),
                  const SizedBox(height: StitchTokens.gutterSm),
                  _settingsGroup('', [
                    _settingTile(
                      Icons.logout_rounded,
                      appLabel(context, AppText.signOut),
                      '',
                      () => _logout(context, isDark),
                      isDark,
                    ),
                    _settingTile(
                      Icons.delete_forever_outlined,
                      appLabel(context, AppText.uiLabela2e20a335700),
                      '',
                      () => _deleteAccount(context, isDark),
                      isDark,
                    ),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleMoreAction(String action) async {
    switch (action) {
      case 'support':
        final uri = Uri.parse('mailto:macrosnap7@gmail.com');
        if (await canLaunchUrl(uri)) await launchUrl(uri);
      case 'rate':
        final opened = await RateUsService.rateNowFromSettings();
        if (!opened && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: LocalizedText(AppText.uiCouldNotOpenGooglePlay)),
          );
        }
      case 'privacy':
        final uri = Uri.parse(SiteLinks.privacyPolicy);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      case 'export':
        await _showExportOptions();
    }
  }

  Future<void> _showExportOptions() async {
    final format = await showModalBottomSheet<AccountExportFormat>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            const LocalizedText(AppText.exportYourData, style: StitchTokens.headlineMd),
            const SizedBox(height: StitchTokens.gutterMd),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const LocalizedText(AppText.uiExportCSV),
              subtitle: const LocalizedText(AppText.uiMealLogAndNutritionfcc655),
              onTap: () => Navigator.pop(sheetContext, AccountExportFormat.csv),
            ),
            ListTile(
              leading: const Icon(Icons.code_rounded),
              title: const LocalizedText(AppText.uiExportJSON),
              subtitle: const LocalizedText(AppText.uiMealsHabitsWaterWeightAndDietProfileb197f6,
              ),
              onTap: () =>
                  Navigator.pop(sheetContext, AccountExportFormat.json),
            ),
          ],
        ),
      ),
    );
    if (!mounted || format == null) return;
    try {
      await shareAccountExport(format);
    } catch (error, stack) {
      logError('Settings.export', error, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LocalizedText(AppText.uiCouldNotExportYourDataTryAgain),
          ),
        );
      }
    }
  }

  Widget _settingsGroup(String title, List<Widget> rows) {
    return Padding(
      padding: EdgeInsets.only(
        top: title.isEmpty ? StitchTokens.gutterSm : StitchTokens.gutterXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(left: StitchTokens.gutterXs),
              child: Text(
                title.toUpperCase(),
                style: StitchTokens.labelSm.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: StitchTokens.gutterSm),
          ],
          StitchSurface.interactive(
            padding: const EdgeInsets.symmetric(
              horizontal: StitchTokens.gutterMd,
            ),
            child: Column(
              children: [
                for (var index = 0; index < rows.length; index++) ...[
                  if (index > 0)
                    const Divider(
                      height: 1,
                      color: StitchTokens.outlineVariant,
                    ),
                  rows[index],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Reads the notification permission so a blocked app can say so.
  ///
  /// Launch deliberately stays silent on a permanent denial (no dialog, no
  /// nag), which left reminders failing with nothing on screen to explain it.
  Future<void> _loadNotificationState() async {
    try {
      final status = await Permission.notification.status;
      if (!mounted) return;
      setState(() => _notificationsBlocked = status.isPermanentlyDenied);
    } catch (_) {
      // No permission plugin (tests, a build without it): keep the row hidden.
    }
  }

  Widget _settingTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback? onTap,
    bool isDark, {
    bool showBadge = false,
    bool? switchValue,
  }) {
    final destructive = title == 'Delete account';
    final notifications = title == appLabel(context, AppText.uiLabel872fba086200);
    final iconColor = destructive
        ? StitchTokens.error
        : title == 'Invite friends'
        ? StitchTokens.secondary
        : title == appLabel(context, AppText.uiLabelacb320d7f3e3) ||
              title == appLabel(context, AppText.uiLabel9041c6aa2c3d) ||
              title == appLabel(context, AppText.uiLabel59f15787398d)
        ? StitchTokens.emberOrange
        : title.startsWith('What’s new')
        ? StitchTokens.primary
        : StitchTokens.onSurfaceVariant;
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              Haptics.tap();
              onTap();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, size: 20, color: iconColor),
                if (showBadge)
                  Positioned(
                    right: -2,
                    top: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: StitchTokens.success,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: StitchTokens.surfaceContainerLow,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: StitchTokens.titleMd.copyWith(
                  color: destructive
                      ? StitchTokens.error
                      : StitchTokens.onSurface,
                ),
              ),
            ),
            if (onTap == null)
              Text(
                subtitle,
                style: StitchTokens.labelSm.copyWith(
                  color: StitchTokens.primary,
                ),
              )
            else if (notifications || switchValue != null)
              Switch(
                value: switchValue ?? !_notificationsBlocked,
                onChanged: (_) => onTap(),
                activeThumbColor: StitchTokens.onPrimaryContainer,
                activeTrackColor: StitchTokens.primaryContainer,
                inactiveThumbColor: StitchTokens.onSurfaceVariant,
                inactiveTrackColor: StitchTokens.surfaceContainerHigh,
              )
            else
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: StitchTokens.onSurfaceVariant,
              ),
          ],
        ),
      ),
    );
  }
}
