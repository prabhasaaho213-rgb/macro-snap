import '../widgets/localized_text.dart';
import 'privacy_request_screen.dart';
import '../l10n/app_localizations.dart';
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
import '../services/legacy_google_link.dart';
import '../core/site_links.dart';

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
  bool _legacyAccount = false;
  String _error = '';
  late AnimationController _shakeController;
  late final TapGestureRecognizer _privacyRecognizer;
  late final TapGestureRecognizer _requestsRecognizer;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _privacyRecognizer = TapGestureRecognizer()..onTap = _openPrivacyPolicy;
    _requestsRecognizer = TapGestureRecognizer()
      ..onTap = () {
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PrivacyRequestScreen()));
      };
    try {
      final providers =
          FirebaseAuth.instance.currentUser?.providerData
              .map((p) => p.providerId)
              .toSet() ??
          <String>{};
      _legacyAccount =
          providers.contains('password') && !providers.contains('google.com');
    } catch (_) {
      // Firebase may still be initializing.
    }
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
    _requestsRecognizer.dispose();
    super.dispose();
  }

  Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(SiteLinks.privacyPolicy);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Recovery for existing password accounts only. Linking Google preserves
  /// the original Firebase UID and its associated data.
  Future<void> _recoverLegacyAccount() async {
    String email = '';
    String password = '';
    String? error;
    bool busy = false;
    final recovered = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Recover an older account'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Sign in to your existing account to link Google.'),
                TextField(
                  onChanged: (value) => email = value,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  onChanged: (value) => password = value,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  decoration: const InputDecoration(labelText: 'Password'),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      try {
                        await FirebaseAuth.instance.sendPasswordResetEmail(
                          email: email.trim(),
                        );
                        if (dialogContext.mounted) {
                          setDialogState(
                            () => error =
                                'If the account exists, a reset email was sent.',
                          );
                        }
                      } catch (_) {
                        if (dialogContext.mounted) {
                          setDialogState(
                            () => error =
                                'Could not send a reset email. Check the address.',
                          );
                        }
                      }
                    },
              child: const Text('Reset password'),
            ),
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        final result = await FirebaseAuth.instance
                            .signInWithEmailAndPassword(
                              email: email.trim(),
                              password: password,
                            );
                        final user = result.user;
                        if (user == null) throw StateError('No account');
                        if (!user.emailVerified) {
                          try {
                            await user.sendEmailVerification();
                          } finally {
                            await FirebaseAuth.instance.signOut();
                          }
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              busy = false;
                              error =
                                  'Verify your email using the link sent, then try again.';
                            });
                          }
                          return;
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (_) {
                        if (dialogContext.mounted) {
                          setDialogState(() {
                            busy = false;
                            error =
                                'Could not sign in. Check your details and try again.';
                          });
                        }
                      }
                    },
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    if (recovered == true && mounted) {
      setState(() => _legacyAccount = true);
      await _signInWithGoogle();
    }
  }

  Future<void> _useAnotherGoogleAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use another account?'),
        content: const Text(
          'Leaving this session may require support to recover your previous account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        setState(() {
          _legacyAccount = false;
          _error = '';
        });
      }
    } catch (error, stackTrace) {
      logError('PhoneLoginScreen.signOutLegacy', error, stackTrace);
      if (mounted) {
        setState(
          () => _error = 'Could not leave the previous session. Try again.',
        );
      }
    }
  }

  Future<SharedPreferences> _prepareAccountIdentity(String email) async {
    final prefs = await SharedPreferences.getInstance();

    // Clear the previous account's identity before any account-scoped store
    // reloads. This is the boundary that keeps a shared phone from showing
    // one person's name or data to another account.
    await AccountPartition.migrateLegacyAccountIdentifierPreference(prefs);
    final previousAccount = AccountPartition.activeFromPrefs(prefs);
    if (previousAccount.isNotEmpty && previousAccount != email) {
      await prefs.remove('name');
      await prefs.remove('nickname');
      await prefs.remove('photo_url');
    }

    if (!await prefs.setString(
          AccountPartition.accountIdentifierPreferenceKey,
          email,
        ) ||
        !await prefs.setString('email', email) ||
        !await prefs.setBool('onboarding_v2_done', true)) {
      throw StateError('Could not save the signed-in account on this device');
    }
    await AccountPartition.ensureCurrent(prefs);
    return prefs;
  }

  Future<void> _bestEffortRestore(
    String task,
    Future<void> Function() restore,
  ) async {
    try {
      await restore().timeout(const Duration(seconds: 12));
    } catch (error, stack) {
      logError('PhoneLoginScreen.restore.$task', error, stack);
    }
  }

  void _launchBackgroundRestore<T>(String task, Future<T> Function() restore) {
    unawaited(
      Future<T>.sync(restore).then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          logError('PhoneLoginScreen.backgroundRestore.$task', error, stack);
        },
      ),
    );
  }

  Future<void> _recoverAfterSignedInRestoreError({
    required String email,
    required String name,
    String? photoUrl,
  }) async {
    final prefs = await _prepareAccountIdentity(email);

    // Reload the local account partitions before opening the shell. Each
    // operation is isolated so one failed cloud or plugin read cannot turn a
    // successful Firebase sign-in into a misleading authentication failure.
    await _bestEffortRestore('leaderboard', LeaderboardService.instance.reload);
    await Future.wait<void>([
      _bestEffortRestore('weight history', WeightStore.instance.reload),
      _bestEffortRestore('recent foods', RecentFoodService.instance.reload),
      _bestEffortRestore(
        'subscription',
        () => SubscriptionService.instance.load(resolveAdmin: false),
      ),
      _bestEffortRestore(
        'diet profile',
        () => DietPlanService.instance.load(restoreCloud: false),
      ),
      _bestEffortRestore('meals', MealStore.instance.reload),
      _bestEffortRestore('habits', HabitStore.instance.reload),
      _bestEffortRestore('step goal', StepGoalService.instance.reload),
      _bestEffortRestore('meal streak', MealStreakService.reload),
    ]);
    await _bestEffortRestore(
      'step counter',
      StepCounterService.instance.resetForNewAccount,
    );

    final localName =
        (prefs.getString('nickname') ?? prefs.getString('name') ?? name).trim();
    userNameNotifier.value = localName;
    if (photoUrl != null) await prefs.setString('photo_url', photoUrl);

    // Cloud hydration and account backups continue after the shell opens.
    _launchBackgroundRestore(
      'diet profile',
      () => DietPlanService.instance.load(preferCloud: true),
    );
    _launchBackgroundRestore(
      'subscription',
      SubscriptionService.instance.verifyServerSubscription,
    );
    _launchBackgroundRestore(
      'step history',
      LeaderboardRemote.instance.restoreSteps,
    );
    _launchBackgroundRestore('account preferences', () async {
      final backup = await MealSyncService.fetchPreferencesBackup(
        account: email,
      );
      if (!backup.available) return;
      final currentPrefs = await SharedPreferences.getInstance();
      await restoreAccountPreferences(currentPrefs, email, backup.data);
    });
    _launchBackgroundRestore('nickname', () async {
      final serverNickname = await NicknameStore.restoreFromServer(email);
      if (serverNickname == null) return;
      final currentPrefs = await SharedPreferences.getInstance();
      final localNickname = currentPrefs.getString('nickname')?.trim() ?? '';
      if (localNickname.isNotEmpty) return;
      await currentPrefs.setString('nickname', serverNickname);
      await currentPrefs.setString('name', serverNickname);
      userNameNotifier.value = serverNickname;
    });
    _launchBackgroundRestore(
      'leaderboard',
      LeaderboardRemote.instance.restoreFromServer,
    );
    _launchBackgroundRestore('pending sync', PendingSyncQueue.instance.drain);
    _launchBackgroundRestore(
      'badges',
      () => BadgeService.instance.reload().then(
        (_) => BadgeService.instance.restoreFromCloud(),
      ),
    );
  }

  void _openSignedInShell(String email) {
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Navigator.pop(context, email);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    var firebaseAuthenticated = false;
    String? authenticatedEmail;
    String? authenticatedName;
    String? authenticatedPhotoUrl;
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

      final existing = FirebaseAuth.instance.currentUser;
      String? linkedUid;
      if (existing != null) {
        final action = legacyGoogleLinkAction(
          providers: existing.providerData.map((p) => p.providerId),
          currentEmail: existing.email,
          selectedGoogleEmail: googleUser.email,
        );
        if (action == LegacyGoogleLinkAction.differentAccount) {
          throw FirebaseAuthException(code: 'legacy-account-mismatch');
        }
        if (action == LegacyGoogleLinkAction.link) {
          // Keep the existing UID and its cloud data when linking Google.
          await existing.linkWithCredential(credential);
          linkedUid = existing.uid;
        }
      }
      final signIn = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      if (linkedUid != null && signIn.user?.uid != linkedUid) {
        await FirebaseAuth.instance.signOut();
        throw FirebaseAuthException(code: 'legacy-link-mismatch');
      }
      firebaseAuthenticated = true;
      final isNewUser = signIn.additionalUserInfo?.isNewUser == true;
      if (!mounted) return;

      final user = signIn.user ?? FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception('No user after sign in');

      final email = user.email ?? googleUser.email;
      final name = user.displayName ?? googleUser.displayName ?? 'User';
      final photoUrl = user.photoURL ?? googleUser.photoUrl;
      authenticatedEmail = email;
      authenticatedName = name;
      authenticatedPhotoUrl = photoUrl;

      final prefs = await _prepareAccountIdentity(email);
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
        _openSignedInShell(email);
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
      final signedInEmail = authenticatedEmail;
      if (firebaseAuthenticated && signedInEmail != null) {
        // Firebase has already accepted the Google credential. Errors below
        // that boundary are account restoration/setup failures, not sign-in
        // failures. Repair the local account boundary, reload its stores, and
        // let cloud restores retry in the background.
        logError('PhoneLoginScreen.postSignInRestore', e, st);
        try {
          await _recoverAfterSignedInRestoreError(
            email: signedInEmail,
            name: authenticatedName ?? 'User',
            photoUrl: authenticatedPhotoUrl,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: LocalizedText(
                  AppText.uiSignedInSomeAccountDataIsStillb2cb26,
                ),
              ),
            );
            _openSignedInShell(signedInEmail);
          }
        } catch (restoreError, restoreStack) {
          logError(
            'PhoneLoginScreen.recoverSignedInAccount',
            restoreError,
            restoreStack,
          );
          if (mounted) {
            setState(() {
              _loading = false;
              _error =
                  'Google sign-in succeeded, but this device could not finish account setup. Please try again.';
            });
            _shakeController.forward(from: 0);
          }
        }
        return;
      }

      logError('PhoneLoginScreen._signInWithGoogle', e, st);
      if (mounted) {
        setState(() {
          _loading = false;
          _error = _googleSignInFailureMessage(e);
        });
        _shakeController.forward(from: 0);
      }
    }
  }

  String _googleSignInFailureMessage(Object error) {
    if (error is PlatformException &&
        error.code == 'sign_in_failed' &&
        (error.message?.contains('ApiException: 10') ?? false)) {
      return 'Google sign-in is not configured for this app build. Please contact support.';
    }
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'network-request-failed' =>
          'Google sign-in could not connect. Check your internet and try again.',
        'operation-not-allowed' =>
          'Google sign-in is disabled for this app. Please contact support.',
        'account-exists-with-different-credential' =>
          'This account needs help linking to Google. Please contact support.',
        'legacy-account-mismatch' =>
          'Choose the Google account with the same email as your existing account.',
        'credential-already-in-use' =>
          'This Google account is linked to another MacroSnap account. Please contact support to recover your data.',
        'email-already-in-use' || 'legacy-link-mismatch' =>
          'Your existing account needs help linking to Google. Please contact support.',
        'requires-recent-login' =>
          'Your previous session has expired. Please contact support to recover your account.',
        _ => 'Could not sign in with Google. Please try again.',
      };
    }
    return 'Could not sign in with Google. Please try again.';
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
                        padding: EdgeInsets.only(
                          top:
                              StitchTokens.gutterXl +
                              (MediaQuery.sizeOf(context).height > 700
                                  ? 40
                                  : 0),
                          bottom: StitchTokens.gutterXl,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Stitch's camera brand mark, inset in a dark tile.
                            Container(
                              width: 96,
                              height: 96,
                              decoration: StitchTokens.cardDecoration(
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
                            LocalizedText(
                              AppText.uiWelcomeToMacroSnap86bd20,
                              textAlign: TextAlign.center,
                              style: StitchTokens.displayLgMobile.copyWith(
                                color: StitchTokens.onSurface,
                              ),
                            ),
                            const SizedBox(height: StitchTokens.gutterSm),
                            LocalizedText(
                              AppText.uiSnapAPhotoGetYourMacrosSync61a300,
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
                              decoration: StitchTokens.cardDecoration(
                                color: StitchTokens.cardSurface,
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
                                            : (AppLocalizations.of(context) ??
                                                      lookupAppLocalizations(
                                                        const Locale('en'),
                                                      ))
                                                  .googleLogin,
                                      ),
                                    ),
                                  ),
                                  if (!_legacyAccount)
                                    TextButton(
                                      onPressed: _loading
                                          ? null
                                          : _recoverLegacyAccount,
                                      child: const Text(
                                        'Recover an older account',
                                      ),
                                    ),
                                  if (_legacyAccount) ...[
                                    const SizedBox(
                                      height: StitchTokens.gutterMd,
                                    ),
                                    Text(
                                      'Choose the Google account with the same email to keep your existing data.',
                                      textAlign: TextAlign.center,
                                      style: StitchTokens.bodyMd.copyWith(
                                        color: StitchTokens.onSurfaceVariant,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _loading
                                          ? null
                                          : _useAnotherGoogleAccount,
                                      child: const Text('Use another account'),
                                    ),
                                  ],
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
                                        child: LocalizedText(
                                          AppText
                                              .uiAutomaticCloudBackupProRestoree9ac83,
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
                      TextSpan(
                        text: appLabel(context, AppText.uiLabel44365ddf6a75),
                      ),
                      TextSpan(
                        text: appLabel(context, AppText.privacy),
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _privacyRecognizer,
                      ),
                      const TextSpan(text: ' · '),
                      TextSpan(
                        text:
                            AppLocalizations.of(context)?.privacyRequests ??
                            'Privacy requests',
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _requestsRecognizer,
                      ),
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
