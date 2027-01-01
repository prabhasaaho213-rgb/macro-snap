import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';
import '../ui/stitch/stitch_widgets.dart';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../ui/stitch/stitch_tokens.dart';
import '../core/app_nav.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../models/diet_profile.dart';
import '../services/calorie_estimate.dart';
import '../services/crash_reporting.dart';
import '../services/health_service.dart';
import '../services/leaderboard_service.dart';
import '../services/meal_store.dart';
import '../services/step_counter_service.dart';
import '../services/step_goal_service.dart';
import '../services/step_limit.dart';
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import '../widgets/steps_history_card.dart';
import 'settings_screen.dart';
import 'subscription_screen.dart';

part 'health_dashboard_controller.dart';
part 'health_dashboard_content.dart';
part 'health_dashboard_cards.dart';

/// Shows steps from the phone sensor or Health Connect alongside meal intake.
/// Phone steps arrive as sensor events. Health Connect is polled while this
/// tab is visible and can also be refreshed by pulling down.
class HealthDashboardScreen extends StatefulWidget {
  const HealthDashboardScreen({
    super.key,
    this.reviewOpenGoal = false,
    this.waitForTabVisibility = false,
  });

  /// Opens only the goal component in the local Stitch review build.
  final bool reviewOpenGoal;
  final bool waitForTabVisibility;

  @override
  State<HealthDashboardScreen> createState() => _HealthDashboardScreenState();
}

class _HealthDashboardScreenState extends State<HealthDashboardScreen>
    with WidgetsBindingObserver {
  final _health = _HealthDashboardController();
  Timer? _startTimer;
  bool _started = false;

  void _onVisibilityChanged() {
    _startTimer?.cancel();
    if (!healthTabVisible.value || _started) return;
    // Let the tab reveal finish before requesting permissions or starting
    // native health queries. Cancel if the user immediately leaves the tab.
    _startTimer = Timer(const Duration(milliseconds: 220), () {
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (mounted &&
          healthTabVisible.value &&
          !_started &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
        _started = true;
        _health.start();
      }
    });
  }

  /// The daily step goal the ring fills toward. Kept in [StepGoalService]
  /// (prefs-backed) so the target — and the streak that depends on it — is
  /// the same every time the tab is rebuilt.
  /// Pinned to the free plan's ceiling until the account is Pro, so the ring
  /// can actually be completed on the free plan.
  int get _stepGoal => StepLimit.goal(StepGoalService.instance.goal);

  @override
  void initState() {
    super.initState();
    if (widget.reviewOpenGoal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickGoal();
      });
    } else if (widget.waitForTabVisibility) {
      WidgetsBinding.instance.addObserver(this);
      healthTabVisible.addListener(_onVisibilityChanged);
      _onVisibilityChanged();
    } else {
      _started = true;
      _health.start();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _onVisibilityChanged();
    } else {
      _startTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    if (widget.waitForTabVisibility) {
      WidgetsBinding.instance.removeObserver(this);
      healthTabVisible.removeListener(_onVisibilityChanged);
    }
    _health.dispose();
    super.dispose();
  }

  /// Lets the user move the daily target in 5,000-step steps.
  Future<void> _pickGoal() async {
    unawaited(Haptics.light());
    final goal = _stepGoal;
    var showMore = false;
    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: StitchTokens.surfaceContainerLowest,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: StitchTokens.cardDecoration(
                color: StitchTokens.surfaceContainer,
                borderRadius: StitchTokens.borderXl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.directions_walk_rounded,
                        color: StitchTokens.secondary,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: LocalizedText(
                          AppText.dailyStepTarget,
                          style: StitchTokens.headlineMd,
                        ),
                      ),
                      LocalizedText(
                        AppText.health,
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  for (final option in [
                    if (StepLimit.isFree) StepLimit.freeDaily,
                    ...StepGoalService.goalOptions.take(
                      showMore ? StepGoalService.goalOptions.length : 4,
                    ),
                  ]) ...[
                    _stepGoalChoice(
                      option,
                      selected: option == goal,
                      locked: StepLimit.isFree && option > StepLimit.freeDaily,
                      onTap: () {
                        unawaited(Haptics.tap());
                        Navigator.pop(ctx, option);
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (!showMore)
                    TextButton(
                      onPressed: () {
                        unawaited(Haptics.tap());
                        setSheetState(() => showMore = true);
                      },
                      child: const LocalizedText(AppText.uiMoreTargetsce9b6d),
                    ),
                  if (StepLimit.isFree)
                    LocalizedPhrase(
                      AppPhrase.uiPhrase23beaa633f97,
                      [(_thousands(StepLimit.freeDaily)).toString()],
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (chosen == null) return;
    await StepGoalService.instance.setGoal(chosen);
    if (!mounted) return;
    // A new, smaller target may already be met by today's steps — read the
    // same number the dashboard shows (phone sensor first, Health Connect
    // when higher), not the Health-only value, which is null for a user who
    // never connected Health and would leave a met goal uncounted.
    final steps = _health._stepsNow;
    if (steps != null) await StepGoalService.instance.recordToday(steps);
    unawaited(Haptics.medium());
  }

  Widget _stepGoalChoice(
    int option, {
    required bool selected,
    required bool locked,
    required VoidCallback onTap,
  }) {
    final subtitle = switch (option) {
      5000 => 'Free',
      6000 => 'Light',
      8000 => 'Moderate',
      10000 => 'Daily goal',
      12000 => 'Active',
      _ => 'Custom target',
    };
    return StitchCardMaterial(
      color: StitchTokens.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: StitchTokens.borderLg,
        side: selected
            ? const BorderSide(color: StitchTokens.secondary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: locked ? null : onTap,
        borderRadius: StitchTokens.borderLg,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: LocalizedPhrase(
                  AppPhrase.uiPhrasebcc7ab3bb6a9,
                  [(_thousands(option)).toString()],
                  style: StitchTokens.monoLg.copyWith(
                    color: selected
                        ? StitchTokens.secondary
                        : StitchTokens.onSurface,
                  ),
                ),
              ),
              if (locked)
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 17,
                  color: StitchTokens.onSurfaceVariant,
                )
              else if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: StitchTokens.secondary,
                )
              else
                Text(
                  subtitle,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reviewOpenGoal) {
      return const Scaffold(
        backgroundColor: StitchTokens.surfaceContainerLowest,
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: ListenableBuilder(
          listenable: _health,
          builder: (context, _) => _stitchHeader(context),
        ),
      ),
      body: ListenableBuilder(
        listenable: _health,
        builder: (context, _) => _buildBody(context, isDark),
      ),
    );
  }

  /// The Activity & energy header from the design export: an eyebrow, the
  /// screen title, the Health Connect state and Settings — no centered AppBar.
  PreferredSizeWidget _stitchHeader(BuildContext context) {
    final healthConnected = _health._hasReadPermission;
    final phoneStepsActive = _health._sensorActive;
    final status = healthConnected
        ? 'Health Connect'
        : phoneStepsActive
        ? 'Phone steps'
        : 'Not connected';
    final connected = healthConnected || phoneStepsActive;
    return AppBar(
      backgroundColor: StitchTokens.surface,
      elevation: 0,
      toolbarHeight: 80,
      titleSpacing: StitchTokens.pageMargin,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LocalizedText(
            AppText.uiACTIVITYENERGYd3083b,
            style: StitchTokens.labelSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          LocalizedText(AppText.health, style: StitchTokens.headlineLg),
        ],
      ),
      actions: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: StitchTokens.gutterSm,
            vertical: StitchTokens.gutterXs,
          ),
          decoration: BoxDecoration(
            color: StitchTokens.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: connected
                      ? StitchTokens.success
                      : StitchTokens.onSurfaceVariant,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: StitchTokens.gutterXs),
              Text(status, style: StitchTokens.labelSm),
            ],
          ),
        ),
        IconButton(
          tooltip: appLabel(context, AppText.settings),
          icon: const Icon(Icons.settings_rounded, size: 22),
          onPressed: () =>
              Navigator.push(context, habitFlowRoute(const SettingsScreen())),
        ),
        const SizedBox(width: StitchTokens.gutterXs),
      ],
    );
  }

  /// Opens the plans from the step ceiling, then re-reads the subscription so
  /// a purchase lifts the cap without leaving the tab.
  Future<void> _openStepsPro() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
    );
    if (!mounted) return;
    await SubscriptionService.instance.load();
  }
}

String _thousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
