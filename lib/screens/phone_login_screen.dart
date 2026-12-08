import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import '../services/auth_http.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../models/diet_profile.dart';
import '../services/gemini_service.dart';
import '../services/badge_service.dart';
import '../services/meal_store.dart';
import '../services/meal_sync_service.dart';
import '../services/account_preferences_backup.dart';
import '../services/step_goal_service.dart';
import '../services/habit_store.dart';
import '../services/leaderboard_remote.dart';
import '../services/leaderboard_service.dart';
import '../services/recent_food_service.dart';
import '../services/step_counter_service.dart';
import '../services/weight_store.dart';
import '../services/subscription_service.dart';
import '../services/account_partition.dart';
import '../services/meal_streak_service.dart';
import '../services/pending_sync_queue.dart';
import '../widgets/nickname_prompt.dart';
import 'main_shell.dart';
import '../services/crash_reporting.dart';

class PhoneLoginScreen extends StatefulWidget {
  final String? returnRoute;
  const PhoneLoginScreen({super.key, this.returnRoute});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen>
    with SingleTickerProviderStateMixin {
  final _googleSignIn = GoogleSignIn(
    serverClientId:
        '562037381-u8bkrnf1mcl7k7ed6njq7ag46fefrera.apps.googleusercontent.com',
  );
  bool _loading = false;
  String _error = '';
  late AnimationController _shakeController;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _privacyRecognizer = TapGestureRecognizer()..onTap = _openPrivacyPolicy;
    // Load the saved character profile
    // their own look (gender, skin tone, build).
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    await DietPlanService.instance.load();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(
      'https://raw.githubusercontent.com/prabhasaaho213-rgb/macro-snap/master/PRIVACY_POLICY.md',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      // Clear any cached Google session first so the account chooser ALWAYS
      // appears — never silently reuse the last signed-in account.
      try {
        await _googleSignIn.signOut();
      } catch (e, st) {
        logError('PhoneLoginScreen._signInWithGoogle', e, st);
      }
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      if (!mounted) return;

      final googleAuth = await googleUser.authentication;
      if (!mounted) return;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final signIn = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final isNewUser = signIn.additionalUserInfo?.isNewUser == true;
      if (!mounted) return;

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('No user after sign in');

      final email = user.email ?? googleUser.email;
      final name = user.displayName ?? googleUser.displayName ?? 'User';
      final photoUrl = user.photoURL ?? googleUser.photoUrl;

      final prefs = await SharedPreferences.getInstance();

      // A DIFFERENT account is signing in on this phone. `name`/`nickname` are
      // the active session's identity, not the device's, so the previous
      // account's values have to go before anything reads them: otherwise the
      // new account greets the old name and /register saves it as its own.
      final previousAccount = prefs.getString('phone');
      if (previousAccount != null && previousAccount != email) {
        await prefs.remove('name');
        await prefs.remove('nickname');
        await prefs.remove('photo_url');
      }

      await prefs.setString('phone', email);
      await prefs.setString('email', email);
      await prefs.setBool('onboarding_v2_done', true);
      // The partition suffix just changed (a switch of account, or the old
      // collision-prone suffix → the current one). Move the local data NOW,
      // before anything reloads from it.
      await AccountPartition.ensureCurrent(prefs);
      final restoreProfile = DietPlanService.instance.load(preferCloud: true);
      final restorePreferences = MealSyncService.fetchPreferencesBackup(
        account: email,
      );
      final restoreNickname = NicknameStore.restoreFromServer(email);

      // EVERY per-account store has to be re-read here, not just the ones that
      // happened to be wired up. Weight history, recent foods and the
      // leaderboard kept the guest's (or the previous account's) copy in
      // memory until the next cold start — which also meant a reinstall showed
      // an empty weight trend and no recents right after signing in.
      // The leaderboard goes FIRST: its sync listens to the weight store, so
      // clearing its week before the other stores reload means no notification
      // can score the new account with the old one's points.
      await LeaderboardService.instance.reload();
      await WeightStore.instance.reload();
      await RecentFoodService.instance.reload();
      // The Pro flag belongs to an account too. Without this read the new
      // account inherits the previous one's Pro badge until some screen
      // happens to reload it.
      await SubscriptionService.instance.load();
      await Future.wait([
        restoreProfile,
        MealStore.instance.reload(),
        HabitStore.instance.reload(),
      ]);
      final backup = await restorePreferences;
      final cloudPrefs = backup.data;
      if (backup.available) {
        await restoreAccountPreferences(prefs, email, cloudPrefs);
      }
      await StepGoalService.instance.reload();
      final serverNickname = await restoreNickname;
      final cloudName = cloudPrefs?['name'];
      var nickname = prefs.getString('nickname');
      if (nickname == null || nickname.trim().isEmpty) {
        nickname =
            serverNickname ?? (cloudName is String ? cloudName.trim() : null);
      }
      final onboardingName = prefs.getString('name')?.trim() ?? '';
      if ((nickname == null || nickname.isEmpty) && onboardingName.isNotEmpty) {
        nickname = onboardingName;
      }
      if (nickname != null && nickname.isNotEmpty) {
        await prefs.setString('nickname', nickname);
      }
      // The sensor measures the PHONE; the steps and the points belong to the
      // ACCOUNT. Rebasing here means this account starts counting from this
      // moment instead of inheriting the previous account's total into its
      // partition — and it is what [resetForNewAccount] was written for.
      unawaited(StepCounterService.instance.resetForNewAccount());
      // The calorie-goal streak is cached per process and keyed per account.
      // Re-read it here, or a second account on this phone keeps showing the
      // streak the previous one banked.
      await MealStreakService.reload();
      // A saved nickname must NEVER be overwritten by the Google display
      // name — the greeting keeps the user's chosen nickname forever.
      await NicknameStore.persistLoginName(prefs, name);
      if (photoUrl != null) await prefs.setString('photo_url', photoUrl);

      // A failed nickname lookup does not make a returning account new.
      if (isNewUser && NicknameStore.shouldAskNickname(prefs)) {
        final chosen = mounted ? await showNicknamePrompt(context) : null;
        if (chosen != null && chosen.trim().isNotEmpty && mounted) {
          nickname = chosen.trim();
          await prefs.setString('nickname', nickname);
          await prefs.setString('name', nickname);
        }
      }
      // The greeting reads this synchronously. Without it, the shell's first
      // Home build after signing in could paint the previous account's name
      // and then swap to this one.
      userNameNotifier.value = (prefs.getString('name') ?? nickname ?? name)
          .trim();
      try {
        // The token identifies the account — only the chosen nickname travels.
        await AuthHttp.post(
          Uri.parse('${GeminiService.serverUrl}/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'name': nickname ?? name}),
        ).timeout(const Duration(seconds: 15));
      } catch (e, st) {
        logError('PhoneLoginScreen._signInWithGoogle (register)', e, st);
      }

      if (nickname != null && nickname.isNotEmpty) {
        unawaited(MealSyncService.syncPreferences({'name': nickname}));
      }
      if (mounted) {
        if (Navigator.of(context).canPop()) {
          Navigator.pop(context, email);
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const MainShell()),
          );
        }
      }
      // Pull in cloud backup for the newly active account in the background
      // (non-blocking so sign-in isn't stalled by the cloud fetch).
      // Pull this account's verified subscription state from the server.
      unawaited(SubscriptionService.instance.verifyServerSubscription());
      // Bring back THIS account's step history and name immediately: a fresh
      // install has neither locally, and waiting for the next launch showed an
      // empty week after signing in.
      unawaited(LeaderboardRemote.instance.restoreSteps());
      unawaited(LeaderboardRemote.instance.restoreFromServer());
      // Anything this account logged offline can upload now that it is active.
      unawaited(PendingSyncQueue.instance.drain());
      // Badges are partitioned per account too — without this the previous
      // account's trophy case stays on screen after a switch. The cloud copy is
      // merged back afterwards: a reinstall has no local trophies, and the ones
      // earned before it live on the account.
      unawaited(
        BadgeService.instance.reload().then(
          (_) => BadgeService.instance.restoreFromCloud(),
        ),
      );
    } catch (e, st) {
      logError('PhoneLoginScreen._signInWithGoogle', e, st);
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              e is PlatformException &&
                  e.code == 'sign_in_failed' &&
                  (e.message?.contains('ApiException: 10') ?? false)
              ? 'Google sign-in is not configured for this app build. Use the Play Store version.'
              : 'Could not sign in with Google. Please try again.';
        });
        _shakeController.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchTokens.pageMargin,
            vertical: StitchTokens.gutterXl,
          ),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: StitchTokens.gutterXl,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Stitch's camera brand mark, inset in a dark tile.
                            Container(
                              width: 96,
                              height: 96,
                              decoration: const BoxDecoration(
                                color: StitchTokens.surfaceContainer,
                                borderRadius: StitchTokens.borderXl,
                              ),
                              child: Center(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: const BoxDecoration(
                                    color: StitchTokens.primaryContainer,
                                    borderRadius: StitchTokens.borderMd,
                                  ),
                                  child: const Icon(
                                    Icons.photo_camera_rounded,
                                    size: 34,
                                    color: StitchTokens.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: StitchTokens.gutterXl),
                            Text(
                              'Welcome to MacroSnap',
                              textAlign: TextAlign.center,
                              style: StitchTokens.displayLgMobile.copyWith(
                                color: StitchTokens.onSurface,
                              ),
                            ),
                            const SizedBox(height: StitchTokens.gutterSm),
                            Text(
                              'Snap a photo, get your macros. Sync meals, streaks, and weight trends across your devices.',
                              textAlign: TextAlign.center,
                              style: StitchTokens.bodyMd.copyWith(
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: StitchTokens.gutterXl),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(
                                StitchTokens.gutterXl,
                              ),
                              decoration: const BoxDecoration(
                                color: StitchTokens.surfaceContainer,
                                borderRadius: StitchTokens.borderXl,
                              ),
                              child: Column(
                                children: [
                                  SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: FilledButton.icon(
                                      onPressed: _loading
                                          ? null
                                          : _signInWithGoogle,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: StitchTokens.onSurface,
                                        foregroundColor: StitchTokens.surface,
                                        disabledBackgroundColor:
                                            StitchTokens.surfaceContainerHigh,
                                        disabledForegroundColor:
                                            StitchTokens.onSurfaceVariant,
                                        textStyle: StitchTokens.labelLg,
                                        shape: const StadiumBorder(),
                                      ),
                                      icon: _loading
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: StitchTokens.surface,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.account_circle_rounded,
                                            ),
                                      label: Text(
                                        _loading
                                            ? 'Signing in…'
                                            : 'Log in with Google',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  if (_error.isNotEmpty) ...[
                                    const SizedBox(
                                      height: StitchTokens.gutterMd,
                                    ),
                                    AnimatedBuilder(
                                      animation: _shakeController,
                                      builder: (context, child) =>
                                          Transform.translate(
                                            offset: Offset(
                                              sin(
                                                    _shakeController.value *
                                                        4 *
                                                        3.14,
                                                  ) *
                                                  6,
                                              0,
                                            ),
                                            child: child,
                                          ),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(
                                          StitchTokens.gutterMd,
                                        ),
                                        decoration: BoxDecoration(
                                          color: StitchTokens.errorContainer
                                              .withValues(alpha: .28),
                                          borderRadius: StitchTokens.borderMd,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.error_outline_rounded,
                                              size: 18,
                                              color: StitchTokens.error,
                                            ),
                                            const SizedBox(
                                              width: StitchTokens.gutterSm,
                                            ),
                                            Expanded(
                                              child: Text(
                                                _error,
                                                style: StitchTokens.bodyMd
                                                    .copyWith(
                                                      color: StitchTokens.error,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: StitchTokens.gutterMd),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.cloud_done_rounded,
                                        size: 18,
                                        color: StitchTokens.success,
                                      ),
                                      const SizedBox(
                                        width: StitchTokens.gutterSm,
                                      ),
                                      Flexible(
                                        child: Text(
                                          'Automatic cloud backup & Pro restore',
                                          textAlign: TextAlign.center,
                                          style: StitchTokens.bodyMd.copyWith(
                                            color:
                                                StitchTokens.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: StitchTokens.gutterSm),
                child: RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: StitchTokens.labelSm.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                    children: [
                      const TextSpan(
                        text: 'By continuing you agree to MacroSnap Terms & ',
                      ),
                      TextSpan(
                        text: 'Privacy Policy',
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _privacyRecognizer,
                      ),
                      const TextSpan(text: '.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
