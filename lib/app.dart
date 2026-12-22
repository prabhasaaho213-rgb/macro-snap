import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_nav.dart';
import 'core/theme.dart';
import 'l10n/app_localizations.dart';
import 'services/app_locale.dart';
import 'navigation/route_observer.dart';
import 'screens/friends_league_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/phone_login_screen.dart';
import 'services/admin_dashboard_service.dart';
import 'services/account_partition.dart';
import 'services/onboarding_recovery_store.dart';
import 'services/invite_analytics.dart';
import 'services/league_invite.dart';
import 'widgets/startup_splash.dart';
import 'services/crash_reporting.dart';

/// Light system icons over the app?s dark surfaces.
const SystemUiOverlayStyle appOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  // iOS reads `statusBarBrightness` (it describes the background, so the
  // opposite of the icon brightness above).
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// Last-resort cap on the whole splash.
///
/// Each startup step now has its own bound (`_guardStartup` in `main.dart`),
/// so reaching this means something ignored its own timeout. When that
/// happens the app opens with whatever did load rather than never opening —
/// that is a deliberate trade: a missing list is recoverable, a permanent
/// splash is not.
const Duration kStartupTimeout = Duration(seconds: 12);

/// How long the logo intro is allowed to run on the first launch of a build.
///
/// The intro is a 1.6 s Lottie, and on a cold start startup work finishes in a
/// couple of hundred milliseconds, so the splash holds until the animation has
/// actually played instead of blinking past.
const Duration kSplashMinimum = Duration(milliseconds: 1800);

/// The floor on every launch AFTER the first one of this build.
///
/// Holding the full 1.8 s animation on every single open made the app feel
/// slow — people open a food logger several times a day, and paying nearly two
/// seconds each time to watch the same logo is a cost with no information in
/// it. The intro now plays once per version (the launch that has something new
/// to show), and later launches swap to the app as soon as startup is done,
/// with just enough of a floor that the hand-off is not a single flickering
/// frame.
const Duration kSplashShort = Duration(milliseconds: 300);

/// Prefs key marking that the full intro has already played once.
const String kSplashIntroVersionKey = 'splash_full_intro_played';

class MacroSnapApp extends StatefulWidget {
  /// Startup work that must finish before the first real screen is built
  /// (Firebase, plugins, local stores). Passed in by `main()` so the first
  /// frame can paint immediately; `null` — as in widget tests — means there
  /// is nothing to wait for.
  final Future<void>? startup;

  const MacroSnapApp({super.key, this.startup});

  @override
  State<MacroSnapApp> createState() => _MacroSnapAppState();
}

class _MacroSnapAppState extends State<MacroSnapApp>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _booting = true;
  String? _savedPhone;
  bool _onboardingDone = false;

  /// Completes once the intro has had its time (or immediately, on a launch
  /// that does not show it). Started here so the wait is measured from the
  /// first frame — including on the fake clock widget tests run on — and so a
  /// slow startup simply arrives after it.
  Future<void> _introFloor = Future<void>.value();

  @override
  void initState() {
    super.initState();
    // League invites arrive as links (see [didPushRouteInformation]).
    WidgetsBinding.instance.addObserver(this);
    // The cold-start link is also the engine's initial route — reading it here
    // does not depend on this observer being registered before the engine
    // delivers it.
    final launchCode = LeagueInvite.codeFromUri(
      Uri.parse(WidgetsBinding.instance.platformDispatcher.defaultRouteName),
    );
    if (launchCode != null) unawaited(LeagueInvite.save(launchCode));
    _booting = widget.startup != null;
    // No startup work means no real launch (widget tests): no floor either.
    if (widget.startup != null) _introFloor = _introFloorForLaunch();
    _checkOnboardingAndLogin();
    _awaitStartup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.startup != null) {
      unawaited(AdminDashboardService.reportPlayLaunch());
    }
  }

  /// A friends-league invite opened the app (or arrived while it was running).
  ///
  /// The code is parked in prefs FIRST, because a cold start reaches here
  /// before the account is known — [MainShell] takes it once the shell is up
  /// and signed in. When the app is already past the gate, the league screen
  /// opens immediately instead of waiting for the next launch.
  @override
  Future<bool> didPushRouteInformation(
    RouteInformation routeInformation,
  ) async {
    final uri = routeInformation.uri;
    final code = LeagueInvite.codeFromUri(uri);
    if (code == null) {
      // A malformed invite must not be pushed as a Navigator route — there is
      // no generator for it, and the user would get an error page.
      if (LeagueInvite.isJoinLink(uri)) return true;
      return super.didPushRouteInformation(routeInformation);
    }
    await LeagueInvite.save(code);
    unawaited(InviteAnalytics.log(InviteAnalytics.linkOpen, code: code));
    if (!mounted) return true;
    final signedIn = _onboardingDone && _savedPhone != null;
    if (signedIn) {
      // Peek: the league screen clears the code only once the join really
      // happens, so a paywall or a back press cannot lose the invite.
      await LeagueInvite.markAutoShown(code);
      final pending = await LeagueInvite.peek();
      if (pending != null && mounted) {
        await appNavigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => FriendsLeagueScreen(initialCode: pending),
          ),
        );
      }
    }
    // Handled: the link must never become a Navigator route of its own.
    return true;
  }

  /// Holds the splash until the work `main()` handed over is done.
  ///
  /// Each step is bounded in `main.dart`, so this normally completes once the
  /// stores are loaded. [kStartupTimeout] is the fallback for a step that
  /// ignored its own limit; in that case the app opens anyway, with a log
  /// line rather than a stuck splash.
  Future<void> _awaitStartup() async {
    final startup = widget.startup;
    if (startup == null) return;
    try {
      await startup.timeout(kStartupTimeout);
    } on TimeoutException {
      logDiagnostic(
        '❌ startup exceeded ${kStartupTimeout.inSeconds}s — opening with the '
        'data that did load',
      );
    } catch (e) {
      logDiagnostic('❌ startup did not finish cleanly: $e');
    }
    await _waitForIntro();
    if (!mounted) return;
    setState(() => _booting = false);
  }

  /// Resolves after [kSplashMinimum] on the first launch of a version, and
  /// [kSplashShort] on every launch afterwards.
  ///
  /// Startup work keeps running behind the splash the whole time, so the floor
  /// is pure wait — which is why it is not paid on every open.
  Future<void> _introFloorForLaunch() async {
    await Future<void>.delayed(
      await _shouldPlayFullIntro() ? kSplashMinimum : kSplashShort,
    );
  }

  /// True on the first launch after install, false on every launch after it.
  ///
  /// Deliberately a plain prefs flag rather than the installed version number:
  /// reading the version means a plugin call in the first-frame path, and a
  /// plugin that never answers (which is exactly what a stripped build or a
  /// test harness can produce) would hold the splash forever. A prefs failure
  /// counts as "show it" — an extra animation is harmless, a permanently
  /// skipped one is not.
  Future<bool> _shouldPlayFullIntro() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(kSplashIntroVersionKey) ?? false) return false;
      await prefs.setBool(kSplashIntroVersionKey, true);
      return true;
    } catch (_) {
      return true;
    }
  }

  /// Holds the splash until the logo intro has had room to play.
  ///
  /// A no-op once startup has already taken longer than [kSplashMinimum], so
  /// a slow launch is never made slower.
  Future<void> _waitForIntro() async {
    if (widget.startup == null) return;
    await _introFloor;
  }

  Future<void> _checkOnboardingAndLogin() async {
    try {
      // Firebase restores its persisted user during startup. Wait for that
      // initialization before interpreting a missing current user.
      if (widget.startup != null) {
        try {
          await widget.startup!.timeout(kStartupTimeout);
        } catch (error, stackTrace) {
          logError('MacroSnapApp.waitForStartup', error, stackTrace);
        }
      }
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 4),
      );
      var accountIdentifier = AccountPartition.activeFromPrefs(prefs);
      final setupSuffix = AccountPartition.suffix(accountIdentifier);
      final setupRecovery = await OnboardingRecoveryStore.read(setupSuffix);
      // Replaying legacy preferences must not hold the startup gate.
      unawaited(OnboardingRecoveryStore.recover(prefs, setupSuffix));
      // Return old password sessions to Google sign-in while retaining the
      // Firebase session long enough to link Google to the same UID.
      try {
        if (widget.startup != null && accountIdentifier.isNotEmpty) {
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) {
            accountIdentifier = '';
          } else {
            final providers = user.providerData.map((p) => p.providerId).toSet();
            final passwordOnly = providers.contains('password') &&
                !providers.contains('google.com') &&
                !providers.contains('phone');
            final passwordSession = passwordOnly ||
                (await user.getIdTokenResult()
                            .timeout(const Duration(seconds: 4)))
                        .signInProvider ==
                    'password';
            if (passwordSession) {
              accountIdentifier = '';
            }
          }
        }
      } catch (error, stackTrace) {
        logError('MacroSnapApp.checkSignInProvider', error, stackTrace);
      }
      final onboardingDone =
          accountIdentifier.isNotEmpty ||
          setupRecovery?['completed'] == true ||
          (prefs.getBool('onboarding_v2_done') ?? false);
      await _waitForIntro();
      if (mounted) {
        setState(() {
          _savedPhone = accountIdentifier.isEmpty ? null : accountIdentifier;
          _onboardingDone = onboardingDone;
          _loading = false;
        });
      }
    } catch (e) {
      logDiagnostic('Error checking onboarding/login: $e');
      final suffix = await OnboardingRecoveryStore.currentSuffix();
      final recovery = await OnboardingRecoveryStore.read(suffix);
      await _waitForIntro();
      if (mounted) {
        setState(() {
          _savedPhone = null;
          _onboardingDone = recovery?['completed'] == true;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale?>(
      valueListenable: AppLocale.instance.locale,
      builder: (context, locale, _) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      title: 'MacroSnap',
      debugShowCheckedModeBanner: false,
      initialRoute: '/',
      navigatorKey: appNavigatorKey,
      scaffoldMessengerKey: appMessengerKey,
      navigatorObservers: [routeObserver],
      theme: MacroSnapTheme.dark,
      darkTheme: MacroSnapTheme.dark,
      themeMode: ThemeMode.dark,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: appOverlayStyle,
        child: child ?? const SizedBox.shrink(),
      ),
      home: _loading || _booting
          ? const StartupSplash()
          : _onboardingDone
          ? (_savedPhone != null ? const MainShell() : const PhoneLoginScreen())
          : OnboardingScreen(
              nextScreen: _savedPhone != null
                  ? const MainShell()
                  : const PhoneLoginScreen(),
            ),
    ));
  }
}
