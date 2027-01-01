import '../widgets/localized_text.dart';
import '../l10n/app_localizations.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_nav.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../services/admin_dashboard_service.dart';
import '../services/account_partition.dart';
import '../services/league_invite.dart';
import '../services/habit_store.dart';
import '../services/meal_store.dart';
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import '../widgets/tab_page_reveal.dart';
import '../widgets/notification_prompt.dart';
import '../widgets/play_update_banner.dart';
import '../widgets/github_update_banner.dart';
import '../services/billing_distribution.dart';
import '../widgets/badge_board.dart';
import 'admin_dashboard_screen.dart';
import 'friends_league_screen.dart';
import 'habits_tab.dart';
import 'health_dashboard_screen.dart';
import 'scan_screen.dart';
import 'subscription_screen.dart';
import '../ui/stitch/home_dashboard.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../ui/stitch/stitch_tokens.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;
  int _tabDirection = 1;
  bool _dashboardAllowed = false;
  String? _dashboardUid;
  int _accessCheck = 0;
  StreamSubscription<User?>? _authSubscription;
  Timer? _accessRetry;
  Timer? _launchPromptTimer;
  Timer? _tabWarmupTimer;
  int _warmupGeneration = 0;
  final Set<int> _activePointers = {};
  bool _verifyingSubscriptionOnResume = false;

  int get _tabCount =>
      _dashboardAllowed ? _tabPages.length : _tabPages.length - 1;

  /// Tabs that have been opened at least once. They stay mounted from then on
  /// (see [_buildTabContent]) so switching back is instant: no re-created
  /// State, no camera re-open, no entrance animations replaying from zero —
  /// all of which used to read as a second or two of black on every switch.
  final Set<int> _mountedTabs = {0};

  @override
  void initState() {
    super.initState();
    final initialTab = shellTabIndex.value;
    _currentIndex = initialTab >= 0 && initialTab < _tabCount ? initialTab : 0;
    _mountedTabs.add(_currentIndex);
    scanTabVisible.value = _currentIndex == 1;
    healthTabVisible.value = _currentIndex == 3;
    shellTabIndex.addListener(_onShellTabChanged);
    pendingNotificationDestination.addListener(
      _onPendingNotificationDestinationChanged,
    );
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_trackWarmupPointer);
    if (Firebase.apps.isNotEmpty) {
      _authSubscription = FirebaseAuth.instance.idTokenChanges().listen((user) {
        unawaited(_updateDashboardAccess(user));
      });
    }
    // Let the Home chart finish its reveal before opening any launch dialog.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _handlePendingNotificationDestination();
      _launchPromptTimer = Timer(
        const Duration(milliseconds: 1100),
        () => unawaited(_maybeShowLaunchPrompts()),
      );
      _scheduleTabWarmup();
    });
  }

  // Build passive tabs one at a time after interaction settles. Camera and
  // health permission requests remain gated on the tab actually being shown.
  // Admin is deliberately excluded because mounting it starts a network fetch.
  void _trackWarmupPointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _activePointers.add(event.pointer);
      _tabWarmupTimer?.cancel();
      _warmupGeneration++;
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _activePointers.remove(event.pointer);
      if (_activePointers.isEmpty) _scheduleTabWarmup();
    }
  }

  void _scheduleTabWarmup() {
    _tabWarmupTimer?.cancel();
    final generation = ++_warmupGeneration;
    if (!mounted || _activePointers.isNotEmpty) return;
    if ([2, 3, 1].every(_mountedTabs.contains)) return;
    _tabWarmupTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted ||
          generation != _warmupGeneration ||
          _activePointers.isNotEmpty) {
        return;
      }
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
      if (ModalRoute.of(context)?.isCurrent == false ||
          SchedulerBinding.instance.schedulerPhase != SchedulerPhase.idle) {
        _scheduleTabWarmup();
        return;
      }
      final next = [
        2,
        3,
        1,
      ].where((i) => !_mountedTabs.contains(i)).firstOrNull;
      if (next == null) return;
      setState(() => _mountedTabs.add(next));
      _scheduleTabWarmup();
    });
  }

  /// Single entry point for tab changes (bottom-nav taps, swipes, notification
  /// taps). Tab switches are instant — no transition animation.
  void _goToTab(int index) {
    if (index < 0 || index >= _tabCount) return;
    if (index == _currentIndex) return;
    // Light impact makes a tab change perceptible on the navigation bar.
    Haptics.light();
    setState(() {
      _tabDirection = index > _currentIndex ? 1 : -1;
      _currentIndex = index;
      _mountedTabs.add(index);
    });
    // Keep external requests in sync with bottom navigation and swipes.
    // Otherwise a second Home → Scan request can set the notifier to its
    // existing value and never notify this shell.
    shellTabIndex.value = index;
    // Lets the Scan tab pause its camera while the user is elsewhere.
    scanTabVisible.value = index == 1;
    // Lets the Health tab poll only while it is the visible tab.
    healthTabVisible.value = index == 3;
    _scheduleTabWarmup();
  }

  void _onShellTabChanged() {
    if (mounted) _goToTab(shellTabIndex.value);
  }

  void _onPendingNotificationDestinationChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _handlePendingNotificationDestination();
    });
  }

  void _handlePendingNotificationDestination() {
    final destination = pendingNotificationDestination.value;
    if (destination == null) return;

    switch (destination) {
      case AppNotificationDestination.home:
        clearNotificationNavigation(destination);
        _goToTab(0);
      case AppNotificationDestination.habits:
        clearNotificationNavigation(destination);
        _goToTab(2);
      case AppNotificationDestination.subscription:
        final navigator = appNavigatorKey.currentState;
        if (navigator == null) return;
        clearNotificationNavigation(destination);
        navigator.push(
          MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
        );
      case AppNotificationDestination.admin:
        // Keep the request queued while the server decides whether this
        // signed-in account is allowed to see Admin. The definitive denial
        // path below clears it; a network retry must not lose the tap.
        if (!_dashboardAllowed) return;
        clearNotificationNavigation(destination);
        _goToTab(_tabPages.length - 1);
    }
  }

  Future<void> _updateDashboardAccess(User? user) async {
    _accessRetry?.cancel();
    final check = ++_accessCheck;
    if (_dashboardUid != user?.uid) {
      _dashboardUid = user?.uid;
      _setDashboardAllowed(false);
    }
    if (user == null) return;
    unawaited(AdminDashboardService.recordActivity(user.uid));
    if (!_dashboardAllowed) {
      unawaited(
        AdminDashboardService.wasAllowed(user).then((cached) {
          if (cached && mounted && check == _accessCheck) {
            _setDashboardAllowed(true);
          }
        }),
      );
    }
    final allowed = await AdminDashboardService.canView(user);
    if (!mounted || check != _accessCheck) return;
    if (allowed == null) {
      _accessRetry = Timer(const Duration(seconds: 15), () {
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          unawaited(_updateDashboardAccess(FirebaseAuth.instance.currentUser));
        }
      });
      return;
    }
    // Invalidate the parallel cached lookup before applying a server decision.
    _accessCheck++;
    if (!allowed) {
      clearNotificationNavigation(AppNotificationDestination.admin);
    }
    _setDashboardAllowed(allowed);
    unawaited(AdminDashboardService.rememberAccess(user, allowed));
    if (allowed) unawaited(AdminDashboardService.registerAlerts(user));
  }

  void _setDashboardAllowed(bool allowed) {
    if (!mounted) return;
    if (allowed != _dashboardAllowed) {
      setState(() {
        _dashboardAllowed = allowed;
        if (!allowed) {
          _mountedTabs.remove(_tabPages.length - 1);
          if (_currentIndex >= _tabCount) _currentIndex = 0;
        }
      });
    }
    _onPendingNotificationDestinationChanged();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _tabWarmupTimer?.cancel();
      _warmupGeneration++;
      _activePointers.clear();
      return;
    }
    _scheduleTabWarmup();
    if (Firebase.apps.isNotEmpty) {
      unawaited(_updateDashboardAccess(FirebaseAuth.instance.currentUser));
      if (FirebaseAuth.instance.currentUser != null) {
        unawaited(_verifySubscriptionOnResume());
      }
      unawaited(MealStore.instance.refreshCloudBackup());
      unawaited(HabitStore.instance.refreshBackup());
    }
  }

  Future<void> _verifySubscriptionOnResume() async {
    if (_verifyingSubscriptionOnResume) return;
    _verifyingSubscriptionOnResume = true;
    try {
      await SubscriptionService.instance.verifyServerSubscription();
    } finally {
      _verifyingSubscriptionOnResume = false;
    }
  }

  @override
  void dispose() {
    _tabWarmupTimer?.cancel();
    _warmupGeneration++;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(
      _trackWarmupPointer,
    );
    WidgetsBinding.instance.removeObserver(this);
    _accessRetry?.cancel();
    _launchPromptTimer?.cancel();
    unawaited(_authSubscription?.cancel());
    shellTabIndex.removeListener(_onShellTabChanged);
    pendingNotificationDestination.removeListener(
      _onPendingNotificationDestinationChanged,
    );
    scanTabVisible.value = false;
    healthTabVisible.value = false;
    super.dispose();
  }

  Future<void> _maybeShowLaunchPrompts() async {
    await _maybeShowSubscription();
    // Ask only while Home is still foregrounded and the previous dialog's
    // exit transition has finished.
    if (_canShowLaunchPrompt()) {
      await maybeShowNotificationPrompt(canShow: _canShowLaunchPrompt);
    }
    // An invite link that opened the app waits until the shell exists: joining
    // needs the signed-in account, and pushing from the splash would race it.
    await _openPendingLeagueInvite();
  }

  bool _canShowLaunchPrompt() {
    if (!mounted ||
        _currentIndex != 0 ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return false;
    }
    final route = ModalRoute.of(context);
    return route?.isCurrent == true &&
        route?.animation?.isCompleted != false &&
        route?.secondaryAnimation?.isDismissed != false;
  }

  /// Opens a league invite parked by the deep-link handler in `app.dart`.
  ///
  /// The code survives being read here (it is removed only once taken), so a
  /// link opened before the user signed in is applied after they do.
  Future<void> _openPendingLeagueInvite() async {
    // An invite that arrived with the INSTALL lives in Play's referrer, not in
    // a link: wait for that read (started at launch, and a no-op after the
    // first time) before checking for a parked code, or a friend who installed
    // from the invite would be taken to a normal home screen.
    await LeagueInvite.captureInstallReferrer();
    // Peek, never take: the code has to survive the paywall, a back press and
    // a relaunch. The league screen clears it once a join actually happens.
    final code = await LeagueInvite.peek();
    if (code == null || !mounted) return;
    // Open a saved invite once. Re-pushing it on every launch would nag; the
    // league screen and the upgrade path still carry the code after that.
    if (await LeagueInvite.wasAutoShown(code)) return;
    await LeagueInvite.markAutoShown(code);
    if (!mounted) return;
    await Navigator.push(
      context,
      habitFlowRoute(FriendsLeagueScreen(initialCode: code)),
    );
  }

  Future<void> _maybeShowSubscription() async {
    final prefs = await SharedPreferences.getInstance();
    final offered = prefs.getBool('subscription_offered') ?? false;
    final accountIdentifier = AccountPartition.activeFromPrefs(prefs);
    if (offered || accountIdentifier.isEmpty || !_canShowLaunchPrompt()) return;

    // Subscription state is loaded during bootstrap (and again after login).
    // Wait briefly for Firebase's initial account restore only if it has not
    // arrived yet; a slow auth/token request must never surface a modal long
    // after the user has started using the app.
    if (Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser == null) {
      try {
        final user = await FirebaseAuth.instance
            .authStateChanges()
            .first
            .timeout(const Duration(milliseconds: 700));
        if (user == null) return;
      } on TimeoutException {
        return;
      } catch (_) {
        return;
      }
    }

    // A slow token refresh must not cause an upsell to appear several seconds
    // after launch (and must never risk showing it to a paid/admin account).
    // On timeout, fail closed; the Pro entry point remains available.
    late final bool proOrAdmin;
    try {
      proOrAdmin = await SubscriptionService.instance.unlocksPro().timeout(
        const Duration(milliseconds: 900),
        onTimeout: () => true,
      );
    } catch (_) {
      return;
    }
    if (proOrAdmin || !mounted || !_canShowLaunchPrompt()) return;
    final route = DialogRoute<void>(context: context, builder: _proUpsellMini);
    unawaited(Navigator.of(context, rootNavigator: true).push(route));
    await prefs.setBool('subscription_offered', true);
    // Navigator.push resolves as soon as the route pops. The native permission
    // dialog must wait until the outgoing route is removed from the overlay.
    await route.completed;
  }

  Widget _proUpsellMini(BuildContext dialogCtx) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
      shape: RoundedRectangleBorder(
        side: StitchTokens.popupBorder,
        borderRadius: BorderRadius.circular(16),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      // Scrollable so large system fonts can never overflow the dialog.
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sparkle icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: MacroSnapTheme.accentGradient,
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.black,
                size: 28,
              ),
            ),
            const SizedBox(height: 18),
            LocalizedText(
              AppText.uiUnlockMacroSnapPro83edbf,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
            const SizedBox(height: 14),

            // Feature rows
            _proFeature(
              Icons.photo_camera_rounded,
              'Up to 8 shared AI scans per day',
              isDark,
            ),
            const SizedBox(height: 12),
            _proFeature(
              Icons.favorite_rounded,
              'Unlimited habit tracking',
              isDark,
            ),
            const SizedBox(height: 12),
            // "Cloud backup & restore" used to sit here, but it is not locked:
            // /meals/sync and /habits/sync accept any signed-in user, so every
            // account already gets it. Listing it sold something free, so it is
            // gone. The two rows below replace it — they ARE enforced by the
            // server, which refuses a free user with 403 pro_required.
            _proFeature(
              Icons.smart_toy_rounded,
              'Guru \u2014 your AI nutrition assistant',
              isDark,
            ),
            const SizedBox(height: 12),
            _proFeature(
              Icons.restaurant_menu_rounded,
              'AI meal plan built for your goals',
              isDark,
            ),
            const SizedBox(height: 12),
            _proFeature(
              Icons.insights_rounded,
              'Weekly auto-insights & trends',
              isDark,
            ),

            const SizedBox(height: 24),

            // Price & CTA
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: MacroSnapTheme.neonGreen,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () {
                  Navigator.of(dialogCtx).pop();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SubscriptionScreen(),
                    ),
                  );
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_rounded, size: 18),
                    SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'View Pro plans',
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Dismiss
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: LocalizedText(
                AppText.uiNotNowa0e63d,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: MacroSnapTheme.textTertiary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _proFeature(IconData icon, String label, bool isDark) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: MacroSnapTheme.accentText(context, MacroSnapTheme.neonGreen),
            size: 14,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
        ),
      ],
    );
  }

  /// Cached tab pages so switching tabs doesn't re-create screens.
  ///
  /// Order is the nav order: Home Â· Cam Â· Habits Â· Health. The Health tab
  /// shows today's steps and calories from Health Connect alongside the food
  /// logs, so activity and intake live in one place.
  late final List<Widget> _tabPages = const [
    StitchHomeDashboard(),
    ScanScreen(waitForTabVisibility: true),
    HabitsTab(),
    HealthDashboardScreen(waitForTabVisibility: true),
    AdminDashboardScreen(),
  ];

  /// Keeps every visited tab mounted and paints only the selected one.
  ///
  /// `Offstage` keeps the State alive while hiding it (and `find.byType`
  /// skips it, matching the old "one page at a time" behaviour), and
  /// `TickerMode` stops hidden tabs from animating in the background.
  Widget _buildTabContent() {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < _tabCount; i++)
          if (_mountedTabs.contains(i))
            Offstage(
              offstage: i != _currentIndex,
              child: TickerMode(
                enabled: i == _currentIndex,
                child: TabPageReveal(
                  active: i == _currentIndex,
                  direction: _tabDirection,
                  // A cold tab must build its subtree first. Animating that
                  // same frame competes with layout and plugin startup. Warm
                  // tabs still animate when they become active.
                  animateOnMount: false,
                  child: _tabPages[i],
                ),
              ),
            ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // BadgeCelebration overlays the whole shell, so a badge earned by any
    // store (meal, weigh-in, streak) is announced without each screen caring.
    return BadgeCelebration(
      child: PopScope(
        // Back on the Scan tab returns Home (as before); on Home/Habits it
        // leaves the app. Only the visible tab may claim the back gesture.
        canPop: _currentIndex != 1,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _goToTab(0);
        },
        child: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.translucent,
            // Swipe left/right anywhere on the tab body to move to the
            // adjacent tab (Home ⇄ Scan ⇄ Habits). Instant switch.
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() < 300) return;
              if (velocity < 0) {
                // Swipe left → next tab
                if (_currentIndex < _tabCount - 1) {
                  _goToTab(_currentIndex + 1);
                }
              } else {
                // Swipe right → previous tab
                if (_currentIndex > 0) _goToTab(_currentIndex - 1);
              }
            },
            child: _buildTabContent(),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (BillingDistribution.githubDirectBuild)
                const GitHubUpdateBanner()
              else
                const PlayUpdateBanner(),
              _buildBottomNav(context),
            ],
          ),
        ),
      ),
    );
  }

  /// The bottom navigation from the export: flat destinations on
  /// surface-container-lowest, the active one in ember orange and every
  /// destination labelled — no expanding pill.
  Widget _buildBottomNav(BuildContext context) {
    final strings =
        (AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en')));
    final tabs = [
      (icon: Icons.home_rounded, label: strings.home),
      (icon: Icons.document_scanner_rounded, label: strings.scan),
      (icon: Icons.favorite_rounded, label: strings.habits),
      (icon: Icons.fitness_center_rounded, label: strings.health),
      (icon: Icons.analytics_outlined, label: strings.admin),
    ];
    return StitchBottomNav(
      items: [
        for (var index = 0; index < _tabCount; index++)
          StitchBottomNavItem(
            key: ValueKey('nav-$index'),
            icon: tabs[index].icon,
            label: tabs[index].label,
            isSelected: index == _currentIndex,
            onTap: () => _goToTab(index),
          ),
      ],
    );
  }
}
