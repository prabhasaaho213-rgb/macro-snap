import '../../widgets/localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_nav.dart';
import '../../core/theme.dart';
import '../../models/bmi.dart';
import '../../models/diet_profile.dart';
import '../../models/meal_record.dart';
import '../../screens/activity_analysis_screen.dart';
import '../../screens/bmi_screen.dart';
import '../../screens/chat_screen.dart';
import '../../screens/diet_plan_screen.dart';
import '../../screens/leaderboard_screen.dart';
import '../../screens/result_screen.dart';
import '../../screens/settings_screen.dart';
import '../../screens/subscription_screen.dart';
import '../../services/meal_store.dart';
import '../../services/scan_gate.dart';
import '../../services/subscription_service.dart';
import '../../services/weight_store.dart';
import '../../services/measurement_units.dart';
import '../../widgets/animations.dart';
import '../../widgets/pro_badge.dart';
import '../../widgets/weight_trend_chart.dart';
import 'stitch_tokens.dart';
import 'stitch_widgets.dart';

/// `home_dashboard` from `stitch_ui_refactoring_assistant`.
///
/// The layout is the export's, top to bottom: greeting and scans badge,
/// the unified calorie hero card, the four quick actions, today's meals and
/// the BMI card — the same data the screen has always read.
class StitchHomeDashboard extends StatefulWidget {
  const StitchHomeDashboard({super.key});

  @override
  State<StitchHomeDashboard> createState() => _StitchHomeDashboardState();
}

class _StitchHomeDashboardState extends State<StitchHomeDashboard> {
  String _name = userNameNotifier.value;
  bool _guruUnlocked = false;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell keeps visited tabs mounted. Inherited TickerMode changes
    // rebuild this page when it becomes visible again.
    _visible = TickerMode.valuesOf(context).enabled;
  }

  @override
  void initState() {
    super.initState();
    MealStore.instance.changeNotifier.addListener(_onChanged);
    userNameNotifier.addListener(_onNameChanged);
    SubscriptionService.instance.addListener(_onSubscriptionChanged);
    WeightStore.instance.addListener(_onChanged);
    DietPlanService.instance.addListener(_onChanged);
    MeasurementUnits.instance.addListener(_onChanged);
    _guruUnlocked =
        SubscriptionService.instance.isSubscribed ||
        SubscriptionService.instance.adminKnown == true;
    unawaited(_load());
    unawaited(_resolveGuruUnlock());
  }

  Future<void> _resolveGuruUnlock() async {
    if (SubscriptionService.instance.isSubscribed) return;
    final admin = await SubscriptionService.instance.isAdmin();
    if (admin && mounted && !_guruUnlocked) {
      setState(() => _guruUnlocked = true);
    }
  }

  Future<void> _load() async {
    await _readName();
    await MealStore.instance.load();
    await DietPlanService.instance.load(restoreCloud: false);
    if (!mounted) return;
    setState(() {
      _guruUnlocked = SubscriptionService.instance.isPro;
    });
    unawaited(ScanGate.getScansRemaining());
  }

  Future<void> _readName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = (prefs.getString('name') ?? prefs.getString('nickname') ?? '')
        .trim();
    if (name.isEmpty || !mounted) return;
    if (name != _name) setState(() => _name = name);
    if (userNameNotifier.value != name) userNameNotifier.value = name;
  }

  void _onChanged() {
    if (mounted && _visible) setState(() {});
  }

  void _onNameChanged() {
    final newName = userNameNotifier.value;
    if (!mounted || newName == _name) return;
    _name = newName;
    if (_visible) setState(() {});
  }

  void _onSubscriptionChanged() {
    if (!mounted) return;
    final unlocked = SubscriptionService.instance.isSubscribed;
    if (_guruUnlocked != unlocked) {
      _guruUnlocked = unlocked;
      if (_visible) setState(() {});
    }
    unawaited(_resolveGuruUnlock());
  }

  @override
  void dispose() {
    MealStore.instance.changeNotifier.removeListener(_onChanged);
    userNameNotifier.removeListener(_onNameChanged);
    SubscriptionService.instance.removeListener(_onSubscriptionChanged);
    WeightStore.instance.removeListener(_onChanged);
    DietPlanService.instance.removeListener(_onChanged);
    MeasurementUnits.instance.removeListener(_onChanged);
    super.dispose();
  }

  Future<void> _openGuru() async {
    final unlocked =
        _guruUnlocked || await SubscriptionService.instance.unlocksPro();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            unlocked ? const ChatScreen() : const SubscriptionScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = DietPlanService.instance.profile;
    final targetCalories = profile?.targetCalories ?? 2000;
    final meals = MealStore.instance.todayMeals;
    var consumed = 0;
    var protein = 0.0;
    var carbs = 0.0;
    var fats = 0.0;
    for (final meal in meals) {
      consumed += meal.calories;
      protein += meal.protein;
      carbs += meal.carbs;
      fats += meal.fats;
    }
    final progress = targetCalories <= 0
        ? 0.0
        : (consumed / targetCalories).clamp(0.0, 1.0);
    final left = (targetCalories - consumed).round();

    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              physics: const BouncingScrollPhysics(),
              itemCount: meals.length + 2,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _header(context),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: StitchTokens.pageMargin,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _calorieHero(
                              consumed: consumed,
                              target: targetCalories,
                              left: left,
                              progress: progress,
                              profile: profile,
                              protein: protein,
                              carbs: carbs,
                              fats: fats,
                            ),
                            const SizedBox(height: StitchTokens.gutterLg),
                            _quickActions(context),
                            const SizedBox(height: StitchTokens.gutterLg),
                            StitchSectionTitle(
                              title: appLabel(context, AppText.uiTodaySMealse42a6c),
                              trailing: appStrings(context).uiPhrase8632d180d8ca(meals.length.toString()),
                            ),
                            if (meals.isEmpty)
                              StitchSurface.interactive(
                                child: Row(
                                  children: [
                                    const Icon(Icons.restaurant_outlined, color: StitchTokens.primary),
                                    const SizedBox(width: StitchTokens.gutterMd),
                                    Expanded(
                                      child: Text(
                                        appLabel(context, AppText.uiLabel50bf8851c631),
                                        style: StitchTokens.titleMd,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => openShellTab(1),
                                      child: Text(appLabel(context, AppText.scan)),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }
                if (index <= meals.length) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                      StitchTokens.pageMargin, 0, StitchTokens.pageMargin, StitchTokens.gutterSm,
                    ),
                    child: _mealTile(context, meals[index - 1]),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(
                    StitchTokens.pageMargin, StitchTokens.gutterLg, StitchTokens.pageMargin, 0,
                  ),
                  child: _bmiCard(context),
                );
              },
            ),
            Positioned(
              right: StitchTokens.pageMargin,
              bottom: 20,
              child: StitchGuruButton(
                locked: !_guruUnlocked,
                onTap: () => unawaited(_openGuru()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? appLabel(context, AppText.uiLabel90a90a48e23d)
        : hour < 18
        ? appLabel(context, AppText.uiLabeld325e1bbfd1c)
        : appLabel(context, AppText.uiLabel15a421e4cf76);
    return StitchHeader(
      label: greeting,
      headline: _name.isNotEmpty ? _name : 'MacroSnap',
      actions: [
        ValueListenableBuilder<int?>(
          valueListenable: ScanGate.remaining,
          builder: (context, scans, _) {
            final pro = SubscriptionService.instance.isPro;
            final value = !pro
                ? appLabel(context, AppText.uiLabel52ec2049477e)
                : scans == null
                ? '—'
                : '$scans';
            return StitchBadge(
              value: value,
              label: pro
                  ? appStrings(context).homeScansRemaining(value, ScanGate.dailyLimit.toString())
                  : appLabel(context, AppText.uiLabelc84c2f465c67),
            );
          },
        ),
        StitchIconButton(
          icon: Icons.settings_outlined,
          label: appLabel(context, AppText.uiLabelca381c1e76e6),
          onTap: () =>
              Navigator.push(context, habitFlowRoute(const SettingsScreen())),
        ),
      ],
    );
  }

  Widget _calorieHero({
    required int consumed,
    required int target,
    required int left,
    required double progress,
    required DietProfile? profile,
    required double protein,
    required double carbs,
    required double fats,
  }) {
    final macroMeters = [
      StitchMacroMeter(
        label: appLabel(context, AppText.protein),
        value: protein,
        target: profile?.targetProtein ?? 150,
        color: StitchTokens.macroProtein,
      ),
      StitchMacroMeter(
        label: appLabel(context, AppText.carbs),
        value: carbs,
        target: profile?.targetCarbs ?? 250,
        color: StitchTokens.macroCarbs,
      ),
      StitchMacroMeter(
        label: appLabel(context, AppText.fats),
        value: fats,
        target: profile?.targetFats ?? 67,
        color: StitchTokens.macroFats,
      ),
    ];
    final stackMacroMeters =
        MediaQuery.textScalerOf(context).scale(1) > 1.25 ||
        MediaQuery.sizeOf(context).width < 350;

    return StitchSurface.hero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appLabel(context, AppText.uiTODAYea4171),
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: StitchTokens.gutterXs),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _thousands(consumed),
                              style: StitchTokens.displayLgMobile.copyWith(
                                color: StitchTokens.onSurface,
                                fontFeatures: StitchTokens.tabular,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: StitchTokens.gutterXs),
                        Text(
                          'kcal',
                          style: StitchTokens.titleMd.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: StitchTokens.gutterXs),
                    Text(
                      left >= 0
                          ? appStrings(context).uiPhrase0cc16fbf9fc1(_thousands(left), _thousands(target))
                          : appStrings(context).homeCaloriesOver(_thousands(-left), _thousands(target)),
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: StitchTokens.gutterMd),
              StitchCalorieArc(
                value: progress,
                percentage: '${(progress * 100).round()}%',
              ),
            ],
          ),
          const SizedBox(height: StitchTokens.gutterLg),
          const Divider(
            height: 0.5,
            thickness: 0.5,
            color: StitchTokens.outlineVariant,
          ),
          const SizedBox(height: StitchTokens.gutterLg),
          if (stackMacroMeters)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < macroMeters.length; i++) ...[
                  if (i > 0) const SizedBox(height: StitchTokens.gutterSm),
                  macroMeters[i],
                ],
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < macroMeters.length; i++) ...[
                  if (i > 0) const SizedBox(width: StitchTokens.gutterMd),
                  Expanded(child: macroMeters[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: StitchQuickAction(
            icon: Icons.photo_camera_rounded,
            label: appLabel(context, AppText.uiLabel98df9a59f064),
            color: StitchTokens.emberOrange,
            onTap: () => openShellTab(1),
          ),
        ),
        const SizedBox(width: StitchTokens.gutterSm),
        Expanded(
          child: StitchQuickAction(
            icon: Icons.insights_rounded,
            label: appLabel(context, AppText.analysis),
            color: StitchTokens.secondary,
            onTap: () => Navigator.push(
              context,
              habitFlowRoute(const ActivityAnalysisScreen()),
            ),
          ),
        ),
        const SizedBox(width: StitchTokens.gutterSm),
        Expanded(
          child: StitchQuickAction(
            icon: Icons.restaurant_menu_rounded,
            label: appLabel(context, AppText.diet),
            color: StitchTokens.primary,
            onTap: () async {
              await DietPlanService.instance.load();
              if (!context.mounted) return;
              await Navigator.push(
                context,
                habitFlowRoute(const DietPlanScreen()),
              );
            },
          ),
        ),
        const SizedBox(width: StitchTokens.gutterSm),
        Expanded(
          child: StitchQuickAction(
            icon: Icons.emoji_events_rounded,
            label: appLabel(context, AppText.uiLabela4130d7d2c3a),
            color: StitchTokens.macroCarbs,
            onTap: () => Navigator.push(
              context,
              habitFlowRoute(const LeaderboardScreen()),
            ),
          ),
        ),
      ],
    );
  }

  Widget _mealTile(BuildContext context, MealRecord meal) {
    final icon = switch (meal.category.toLowerCase()) {
      'breakfast' => Icons.breakfast_dining_rounded,
      'lunch' => Icons.lunch_dining_rounded,
      'dinner' => Icons.dinner_dining_rounded,
      'snack' || 'dessert' => Icons.icecream_rounded,
      _ => Icons.restaurant_rounded,
    };
    final color = switch (meal.category.toLowerCase()) {
      'breakfast' => StitchTokens.emberOrange,
      'lunch' => StitchTokens.macroCarbs,
      'dinner' => StitchTokens.primary,
      _ => StitchTokens.secondary,
    };
    return StitchMealTile(
      icon: icon,
      iconColor: color,
      title: meal.name,
      subtitle:
          '${meal.protein.round()}g P · ${meal.carbs.round()}g C · '
          '${meal.fats.round()}g F',
      trailing: '${_thousands(meal.calories)} kcal',
      onTap: () => Navigator.push(
        context,
        habitFlowRoute(ResultScreen(imagePath: '', existingMeal: meal)),
      ),
    );
  }

  Widget _bmiCard(BuildContext context) {
    final plan = DietPlanService.instance;
    final bmi = plan.bmi;
    final height = plan.heightCm;
    final weight = plan.weightKg;
    final shownBmi = bmi == null ? null : BmiCalculator.displayValue(bmi);
    final category = shownBmi == null
        ? null
        : BmiCalculator.categoryFor(shownBmi);
    final trend = WeightStore.instance.summary(days: 30);

    return StitchSurface.interactive(
      onTap: () async {
        if (!await SubscriptionService.instance.unlocksPro()) {
          if (!context.mounted) return;
          await Navigator.push(
            context,
            habitFlowRoute(const SubscriptionScreen()),
          );
          return;
        }
        if (!context.mounted) return;
        await Navigator.push(context, habitFlowRoute(const BmiScreen()));
        if (mounted) setState(() {});
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: LocalizedText(AppText.bmiWeightTrend,
                            style: StitchTokens.titleLg.copyWith(
                              color: StitchTokens.onSurface,
                            ),
                          ),
                        ),
                        if (!SubscriptionService.instance.isSubscribed)
                          const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: ProBadge(compact: true),
                          ),
                      ],
                    ),
                    const SizedBox(height: StitchTokens.gutterXs),
                    Text(
                      height == null || weight == null
                          ? appLabel(context, AppText.uiLabel7aa4251e2563)
                          : '${MeasurementUnits.instance.formatHeight(height)} · '
                                '${MeasurementUnits.instance.formatWeight(weight)}',
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: StitchTokens.gutterMd),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    shownBmi == null ? '—' : shownBmi.toStringAsFixed(1),
                    style: StitchTokens.numberLg.copyWith(
                      color: StitchTokens.secondary,
                    ),
                  ),
                  if (category != null)
                    Text(
                      category.label,
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.secondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (trend.points.length >= 2) ...[
            const SizedBox(height: StitchTokens.gutterMd),
            Row(
              children: [
                Expanded(
                  child: WeightTrendChart(
                    points: trend.points,
                    height: 32,
                    color: StitchTokens.secondary,
                    animate: false,
                  ),
                ),
                const SizedBox(width: StitchTokens.gutterMd),
                _trendReadout(trend),
              ],
            ),
          ],
          const SizedBox(height: StitchTokens.gutterMd),
          Row(
            children: [
              Flexible(
                child: Text(
                  bmi == null ? appLabel(context, AppText.uiLabelb15bde49eba1) : appLabel(context, AppText.uiLabel659929899c1c),
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: StitchTokens.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trendReadout(WeightSummary trend) {
    final delta = trend.deltaKg;
    final color = switch (trend.direction) {
      WeightTrend.losing => StitchTokens.success,
      WeightTrend.gaining => StitchTokens.emberOrange,
      WeightTrend.holding => StitchTokens.onSurfaceVariant,
    };
    final icon = switch (trend.direction) {
      WeightTrend.losing => Icons.trending_down_rounded,
      WeightTrend.gaining => Icons.trending_up_rounded,
      WeightTrend.holding => Icons.trending_flat_rounded,
    };
    final label = delta == null
        ? appLabel(context, AppText.uiLabel41f9d57c3c4a)
        : '${delta > 0
              ? '+'
              : delta < 0
              ? '−'
              : ''}${MeasurementUnits.instance.formatWeightDelta(delta.abs(), decimals: 1)}';
    final period = trend.spanDays > 0 ? ' · ${trend.spanDays}d' : '';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: StitchTokens.gutterXs),
        Text(
          '$label$period',
          style: StitchTokens.numberSm.copyWith(color: color),
        ),
      ],
    );
  }
}

/// The export formats thousands with a separator ("1,420 kcal"); `intl` is not
/// a dependency, so this is the same formatting in four lines.
String _thousands(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
