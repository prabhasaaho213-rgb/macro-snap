import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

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
import '../widgets/glass_card.dart';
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
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDark ? MacroSnapTheme.surfaceDark : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MacroSnapTheme.textTertiary(ctx),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Icon(
                      Icons.flag_rounded,
                      color: MacroSnapTheme.accentText(
                        context,
                        MacroSnapTheme.neonGreen,
                      ),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Daily step target',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'The ring, the percentage and the streak all count toward '
                  'this number.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: MacroSnapTheme.textTertiary(ctx),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final option in StepGoalService.goalOptions)
                      ChoiceChip(
                        label: Text(
                          StepLimit.isFree && option > StepLimit.freeDaily
                              ? '${_thousands(option)} steps \u{1F512}'
                              : '${_thousands(option)} steps',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                        selected: option == goal,
                        // A target the free plan cannot record is not a
                        // choice — it would just be a ring that never fills.
                        onSelected:
                            StepLimit.isFree && option > StepLimit.freeDaily
                            ? null
                            : (_) => Navigator.pop(ctx, option),
                      ),
                  ],
                ),
                if (StepLimit.isFree) ...[
                  const SizedBox(height: 10),
                  Text(
                    'The free plan records up to '
                    '${_thousands(StepLimit.freeDaily)} steps a day. Pro '
                    'unlocks every target up to 30,000.',
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.4,
                      color: MacroSnapTheme.textTertiary(ctx),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: FilledButton.styleFrom(
                      backgroundColor: MacroSnapTheme.neonGreen,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
      backgroundColor: isDark
          ? MacroSnapTheme.surfaceDark
          : MacroSnapTheme.surfaceLight,
      appBar: AppBar(
        title: const Text(
          'Health',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_rounded, size: 22),
            onPressed: () =>
                Navigator.push(context, habitFlowRoute(const SettingsScreen())),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _health,
        builder: (context, _) => _buildBody(context, isDark),
      ),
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
