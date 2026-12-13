import '../ui/stitch/stitch_tokens.dart';
import 'package:flutter/material.dart';

import '../models/diet_profile.dart';
import '../services/calorie_estimate.dart';
import '../services/crash_reporting.dart';
import '../services/habit_store.dart';
import '../services/health_service.dart';
import '../services/meal_store.dart';
import '../services/step_counter_service.dart';
import '../services/step_goal_service.dart';
import '../services/step_limit.dart';
import '../services/weight_store.dart';
import '../services/measurement_units.dart';

/// One card of the analysis page. The same enum is the scroll target of the
/// page and the argument the per-activity insight buttons pass in, so "open
/// the analysis of my water" and "show me everything" are the same screen.
enum AnalysisSection { nutrition, habits, water, movement, weight }

/// One place that answers "how am I doing?" across EVERY activity the app
/// tracks — food, habits, water, movement and weight — instead of making the
/// user visit five different cards to add the numbers up themselves.
///
/// Everything here is read from the stores the rest of the app already writes,
/// so the analysis can never disagree with the numbers shown elsewhere. It is
/// deliberately read-only: this is a summary, not another logging surface.
class ActivityAnalysisScreen extends StatefulWidget {
  const ActivityAnalysisScreen({super.key, this.focus});

  /// When set, the page opens scrolled to that activity's card and outlines it,
  /// so this screen serves both as the whole-day summary (Quick Actions) and as
  /// a per-activity drill-down (the insight buttons on each card).
  final AnalysisSection? focus;

  @override
  State<ActivityAnalysisScreen> createState() => _ActivityAnalysisScreenState();
}

class _ActivityAnalysisScreenState extends State<ActivityAnalysisScreen> {
  bool _loading = true;
  HealthToday? _health;

  /// Scroll targets for the focused card. Every section gets one so the page
  /// can also be focused after the fact without rebuilding keys.
  final Map<AnalysisSection, GlobalKey> _keys = {
    for (final section in AnalysisSection.values) section: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    MeasurementUnits.instance.addListener(_onUnitsChanged);
    _load();
  }

  @override
  void dispose() {
    MeasurementUnits.instance.removeListener(_onUnitsChanged);
    super.dispose();
  }

  void _onUnitsChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    // Each store is loaded defensively: one unavailable source (a missing
    // profile, a health platform that is not installed) must not blank the
    // whole analysis.
    try {
      await MealStore.instance.load();
    } catch (e, st) {
      logError('ActivityAnalysisScreen.loadMeals', e, st);
    }
    try {
      await HabitStore.instance.load();
    } catch (e, st) {
      logError('ActivityAnalysisScreen.loadHabits', e, st);
    }
    try {
      await WeightStore.instance.load();
    } catch (e, st) {
      logError('ActivityAnalysisScreen.loadWeight', e, st);
    }
    try {
      await DietPlanService.instance.load();
    } catch (e, st) {
      logError('ActivityAnalysisScreen.loadDietProfile', e, st);
    }
    try {
      _health = await HealthService.instance.fetchToday();
    } catch (e, st) {
      logError('ActivityAnalysisScreen.loadHealth', e, st);
    }
    if (mounted) {
      setState(() => _loading = false);
      _scrollToFocus();
    }
  }

  /// Brings the focused activity's card into view once it has been laid out.
  void _scrollToFocus() {
    final section = widget.focus;
    if (section == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys[section]?.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        alignment: 0.02,
      );
    });
  }

  GlobalKey _keyFor(AnalysisSection section) => _keys[section]!;

  /// One distinct colour per activity.
  ///
  /// The palette names lie: `neonGreen` is the SAME value as `neonOrange`
  /// (0xFFFF6B2B, "kept name for API compat") and `neonCyan` is a lighter
  /// violet. Reading them by name painted Nutrition, Habits and Weight the
  /// same orange and Water and Movement the same violet — five sections, three
  /// colours. These are the tokens that actually differ.
  Color _sectionColor(AnalysisSection section) => switch (section) {
    AnalysisSection.nutrition => StitchTokens.emberOrange,
    AnalysisSection.habits => StitchTokens.success,
    AnalysisSection.water => StitchTokens.secondary,
    AnalysisSection.movement => StitchTokens.macroCarbs,
    AnalysisSection.weight => StitchTokens.macroFats,
  };

  // ─── Date helpers ────────────────────────────────────────────────────────

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  double? get _weightDeltaKg {
    final entries = WeightStore.instance.entries;
    if (entries.length < 2) return null;
    final cutoff = _dayOnly(DateTime.now()).subtract(const Duration(days: 30));
    final recent = entries.where((e) => !e.date.isBefore(cutoff)).toList();
    if (recent.length < 2) return null;
    return recent.last.kg - recent.first.kg;
  }

  /// Today's steps from whichever source has the higher count.
  ///
  /// This page used to read Health Connect only, so a user whose steps come
  /// from the phone's own sensor — the Health tab's primary source — was told
  /// "Not connected" while thousands of steps were already counted. Both
  /// numbers are capped for a free account, so the two sources mean the same
  /// thing here and on the dashboard.
  int? get _stepsNow {
    final health = _health?.steps;
    final cappedHealth = health == null ? null : StepLimit.cap(health);
    final sensor = StepCounterService.instance.todaySteps;
    // Health Connect may report zero or a partial total while a newly granted
    // connection is syncing. Choose the higher source without adding them;
    // both can include the same phone steps.
    if (cappedHealth == null) return sensor;
    if (sensor == null) return cappedHealth;
    return cappedHealth >= sensor ? cappedHealth : sensor;
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  _headerButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      'Activity analysis',
                      textAlign: TextAlign.center,
                      style: StitchTokens.headlineMd.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 40, height: 40),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                        children: [
                          _nutritionCard(),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final habits = _habitsCard();
                              final water = _waterCard();
                              if (constraints.maxWidth < 350 ||
                                  MediaQuery.textScalerOf(context).scale(14) >
                                      18) {
                                return Column(
                                  children: [
                                    habits,
                                    const SizedBox(height: 12),
                                    water,
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: habits),
                                  const SizedBox(width: 12),
                                  Expanded(child: water),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          _movementCard(),
                          const SizedBox(height: 12),
                          _weightCard(),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 40,
      height: 40,
      child: Material(
        color: StitchTokens.surfaceContainer,
        borderRadius: StitchTokens.borderMd,
        child: IconButton(
          tooltip: label,
          onPressed: onPressed,
          icon: Icon(icon, size: 20, color: StitchTokens.onSurface),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
        ),
      ),
    );
  }

  Widget _card({
    required List<Widget> children,
    GlobalKey? key,
    AnalysisSection? section,
    Color color = StitchTokens.surfaceContainer,
    BorderRadius borderRadius = StitchTokens.borderXl,
    EdgeInsets padding = const EdgeInsets.all(24),
  }) {
    final focused = section != null && widget.focus == section;
    final decoration = BoxDecoration(color: color, borderRadius: borderRadius);
    return Container(
      key: key,
      width: double.infinity,
      padding: padding,
      // A focused card is outlined in its activity colour: arriving mid-list,
      // it has to be obvious which card the button was about.
      decoration: focused
          ? decoration.copyWith(
              border: Border.all(
                color: _sectionColor(section).withValues(alpha: 0.55),
                width: 1.4,
              ),
            )
          : decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _nutritionCard() {
    final profile = DietPlanService.instance.profile;
    final target = profile?.targetCalories;
    final eaten = MealStore.instance.todayCalories;
    final protein = MealStore.instance.todayProtein;
    final carbs = MealStore.instance.todayCarbs;
    final fats = MealStore.instance.todayFats;
    final progress = target == null || target <= 0
        ? null
        : (eaten / target).clamp(0.0, 1.0);
    return _card(
      key: _keyFor(AnalysisSection.nutrition),
      section: AnalysisSection.nutrition,
      children: [
        Row(
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 24,
              color: StitchTokens.emberOrange,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Nutrition',
                style: StitchTokens.titleLg.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ),
            Text(
              progress == null
                  ? 'No goal'
                  : '${(progress * 100).round()}% of goal',
              style: StitchTokens.monoSm.copyWith(
                color: StitchTokens.emberOrange,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RichText(
                  text: TextSpan(
                    style: StitchTokens.displayLgMobile.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                    children: [
                      TextSpan(text: '$eaten '),
                      TextSpan(
                        text: 'kcal',
                        style: StitchTokens.titleMd.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Text(
              target == null
                  ? 'Set a goal'
                  : '${(target - eaten).clamp(0, target)} kcal left',
              style: StitchTokens.monoSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final spacing = 8.0;
            final tileWidth = (constraints.maxWidth - spacing * 2) / 3;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _macroTile(
                  'Protein',
                  protein,
                  profile?.targetProtein,
                  StitchTokens.macroProtein,
                  tileWidth,
                ),
                const SizedBox(width: 8),
                _macroTile(
                  'Carbs',
                  carbs,
                  profile?.targetCarbs,
                  StitchTokens.macroCarbs,
                  tileWidth,
                ),
                const SizedBox(width: 8),
                _macroTile(
                  'Fats',
                  fats,
                  profile?.targetFats,
                  StitchTokens.macroFats,
                  tileWidth,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _macroTile(
    String label,
    double value,
    double? target,
    Color color,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          color: StitchTokens.macroTileSurface,
          borderRadius: StitchTokens.borderMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: StitchTokens.labelSm.copyWith(color: color)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                target == null
                    ? '${value.round()} g'
                    : '${value.round()} / ${target.round()} g',
                style: StitchTokens.monoSm.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _habitsCard() {
    final store = HabitStore.instance;
    final total = store.todayHabits.length;
    final done = store.todayCompleted;
    final streak = store.totalStreakPower;
    return _summaryTile(
      key: _keyFor(AnalysisSection.habits),
      section: AnalysisSection.habits,
      label: 'Habits',
      icon: Icons.favorite_border_rounded,
      iconColor: StitchTokens.success,
      value: '$done / $total',
      detail: streak == 0 ? 'Start a streak today' : '${streak}d streak',
      detailColor: StitchTokens.success,
    );
  }

  Widget _waterCard() {
    final store = HabitStore.instance;
    final goal = store.waterGoal;
    final today = store.waterToday;
    return _summaryTile(
      key: _keyFor(AnalysisSection.water),
      section: AnalysisSection.water,
      label: 'Hydration',
      icon: Icons.water_drop_outlined,
      iconColor: StitchTokens.secondary,
      value: '$today / $goal',
      detail: 'glasses today',
      detailColor: StitchTokens.onSurfaceVariant,
    );
  }

  Widget _summaryTile({
    required GlobalKey key,
    required AnalysisSection section,
    required String label,
    required IconData icon,
    required Color iconColor,
    required String value,
    required String detail,
    required Color detailColor,
  }) {
    return _card(
      key: key,
      section: section,
      color: StitchTokens.cardSurface,
      borderRadius: StitchTokens.borderMd,
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: StitchTokens.labelSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
            Icon(icon, size: 20, color: iconColor),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: StitchTokens.monoLg.copyWith(color: StitchTokens.onSurface),
        ),
        const SizedBox(height: 4),
        Text(detail, style: StitchTokens.bodyMd.copyWith(color: detailColor)),
      ],
    );
  }

  Widget _movementCard() {
    final steps = _stepsNow;
    final goal = StepGoalService.instance.effectiveGoal;
    final burned =
        _health?.caloriesBurned ??
        CalorieEstimate.activeKcal(
          steps: steps,
          weightKg: DietPlanService.instance.profile?.weightKg,
        )?.toDouble();
    return _detailRow(
      key: _keyFor(AnalysisSection.movement),
      section: AnalysisSection.movement,
      icon: Icons.directions_walk_rounded,
      iconColor: StitchTokens.secondary,
      title: 'Movement',
      subtitle: steps == null ? 'No steps yet' : '$steps of $goal steps',
      trailing: burned == null ? '— kcal' : '${burned.round()} kcal',
    );
  }

  Widget _weightCard() {
    final latest = WeightStore.instance.latestKg;
    final delta = _weightDeltaKg;
    return _detailRow(
      key: _keyFor(AnalysisSection.weight),
      section: AnalysisSection.weight,
      icon: Icons.monitor_weight_rounded,
      iconColor: StitchTokens.success,
      title: 'Weight trend',
      subtitle: latest == null
          ? 'No weigh-in yet'
          : 'Current: ${MeasurementUnits.instance.formatWeight(latest, decimals: 1)}',
      trailing: delta == null
          ? '— · 30d'
          : '${delta > 0 ? '+' : ''}${MeasurementUnits.instance.formatWeightDelta(delta)} · 30d',
    );
  }

  Widget _detailRow({
    required GlobalKey key,
    required AnalysisSection section,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String trailing,
  }) {
    return _card(
      key: key,
      section: section,
      color: StitchTokens.cardSurface,
      borderRadius: StitchTokens.borderMd,
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: StitchTokens.surfaceContainerHigh,
                borderRadius: StitchTokens.borderMd,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 22, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: StitchTokens.titleMd.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: StitchTokens.bodyMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                trailing,
                textAlign: TextAlign.end,
                style: StitchTokens.monoSm.copyWith(color: iconColor),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
