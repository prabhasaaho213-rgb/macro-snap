import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../services/auth_http.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';
import '../models/diet_profile.dart';
import '../services/gemini_service.dart';
import '../services/badge_service.dart';
import '../services/meal_store.dart';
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

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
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
    super.dispose();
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

      await FirebaseAuth.instance.signInWithCredential(credential);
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

      // Returning user? A saved nickname marks them — they are never asked
      // again. When local prefs are empty (reinstall / new device), try to
      // restore the nickname saved on the server during a previous
      // registration so an existing user isn't re-asked on a fresh install.
      var nickname = prefs.getString('nickname');
      if (nickname == null || nickname.trim().isEmpty) {
        final restored = await NicknameStore.restoreFromServer(email);
        if (restored != null && restored.trim().isNotEmpty) {
          nickname = restored.trim();
          await prefs.setString('nickname', nickname);
        }
      }
      // The name was ALREADY asked during onboarding — never ask twice. If
      // the user typed a name on the onboarding Name step, it becomes their
      // nickname and the login prompt is skipped. (Only a completed
      // onboarding counts, so a name picked by login itself can't suppress
      // the prompt.)
      final onboardingDone = prefs.getBool('onboarding_v2_done') ?? false;
      final onboardingName = prefs.getString('name')?.trim() ?? '';
      if ((nickname == null || nickname.trim().isEmpty) &&
          onboardingDone &&
          onboardingName.isNotEmpty) {
        nickname = onboardingName;
        await prefs.setString('nickname', nickname);
      }

      await prefs.setString('phone', email);
      await prefs.setString('email', email);
      // The partition suffix just changed (a switch of account, or the old
      // collision-prone suffix → the current one). Move the local data NOW,
      // before anything reloads from it.
      await AccountPartition.ensureCurrent(prefs);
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
      // The partition just changed, so any profile in memory belongs to the
      // guest or to the account that signed out. Reload it for THIS account
      // before navigating: Profile and Settings only re-read when the profile
      // is null, so without this the app kept showing the previous face (or
      // the default) after a logout/login.
      //
      // preferCloud: the account's saved profile must win over the one this
      // phone wrote before sign-in (onboarding on a fresh install). Otherwise
      // that local copy shadows the cloud one and the avatar looks lost.
      await DietPlanService.instance.load(preferCloud: true);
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

      // Brand-new users (no nickname anywhere) pick one once (limited to 15
      // characters). Skipping never blocks login — they get asked again on
      // a future login until they set one. A restored server nickname marks
      // a returning user, so they are never asked.
      if (NicknameStore.shouldAskNickname(prefs)) {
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
      // Pull this account's subscription state from the server, which is also
      // where the one-time ₹1 first month is granted — this call is what
      // existing users get right after updating + logging in.
      unawaited(SubscriptionService.instance.verifyServerSubscription());
      // Bring back THIS account's step history and name immediately: a fresh
      // install has neither locally, and waiting for the next launch showed an
      // empty week after signing in.
      unawaited(LeaderboardRemote.instance.restoreSteps());
      unawaited(LeaderboardRemote.instance.restoreFromServer());
      // Anything this account logged offline can upload now that it is active.
      unawaited(PendingSyncQueue.instance.drain());
      unawaited(MealStore.instance.reload());
      // Badges are partitioned per account too — without this the previous
      // account's trophy case stays on screen after a switch. The cloud copy is
      // merged back afterwards: a reinstall has no local trophies, and the ones
      // earned before it live on the account.
      unawaited(
        BadgeService.instance.reload().then(
          (_) => BadgeService.instance.restoreFromCloud(),
        ),
      );
      unawaited(
        HabitStore.instance.reload().catchError((e) {
          debugPrint('HabitStore reload error: $e');
        }),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Google sign in failed: ${e.toString()}';
        });
        _shakeController.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        // Center the whole page vertically on every screen size: content
        // sits at the screen center when it fits, and scrolls instead of
        // overflowing when it doesn't (small phones / large system fonts).
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // The real app icon, not a stand-in glyph: the first screen
                    // of a fresh install should show the mark the person just
                    // tapped in the launcher, not a fork-and-knife placeholder.
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: MacroSnapTheme.neonOrange.withValues(
                              alpha: 0.28,
                            ),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          'assets/branding/app_icon_512.png',
                          width: 96,
                          height: 96,
                          fit: BoxFit.cover,
                          // A missing asset must not break sign-in: fall back
                          // to the old glyph rather than an error box.
                          errorBuilder: (_, _, _) => Container(
                            color: MacroSnapTheme.neonGreen.withValues(
                              alpha: 0.15,
                            ),
                            child: const Icon(
                              Icons.restaurant_rounded,
                              size: 48,
                              color: MacroSnapTheme.neonGreen,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome to MacroSnap',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displayMedium
                          ?.copyWith(
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1A1A1A),
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Snap a photo, get your macros',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Google Sign-In
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: isDark
                              ? MacroSnapTheme.cardDark
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.3 : 0.06,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: _loading ? null : _signInWithGoogle,
                            child: Center(
                              child: _loading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Image.network(
                                          'https://www.gstatic.com/firebasejs/ui/2.0.0/images/auth/google.svg',
                                          width: 22,
                                          height: 22,
                                          errorBuilder: (_, _, _) => const Icon(
                                            Icons.g_mobiledata,
                                            size: 26,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: Text(
                                            'Log in with Google',
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF1A1A1A),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Error banner
                    if (_error.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      AnimatedBuilder(
                        animation: _shakeController,
                        builder: (context, child) {
                          return Transform.translate(
                            offset: Offset(
                              sin(_shakeController.value * 4 * 3.14) * 6,
                              0,
                            ),
                            child: child,
                          );
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? MacroSnapTheme.neonPink.withValues(
                                    alpha: 0.15,
                                  )
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 18,
                                color: isDark
                                    ? MacroSnapTheme.neonPink
                                    : const Color(0xFFDC2626),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDark
                                        ? MacroSnapTheme.neonPink
                                        : const Color(0xFFDC2626),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 28),
                    Text(
                      'Your meals, habits and progress are securely backed up to your Google account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),

                    const SizedBox(height: 32),
                    RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 11,
                          color: MacroSnapTheme.textQuaternary(context),
                        ),
                        children: [
                          const TextSpan(
                            text: 'By continuing, you agree to our ',
                          ),
                          TextSpan(
                            text: 'Privacy Policy',
                            style: TextStyle(
                              color: MacroSnapTheme.greenText(context),
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () async {
                                final uri = Uri.parse(
                                  'https://raw.githubusercontent.com/prabhasaaho213-rgb/macro-snap/master/PRIVACY_POLICY.md',
                                );
                                if (await canLaunchUrl(uri)) {
                                  await launchUrl(
                                    uri,
                                    mode: LaunchMode.externalApplication,
                                  );
                                }
                              },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
