import 'package:flutter/material.dart';

import '../core/save_feedback.dart';
import '../core/theme.dart';
import '../models/bmi.dart';
import '../models/diet_profile.dart';
import '../widgets/gradient_button.dart';
import '../services/weight_store.dart';
import '../widgets/weight_trend_chart.dart';

/// BMI calculator.
///
/// Opens on the user's own numbers — weight and height come straight from the
/// diet profile, so nobody re-types what the app already knows. Adjusting
/// either value recalculates live, and the result can be written back to the
/// profile (which keeps the calorie targets in step).
class BmiScreen extends StatefulWidget {
  const BmiScreen({super.key});

  @override
  State<BmiScreen> createState() => _BmiScreenState();
}

class _BmiScreenState extends State<BmiScreen> {
  /// Fallbacks are only used when the profile has never been filled in; the
  /// screen says so instead of silently pretending these are the user's data.
  static const double _fallbackWeightKg = 70;
  static const double _fallbackHeightCm = 170;

  double _weightKg = _fallbackWeightKg;
  double _heightCm = _fallbackHeightCm;
  bool _hasMeasurements = false;
  bool _weightDirty = false;
  bool _heightDirty = false;
  bool get _hasEdits => _weightDirty || _heightDirty;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // The trend card reads the history, and this screen writes to it.
    WeightStore.instance.addListener(_onWeightChanged);
    // Start from the profile the app already loaded during startup instead of
    // from the 70 kg / 170 cm sample numbers. Opening on the sample body and
    // swapping to the real one a frame later made the gauge swing from 24.2 to
    // the user's own score — the "glitch" every visit showed.
    final plan = DietPlanService.instance;
    _weightKg =
        plan.weightKg ?? WeightStore.instance.latestKg ?? _fallbackWeightKg;
    _heightCm = plan.heightCm ?? _fallbackHeightCm;
    _hasMeasurements =
        plan.heightCm != null &&
        (plan.weightKg != null || WeightStore.instance.latestKg != null);
    // The profile can land after this screen opens (it is read from the cloud
    // on a fresh install), and a weight saved here is also written elsewhere.
    DietPlanService.instance.addListener(_onProfileChanged);
    _loadProfile();
  }

  @override
  void dispose() {
    WeightStore.instance.removeListener(_onWeightChanged);
    DietPlanService.instance.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onWeightChanged() {
    if (mounted && !_hasEdits) _onProfileChanged();
  }

  void _onProfileChanged() {
    if (!mounted || _hasEdits) return;
    final plan = DietPlanService.instance;
    setState(() {
      _hasMeasurements =
          plan.heightCm != null &&
          (plan.weightKg != null || WeightStore.instance.latestKg != null);
      _weightKg =
          plan.weightKg ?? WeightStore.instance.latestKg ?? _fallbackWeightKg;
      _heightCm = plan.heightCm ?? _fallbackHeightCm;
    });
  }

  Future<void> _loadProfile() async {
    await DietPlanService.instance.load();
    final profile = DietPlanService.instance.profile;
    await WeightStore.instance.load();
    // Seed today's/first point from the profile so the very first visit to the
    // calculator already has a line to draw, rather than an empty chart.
    //
    // awardBadge: false — opening the calculator is not a weigh-in. This used
    // to hand out "First Weigh-In" to anyone who tapped the BMI card, which is
    // the opposite of "earned by logging": nothing was measured or entered.
    if (profile != null && WeightStore.instance.entries.isEmpty) {
      await WeightStore.instance.record(profile.weightKg, awardBadge: false);
    }
    _onProfileChanged();
  }

  double? get _bmi =>
      BmiCalculator.value(weightKg: _weightKg, heightCm: _heightCm);

  DietProfile? get _profile => DietPlanService.instance.profile;

  Future<void> _edit({required bool weight}) async {
    if (_saving) return;
    final value = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MetricDialog(
        isWeight: weight,
        initial: weight ? _weightKg : _heightCm,
      ),
    );
    // showDialog awaits the dialog's dismissal; the user can leave the screen
    // while it is open, and setState on a disposed State throws.
    if (!mounted || value == null) return;
    _setMeasurement(weight: weight, value: value);
    await _saveToProfile();
  }

  void _setMeasurement({required bool weight, required double value}) {
    if (_saving) return;
    setState(() {
      if (weight) {
        _weightKg = value;
        _weightDirty = true;
      } else {
        _heightCm = value;
        _heightDirty = true;
      }
    });
  }

  Future<void> _saveToProfile() async {
    if (!_hasEdits || _saving) return;
    setState(() => _saving = true);
    final plan = DietPlanService.instance;
    final weightChanged = _weightDirty && plan.weightKg != _weightKg;
    final ok = await plan.saveMeasurement(
      weightKg: _weightDirty ? _weightKg : null,
      heightCm: _heightDirty ? _heightCm : null,
    );
    if (ok && weightChanged) await WeightStore.instance.record(_weightKg);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) {
        _weightDirty = false;
        _heightDirty = false;
      }
    });
    if (!ok) {
      showSaveFailed(context);
      return;
    }
    _onProfileChanged();
    showSaved(context, message: 'Measurements saved');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Round once, then use that same number for both the label and the
    // printed score — 24.97 must read "25.0 · Overweight", not "25.0 · Normal".
    final raw = _bmi;
    final bmi = raw == null ? null : BmiCalculator.displayValue(raw);
    final category = bmi == null ? null : BmiCalculator.categoryFor(bmi);
    final background = isDark
        ? MacroSnapTheme.surfaceDark
        : MacroSnapTheme.surfaceLight;

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(title: const Text('BMI calculator')),
      bottomNavigationBar: !_hasEdits
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: GradientButton(
                label: 'Save weigh-in',
                icon: Icons.check_rounded,
                onPressed: _saveToProfile,
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          _buildCalculatorCard(context, isDark, bmi, category),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _measurementCard(context, weight: true)),
              const SizedBox(width: 12),
              Expanded(child: _measurementCard(context, weight: false)),
            ],
          ),
          if (WeightStore.instance.entries.length >= 2) ...[
            const SizedBox(height: 16),
            _buildTrendCard(context, isDark),
          ],
          if (_profile != null) ...[
            const SizedBox(height: 16),
            _buildNumbersCard(context, isDark),
          ],
          const SizedBox(height: 16),
          _buildLegend(context, isDark, category),
        ],
      ),
    );
  }

  Widget _buildCalculatorCard(
    BuildContext context,
    bool isDark,
    double? bmi,
    BmiCategory? category,
  ) {
    final theme = Theme.of(context);
    const bandLabels = ['Under', 'Normal', 'Over', 'Obese'];
    const bandStarts = [
      BmiCategory.underweight,
      BmiCategory.normal,
      BmiCategory.overweight,
      BmiCategory.obeseI,
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? MacroSnapTheme.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Body mass index', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                bmi?.toStringAsFixed(1) ?? '—',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (category != null)
                Chip(
                  label: Text(category.label),
                  labelStyle: TextStyle(
                    color: MacroSnapTheme.accentText(context, category.color),
                  ),
                  backgroundColor: category.color.withValues(alpha: 0.14),
                  side: BorderSide.none,
                ),
            ],
          ),
          Text('Healthy range: ${BmiCategory.normal.rangeLabel}'),
          const SizedBox(height: 16),
          Row(
            children: [
              for (var index = 0; index < bandStarts.length; index++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(
                      children: [
                        Container(
                          height: 6,
                          decoration: BoxDecoration(
                            color: bandStarts[index].color,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          bandLabels[index],
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (!_hasMeasurements) ...[
            const SizedBox(height: 12),
            const Text(
              'Enter your weight and height to replace any sample values.',
            ),
          ],
        ],
      ),
    );
  }

  Widget _measurementCard(BuildContext context, {required bool weight}) {
    final theme = Theme.of(context);
    final label = weight ? 'Weight' : 'Height';
    final value = weight ? _weightKg : _heightCm;
    final min = weight ? 20.0 : 80.0;
    final max = weight ? 300.0 : 250.0;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            TextButton(
              onPressed: _saving ? null : () => _edit(weight: weight),
              child: Text(
                '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)} ${weight ? 'kg' : 'cm'}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                for (final delta in [-1, 1])
                  IconButton(
                    tooltip: delta < 0 ? 'Decrease $label' : 'Increase $label',
                    onPressed:
                        _saving || (delta < 0 ? value <= min : value >= max)
                        ? null
                        : () => _setMeasurement(
                            weight: weight,
                            value: (value + delta).clamp(min, max),
                          ),
                    icon: Icon(delta < 0 ? Icons.remove : Icons.add),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegend(BuildContext context, bool isDark, BmiCategory? current) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? MacroSnapTheme.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MacroSnapTheme.borderSubtle(context)),
      ),
      child: Column(
        children: [
          for (final category in BmiCategory.values)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              decoration: BoxDecoration(
                // The user's own band is the only highlighted row — scanning
                // the legend should answer "where am I" in one glance.
                color: category == current
                    ? category.color.withValues(alpha: 0.13)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: category.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      category.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: category == current
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: MacroSnapTheme.accentText(
                          context,
                          category == current
                              ? category.color
                              : (isDark
                                    ? Colors.white70
                                    : const Color(0xFF4A4A4A)),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    category.rangeLabel,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: MacroSnapTheme.accentText(
                        context,
                        category == current
                            ? category.color
                            : MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The history section: the last 30 days as a line, what changed over it,
  /// and the low/high of the window. Only appears once there are two or more
  /// points — a single reading has no direction to show.
  Widget _buildTrendCard(BuildContext context, bool isDark) {
    final summary = WeightStore.instance.summary(days: 30);
    final points = summary.points;
    if (points.length < 2) return const SizedBox.shrink();

    var low = points.first.kg;
    var high = points.first.kg;
    for (final p in points) {
      if (p.kg < low) low = p.kg;
      if (p.kg > high) high = p.kg;
    }

    final delta = summary.deltaKg;
    final direction = summary.direction;
    final color = switch (direction) {
      WeightTrend.losing => MacroSnapTheme.successGreen,
      WeightTrend.gaining => MacroSnapTheme.neonOrange,
      WeightTrend.holding => MacroSnapTheme.textSecondary(context),
    };
    final icon = switch (direction) {
      WeightTrend.losing => Icons.trending_down_rounded,
      WeightTrend.gaining => Icons.trending_up_rounded,
      WeightTrend.holding => Icons.trending_flat_rounded,
    };
    final absolute = (delta ?? 0).abs().toStringAsFixed(1);
    final sentence = delta == null
        ? 'Keep logging — two readings make a line.'
        : switch (direction) {
            WeightTrend.losing =>
              'Down $absolute kg in ${summary.spanDays} days',
            WeightTrend.gaining =>
              'Up $absolute kg in ${summary.spanDays} days',
            WeightTrend.holding =>
              'Holding steady over ${summary.spanDays} days',
          };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: isDark ? MacroSnapTheme.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MacroSnapTheme.borderSubtle(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your trend',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
              ),
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                delta == null
                    ? ''
                    : '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: MacroSnapTheme.accentText(context, color),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            sentence,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MacroSnapTheme.accentText(context, color),
            ),
          ),
          const SizedBox(height: 12),
          WeightTrendChart(
            points: points,
            height: 120,
            color: MacroSnapTheme.neonCyan,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _trendStat(context, 'Low', '${low.toStringAsFixed(1)} kg'),
              const SizedBox(width: 18),
              _trendStat(context, 'High', '${high.toStringAsFixed(1)} kg'),
              const SizedBox(width: 18),
              _trendStat(
                context,
                'Now',
                '${points.last.kg.toStringAsFixed(1)} kg',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _trendStat(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: MacroSnapTheme.textTertiary(context),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.white
                : const Color(0xFF1A1A1A),
          ),
        ),
      ],
    );
  }

  /// BMR / TDEE / calorie target, recomputed with the weight currently on
  /// screen — so "what does this weight imply for my plan" is answered without
  /// leaving the calculator.
  Widget _buildNumbersCard(BuildContext context, bool isDark) {
    final profile = _profile!;
    final current = DietProfile(
      weightKg: _weightKg,
      heightCm: _heightCm,
      age: profile.age,
      gender: profile.gender,
      goal: profile.goal,
      activity: profile.activity,
      diet: profile.diet,
      avatar: profile.avatar,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        color: isDark ? MacroSnapTheme.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MacroSnapTheme.borderSubtle(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your numbers',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 10),
          _numberRow(
            context,
            'BMR',
            '${current.bmr.round()} kcal',
            'burned at complete rest',
          ),
          _numberRow(
            context,
            'TDEE',
            '${current.tdee.round()} kcal',
            'with your activity level',
          ),
          _numberRow(
            context,
            'Daily target',
            '${current.targetCalories} kcal',
            'for your ${current.goal.name.replaceAll('Weight', ' weight').replaceAll('Muscle', ' muscle')} goal',
            highlight: true,
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _numberRow(
    BuildContext context,
    String label,
    String value,
    String hint, {
    bool highlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                    color: MacroSnapTheme.accentText(
                      context,
                      highlight
                          ? MacroSnapTheme.neonOrange
                          : MacroSnapTheme.textSecondary(context),
                    ),
                  ),
                ),
                Text(
                  hint,
                  style: TextStyle(
                    fontSize: 11,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: MacroSnapTheme.accentText(
                context,
                highlight
                    ? MacroSnapTheme.neonOrange
                    : (Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : const Color(0xFF1A1A1A)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Owns its own [TextEditingController] so the controller outlives the
/// dialog's exit animation — disposing it as soon as `showDialog` returns
/// leaves the closing TextField rebuilding with a dead controller.
class _MetricDialog extends StatefulWidget {
  const _MetricDialog({required this.isWeight, required this.initial});

  final bool isWeight;
  final double initial;

  @override
  State<_MetricDialog> createState() => _MetricDialogState();
}

class _MetricDialogState extends State<_MetricDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.isWeight
        ? widget.initial.toStringAsFixed(1)
        : widget.initial.toStringAsFixed(0),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim());
    final min = widget.isWeight ? 20.0 : 80.0;
    final max = widget.isWeight ? 300.0 : 250.0;
    if (parsed == null || parsed < min || parsed > max) {
      setState(() {
        _error = widget.isWeight
            ? 'Enter a weight between 20 and 300 kg'
            : 'Enter a height between 80 and 250 cm';
      });
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final isWeight = widget.isWeight;
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isWeight ? 'Log weight' : 'Set height',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (isWeight) const Text('Today'),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final delta in [-1, 1]) ...[
                    if (delta > 0) const SizedBox(width: 12),
                    IconButton.filledTonal(
                      tooltip:
                          '${delta < 0 ? 'Decrease' : 'Increase'} ${isWeight ? 'weight' : 'height'}',
                      onPressed: () {
                        final value = double.tryParse(_controller.text.trim());
                        if (value == null) return;
                        final adjusted = (value + delta * (isWeight ? 0.1 : 1))
                            .clamp(
                              isWeight ? 20.0 : 80.0,
                              isWeight ? 300.0 : 250.0,
                            );
                        setState(() {
                          _controller.text = adjusted.toStringAsFixed(
                            isWeight ? 1 : 0,
                          );
                          _error = null;
                        });
                      },
                      icon: Icon(delta < 0 ? Icons.remove : Icons.add),
                    ),
                    if (delta < 0) const SizedBox(width: 12),
                    if (delta < 0)
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            suffixText: isWeight ? 'kg' : 'cm',
                            errorText: _error,
                          ),
                          onSubmitted: (_) => _submit(),
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primaryContainer,
                    foregroundColor: colors.onPrimaryContainer,
                  ),
                  onPressed: _submit,
                  child: Text(isWeight ? 'Save weigh-in' : 'Save height'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
