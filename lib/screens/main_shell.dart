import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_nav.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../services/admin_dashboard_service.dart';
import '../services/currency_service.dart';
import '../services/league_invite.dart';
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import '../widgets/notification_prompt.dart';
import '../widgets/play_update_banner.dart';
import '../widgets/badge_board.dart';
import 'admin_dashboard_screen.dart';
import 'friends_league_screen.dart';
import 'home_screen.dart';
import 'habits_tab.dart';
import 'health_dashboard_screen.dart';
import 'scan_screen.dart';
import 'subscription_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _dashboardAllowed = false;
  String? _dashboardUid;
  int _accessCheck = 0;
  StreamSubscription<User?>? _authSubscription;
  Timer? _accessRetry;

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
    WidgetsBinding.instance.addObserver(this);
    if (Firebase.apps.isNotEmpty) {
      _authSubscription = FirebaseAuth.instance.idTokenChanges().listen((user) {
        unawaited(_updateDashboardAccess(user));
      });
    }
    // Launch prompts, ordered so dialogs never stack: subscription upsell
    // first, then the notification-permission ask if still denied.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _maybeShowLaunchPrompts(),
    );
  }

  /// Single entry point for tab changes (bottom-nav taps, swipes, notification
  /// taps). Tab switches are instant — no transition animation.
  void _goToTab(int index) {
    if (index < 0 || index >= _tabCount) return;
    // Every tab change ticks, including a tap on the tab already showing, so
    // the bar never feels dead. Light impact (not selectionClick) — the
    // selection tick was too faint to notice on most phones.
    Haptics.light();
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _mountedTabs.add(index);
    });
    // Lets the Scan tab pause its camera while the user is elsewhere.
    scanTabVisible.value = index == 1;
    // Lets the Health tab poll only while it is the visible tab.
    healthTabVisible.value = index == 3;
  }

  void _onShellTabChanged() {
    if (mounted) _goToTab(shellTabIndex.value);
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
    _setDashboardAllowed(allowed);
    unawaited(AdminDashboardService.rememberAccess(user, allowed));
    if (allowed) unawaited(AdminDashboardService.registerAlerts(user));
  }

  void _setDashboardAllowed(bool allowed) {
    if (!mounted || allowed == _dashboardAllowed) return;
    setState(() {
      _dashboardAllowed = allowed;
      if (!allowed) {
        _mountedTabs.remove(_tabPages.length - 1);
        if (_currentIndex >= _tabCount) _currentIndex = 0;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && Firebase.apps.isNotEmpty) {
      unawaited(_updateDashboardAccess(FirebaseAuth.instance.currentUser));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accessRetry?.cancel();
    unawaited(_authSubscription?.cancel());
    shellTabIndex.removeListener(_onShellTabChanged);
    scanTabVisible.value = false;
    healthTabVisible.value = false;
    super.dispose();
  }

  Future<void> _maybeShowLaunchPrompts() async {
    await _maybeShowSubscription();
    // Notification permission: the phone's own Allow / Deny dialog, asked
    // once the UI is up. No in-app pre-prompt, and no navigation on a launch.
    if (mounted) {
      await maybeShowNotificationPrompt();
    }
    // An invite link that opened the app waits until the shell exists: joining
    // needs the signed-in account, and pushing from the splash would race it.
    await _openPendingLeagueInvite();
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
    await SubscriptionService.instance.load();
    // Give Firebase a moment to restore the session before deciding: the
    // admin's lifetime grant lands via authStateChanges a beat later, and a
    // decision made before that is how the owner got asked to subscribe on
    // every fresh install.
    try {
      await FirebaseAuth.instance.authStateChanges().first.timeout(
        const Duration(seconds: 2),
        onTimeout: () => null,
      );
    } catch (_) {
      // No Firebase (tests, a build without it) — decide with what we have.
    }
    final prefs = await SharedPreferences.getInstance();
    final offered = prefs.getBool('subscription_offered') ?? false;
    final proOrAdmin = await SubscriptionService.instance.unlocksPro();
    final phone = prefs.getString('phone');
    if (!offered && !proOrAdmin && phone != null && mounted) {
      await prefs.setBool('subscription_offered', true);
      if (mounted) {
        await showDialog(
          context: context,
          barrierDismissible: true,
          builder: (ctx) => _proUpsellMini(ctx),
        );
      }
    }
  }

  Widget _proUpsellMini(BuildContext dialogCtx) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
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
            Text(
              'Unlock MacroSnap Pro',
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
              'Unlimited AI food scans',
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
                          // Full label — FittedBox shrinks it to fit narrow
                          // screens instead of cutting it with an ellipsis.
                          // The ₹1 intro is once per account, so only promise
                          // it when this account still has it.
                          SubscriptionService.instance.introEligible
                              ? 'SUBSCRIBE · ${CurrencyService.instance.monthlyLabel}/mo · ${CurrencyService.instance.introLabel} first month'
                              : 'SUBSCRIBE · ${CurrencyService.instance.monthlyLabel}/mo',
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
              child: Text(
                'Not now',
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
    HomeScreen(),
    ScanScreen(),
    HabitsTab(),
    HealthDashboardScreen(),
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
                child: _tabPages[i],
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
            children: [const PlayUpdateBanner(), _buildBottomNav(context)],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF17171D) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.04),
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Leave room for the active label even in a narrow five-tab bar.
              final iconWidth = (constraints.maxWidth / (_tabCount + 1))
                  .clamp(0.0, 48.0)
                  .toDouble();
              final selectedWidth =
                  (constraints.maxWidth - iconWidth * (_tabCount - 1) - 8)
                      .clamp(iconWidth, 140.0)
                      .toDouble();
              const tabs = [
                (icon: Icons.home_rounded, label: 'Home'),
                (icon: Icons.document_scanner_outlined, label: 'Scan'),
                (icon: Icons.favorite_rounded, label: 'Habits'),
                (icon: Icons.fitness_center_rounded, label: 'Health'),
                (icon: Icons.analytics_outlined, label: 'Admin'),
              ];
              return Row(
                key: ValueKey(_tabCount),
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var index = 0; index < _tabCount; index++)
                    _NavItem(
                      icon: tabs[index].icon,
                      label: tabs[index].label,
                      width: index == _currentIndex ? selectedWidth : iconWidth,
                      isSelected: index == _currentIndex,
                      onTap: () => _goToTab(index),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.width,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double width;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: width,
          height: 48,
          decoration: BoxDecoration(
            color: isSelected
                ? MacroSnapTheme.neonOrange
                : (dark ? Colors.white : Colors.black).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: isSelected
                      ? Colors.black
                      : (dark ? Colors.white : const Color(0xFF364153)),
                ),
                if (isSelected)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
