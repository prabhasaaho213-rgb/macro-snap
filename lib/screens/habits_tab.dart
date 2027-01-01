import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import '../core/haptics.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart' show StitchHeaderLayout;
import '../models/habit.dart';
import '../services/habit_store.dart';
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import '../widgets/consistency_map.dart';
import '../widgets/gradient_button.dart';
import '../widgets/confetti_celebration.dart';
import '../widgets/pro_badge.dart';
import 'settings_screen.dart';
import 'subscription_screen.dart';
import '../widgets/swipe_action_background.dart';
import '../widgets/water_goal_picker.dart';
import 'habit_editor_screen.dart';

part 'habits_tab_cards.dart';
part 'habits_tab_mission.dart';
part 'habits_tab_sheets.dart';

class HabitsTab extends StatefulWidget {
  const HabitsTab({super.key});

  @override
  State<HabitsTab> createState() => _HabitsTabState();
}

class _HabitsTabState extends State<HabitsTab> {
  HabitStore get store => HabitStore.instance;
  bool _visible = false;
  bool _subscribed = false;
  bool _isAdmin = false;
  bool _previousAllDone = false; // Track to detect transition to all-complete
  bool _celebrationBaselineSet = false; // First build must not celebrate

  /// True when this user can create unlimited habits: the owner/admin account
  /// is always exempt (lifetime Pro) even before [SubscriptionService.load]
  /// finishes, and paying subscribers are exempt too.
  bool get _unlimitedHabits => _subscribed || _isAdmin;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wasVisible = _visible;
    _visible = TickerMode.valuesOf(context).enabled;
    if (_visible && !wasVisible) unawaited(_checkSub());
  }

  @override
  void initState() {
    super.initState();
    store.addListener(_onChanged);
    // Pro is granted asynchronously (local load → server verify → admin
    // claim). Re-check when it arrives, otherwise the habit limit kept its
    // lock on a Pro account until the tab was rebuilt from scratch.
    SubscriptionService.instance.addListener(_checkSub);
  }

  Future<void> _checkSub() async {
    if (!_visible || !mounted) return;
    // Resolve the admin flag FIRST (pure prefs read — instant) and store it on
    // the field immediately, so the owner is never gated even during the async
    // subscription-state load that follows (a defensive guard on top of
    // SubscriptionService.load() already granting admins lifetime Pro).
    final isAdmin = await SubscriptionService.instance.isAdmin();
    await SubscriptionService.instance.load();
    if (!mounted) return;
    final subscribed = SubscriptionService.instance.isSubscribed;
    if (isAdmin == _isAdmin && subscribed == _subscribed) return;
    _isAdmin = isAdmin;
    _subscribed = subscribed;
    if (_visible) setState(() {});
  }

  @override
  void dispose() {
    store.removeListener(_onChanged);
    SubscriptionService.instance.removeListener(_checkSub);
    super.dispose();
  }

  void _onChanged() {
    // Habit and water changes do not change subscription status. Avoid
    // reloading it on every tap and rebuilding a hidden tab.
    if (mounted && _visible) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final active = store.todayHabits;
    final completed = store.todayCompleted;
    final hasHabits = store.habits.isNotEmpty;
    final progress = active.isEmpty ? 0.0 : completed / active.length;

    // 🎉 Detect: all missions JUST completed → confetti celebration.
    // The tab's State is recreated on every visit, so the very first build
    // only records the baseline — a day that was already complete must never
    // replay the celebration when the user switches back to this tab.
    final allDone = active.isNotEmpty && completed >= active.length;
    if (!_celebrationBaselineSet) {
      _celebrationBaselineSet = true;
      _previousAllDone = allDone;
    } else if (allDone && !_previousAllDone) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ConfettiCelebration.show(context);
      });
      _previousAllDone = true;
    } else {
      _previousAllDone = allDone;
    }

    return Scaffold(
      backgroundColor: isDark
          ? MacroSnapTheme.surfaceDark
          : MacroSnapTheme.surfaceLight,
      body: SafeArea(
        child: RefreshIndicator(
          color: MacroSnapTheme.neonGreen,
          backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
          onRefresh: () async {
            await store.load();
            await _checkSub();
            if (mounted) setState(() {});
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
            children: [
              // Title row
              StitchHeaderLayout(
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LocalizedText(
                      AppText.uiDAILYMISSIONSd0b610,
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                    LocalizedText(
                      AppText.habits,
                      style: StitchTokens.headlineLg,
                    ),
                  ],
                ),
                actions: [
                  FilledButton.icon(
                    onPressed: () => _onCreateTap(context),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: LocalizedText(
                      AppText.newHabit,
                      style: StitchTokens.labelLg,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: StitchTokens.emberOrange,
                      foregroundColor: StitchTokens.onPrimaryContainer,
                      padding: const EdgeInsets.symmetric(
                        horizontal: StitchTokens.gutterLg,
                        vertical: StitchTokens.gutterSm,
                      ),
                      visualDensity: VisualDensity.compact,
                      shape: const StadiumBorder(),
                    ),
                  ),
                  const SizedBox(width: StitchTokens.gutterSm),
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: appLabel(context, AppText.settings),
                        child: GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            habitFlowRoute(const SettingsScreen()),
                          ),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: StitchTokens.surfaceContainer,
                              borderRadius: StitchTokens.borderMd,
                            ),
                            child: Icon(
                              Icons.settings_rounded,
                              color: StitchTokens.onSurfaceVariant,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              // ─── ─── NO HABITS YET ─── SHOW INLINE CREATE ─────
              if (!hasHabits) ...[
                const SizedBox(height: 14),
                AnimatedEntrance(
                  animate: false,
                  delayMs: 150,
                  child: _waterCard(),
                ),
                const SizedBox(height: 24),
                _emptyState(),
              ]
              // ─── ─── HAS HABITS ─── FULL LAYOUT ──────────────
              else ...[
                const SizedBox(height: 14),

                // ─── 1. Make It Count (Hero Card) ──────────────
                AnimatedEntrance(
                  animate: false,
                  delayMs: 0,
                  child: _heroCard(progress, completed, active.length),
                ),
                const SizedBox(height: StitchTokens.gutterLg),

                // ─── 4. Water Intake ────────────────────────────
                AnimatedEntrance(
                  animate: false,
                  delayMs: 150,
                  child: _waterCard(),
                ),
                const SizedBox(height: StitchTokens.gutterLg),

                // ─── 5. Consistency Map ─────────────────────────
                AnimatedEntrance(
                  animate: false,
                  delayMs: 200,
                  child: _consistencyMapCard(),
                ),
                const SizedBox(height: StitchTokens.gutterLg),
                // ─── 2. Missions ────────────────────────
                AnimatedEntrance(
                  animate: false,
                  delayMs: 50,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LocalizedText(
                        AppText.uiMissions,
                        style: StitchTokens.titleLg,
                      ),
                      const SizedBox(height: StitchTokens.gutterSm),
                      if (active.isEmpty)
                        _emptyState()
                      else
                        ReorderableListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          buildDefaultDragHandles: false,
                          // The default drag proxy wraps the dragged card in
                          // an elevated Material whose RECTANGULAR shadow
                          // ignores the card's rounded corners (the grey box
                          // that visually cuts into the card above). Replace
                          // it with a transparent Material + a shadow that
                          // follows the card's own 28px radius.
                          proxyDecorator: (child, index, animation) {
                            return AnimatedBuilder(
                              animation: animation,
                              builder: (context, _) {
                                return Material(
                                  type: MaterialType.transparency,
                                  elevation: 0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.22 * animation.value,
                                          ),
                                          blurRadius: 20,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: child,
                                  ),
                                );
                              },
                            );
                          },
                          onReorderItem: (oldI, newI) {
                            Future.delayed(
                              const Duration(milliseconds: 350),
                              () {
                                final h = active[oldI];
                                final reordered = List<Habit>.from(active)
                                  ..removeAt(oldI)
                                  ..insert(newI, h);
                                final reorderedIds = reordered
                                    .map((x) => x.id)
                                    .toSet();
                                final merged = <Habit>[];
                                var vi = 0;
                                for (final habit in store.habits) {
                                  if (reorderedIds.contains(habit.id)) {
                                    merged.add(reordered[vi++]);
                                  } else {
                                    merged.add(habit);
                                  }
                                }
                                store.habits
                                  ..clear()
                                  ..addAll(merged);
                                store.save();
                              },
                            );
                          },
                          children: active.asMap().entries.map((entry) {
                            final i = entry.key;
                            final h = entry.value;
                            // No entrance animation after creating a habit — the
                            // KeyedSubtree keeps the unique key ReorderableListView
                            // requires on its direct children.
                            return KeyedSubtree(
                              key: ValueKey('habit_${h.id}'),
                              child: Material(
                                // Transparent so the framework's default
                                // rectangular Material background is never
                                // painted under the card during a drag.
                                type: MaterialType.transparency,
                                child: _missionCard(h, isDark, index: i),
                              ),
                            );
                          }).toList(),
                        ),

                      // ─── Habit Limit Indicator ───────────────────────
                      // Hidden for subscribers AND the admin (both unlimited).
                      if (!_unlimitedHabits && store.habits.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _habitLimitCard(isDark),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ─── CREATE TAP HANDLER ────────────────────────────────────
  String _monthDay(DateTime d) {
    return MaterialLocalizations.of(context).formatShortMonthDay(d);
  }

  void _onCreateTap(BuildContext context) {
    if (store.habitLimitReached && !_unlimitedHabits) {
      _showProUpsell(context);
    } else {
      _showCreateHabitSheet(context);
    }
  }
}
