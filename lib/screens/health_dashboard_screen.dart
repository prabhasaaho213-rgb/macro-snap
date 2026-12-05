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
import 'settings_screen.dart';
import 'subscription_screen.dart';

part 'health_dashboard_controller.dart';
part 'health_dashboard_content.dart';
part 'health_dashboard_cards.dart';

/// Shows steps from the phone sensor or Health Connect alongside meal intake.
/// Phone steps arrive as sensor events. Health Connect is polled while this
/// tab is visible and can also be refreshed by pulling down.
class HealthDashboardScreen extends StatefulWidget {
  const HealthDashboardScreen({super.key});

  @override
  State<HealthDashboardScreen> createState() => _HealthDashboardScreenState();
}

class _HealthDashboardScreenState extends State<HealthDashboardScreen> {
  final _health = _HealthDashboardController();

  /// The daily step goal the ring fills toward. Kept in [StepGoalService]
  /// (prefs-backed) so the target — and the streak that depends on it — is
  /// the same every time the tab is rebuilt.
  /// Pinned to the free plan's ceiling until the account is Pro, so the ring
  /// can actually be completed on the free plan.
  int get _stepGoal => StepLimit.goal(StepGoalService.instance.goal);

  @override
  void initState() {
    super.initState();
    _health.start();
  }

  @override
  void dispose() {
    _health.dispose();
    super.dispose();
  }

  /// Lets the user move the daily target in 5,000-step steps.
  Future<void> _pickGoal() async {
    unawaited(Haptics.light());
    final goal = _stepGoal;
    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(
              'Daily step target',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            for (final option in StepGoalService.goalOptions)
              ListTile(
                title: Text('${_thousands(option)} steps'),
                subtitle: Text(switch (option) {
                  6000 => 'Light',
                  8000 => 'Moderate',
                  10000 => 'Daily goal',
                  12000 => 'Active',
                  _ => 'Daily activity',
                }),
                selected: option == goal,
                trailing: StepLimit.isFree && option > StepLimit.freeDaily
                    ? const Icon(Icons.lock_outline_rounded)
                    : option == goal
                    ? const Icon(Icons.check_circle_outline_rounded)
                    : null,
                enabled: !StepLimit.isFree || option <= StepLimit.freeDaily,
                onTap: () => Navigator.pop(ctx, option),
              ),
            if (StepLimit.isFree)
              Text(
                'Free records up to ${_thousands(StepLimit.freeDaily)} steps a day.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
          ],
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
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      appBar: _stitchHeader(context),
      body: ListenableBuilder(
        listenable: _health,
        builder: (context, _) => _buildBody(context, isDark),
      ),
    );
  }

  /// The Activity & energy header from the design export: an eyebrow, the
  /// screen title, the Health Connect state and Settings — no centered AppBar.
  PreferredSizeWidget _stitchHeader(BuildContext context) {
    final connected = _health._hasReadPermission;
    return AppBar(
      backgroundColor: StitchTokens.surface,
      elevation: 0,
      toolbarHeight: 80,
      titleSpacing: StitchTokens.pageMargin,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'ACTIVITY & ENERGY',
            style: StitchTokens.labelSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          Text('Health', style: StitchTokens.headlineLg),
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
              Text(
                connected ? 'Connected' : 'Not connected',
                style: StitchTokens.labelSm,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Settings',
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
