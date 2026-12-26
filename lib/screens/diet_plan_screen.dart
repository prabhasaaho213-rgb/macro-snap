import '../widgets/localized_phrase.dart';
import '../services/privacy_choices.dart';
import '../widgets/localized_text.dart';
import '../widgets/localized_diet_options.dart';
import '../ui/stitch/stitch_widgets.dart';

import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/diet_plan_repository.dart';
import '../core/save_feedback.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../models/bmi.dart';
import '../models/diet_profile.dart';
import '../services/crash_reporting.dart';
import '../services/subscription_service.dart';
import '../services/measurement_units.dart';
import '../widgets/app_text_field.dart';
import 'subscription_screen.dart';

part 'diet_plan_form.dart';
part 'diet_plan_actions.dart';
part 'diet_plan_ai_cards.dart';
part 'diet_plan_summary.dart';

class DietPlanScreen extends StatefulWidget {
  const DietPlanScreen({
    super.key,
    this.editDetailsOnly = false,
    this.repository = const BackendDietPlanRepository(),
  });

  final DietPlanRepository repository;

  final bool editDetailsOnly;

  @override
  State<DietPlanScreen> createState() => _DietPlanScreenState();
}

typedef _AiPlanState = ({
  bool generating,
  Map<String, dynamic>? plan,
  String error,
});

class _DietPlanScreenState extends State<DietPlanScreen> {
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  Gender _gender = Gender.male;
  // Neutral default. "Lose weight" is the goal most people pick, but it must
  // never be pre-selected for someone whose data we know nothing about.
  Goal _goal = Goal.maintain;
  ActivityLevel _activity = ActivityLevel.sedentary;
  DietPreference _diet = DietPreference.vegetarian;
  DietProfile? _profile;
  String _avatar = '😎';
  bool _subscribed = false;
  final _ai = ValueNotifier<_AiPlanState>((
    generating: false,
    plan: null,
    error: '',
  ));
  int _aiRequest = 0;
  VoidCallback? _profileListener;

  String _weightInput(double kg) => MeasurementUnits.instance
      .weightForDisplay(kg)
      .toStringAsFixed(MeasurementUnits.instance.weightIsKg ? 1 : 2);

  String _heightInput(double cm) => MeasurementUnits.instance
      .heightForDisplay(cm)
      .toStringAsFixed(MeasurementUnits.instance.heightIsCm ? 1 : 2);

  @override
  void initState() {
    super.initState();
    // The app normally loads these stores at startup. Show the cached profile
    // on the first frame instead of waiting for a cloud or admin-claim check.
    _applyProfile();
    _subscribed = SubscriptionService.instance.isSubscribed;
    unawaited(_loadProfile());
    unawaited(_loadSubscription());
  }

  void _applyProfile() {
    final plan = DietPlanService.instance;
    final p = plan.profile;
    _profile = p;
    _avatar = p?.avatar ?? plan.avatar ?? _avatar;
    final kg = p?.weightKg ?? plan.weightKg;
    final cm = p?.heightCm ?? plan.heightCm;
    _weightCtrl.text = kg == null ? '' : _weightInput(kg);
    _heightCtrl.text = cm == null ? '' : _heightInput(cm);
    _ageCtrl.text = p?.age.toString() ?? '';
    if (p != null) {
      _gender = p.gender;
      _goal = p.goal;
      _activity = p.activity;
      _diet = p.diet;
    }
    _ai.value = (
      generating: false,
      plan: p == null ? null : plan.aiMealPlanFor(p),
      error: '',
    );
  }

  // A cloud restore may finish after the user starts editing. Never replace
  // their in-progress input with the restored snapshot.
  Object get _formSnapshot => (
    _weightCtrl.text,
    _heightCtrl.text,
    _ageCtrl.text,
    _gender,
    _goal,
    _activity,
    _diet,
    _avatar,
    _aiRequest,
  );

  String _storedSnapshot() {
    final plan = DietPlanService.instance;
    final profile = plan.profile;
    return jsonEncode([
      profile?.toJson(),
      plan.weightKg,
      plan.heightCm,
      plan.avatar,
      profile == null ? null : plan.aiMealPlanFor(profile),
    ]);
  }

  Future<void> _loadProfile() async {
    Object form = _formSnapshot;
    String stored = _storedSnapshot();
    void updateFromStore() {
      if (mounted && form == _formSnapshot) {
        final latest = _storedSnapshot();
        if (stored != latest) {
          setState(_applyProfile);
          form = _formSnapshot;
          stored = latest;
        }
      }
    }

    _profileListener = updateFromStore;
    DietPlanService.instance.addListener(updateFromStore);
    try {
      // The store publishes the local profile before the cloud restore ends.
      await DietPlanService.instance.load();
      updateFromStore();
    } finally {
      DietPlanService.instance.removeListener(updateFromStore);
      if (identical(_profileListener, updateFromStore)) _profileListener = null;
    }
  }

  Future<void> _loadSubscription() async {
    try {
      await SubscriptionService.instance.load();
      final subscribed =
          SubscriptionService.instance.isSubscribed ||
          await SubscriptionService.instance.isAdmin();
      if (mounted && subscribed != _subscribed) {
        setState(() => _subscribed = subscribed);
      }
    } catch (error, stack) {
      logError('DietPlanScreen.loadSubscription', error, stack);
    }
  }

  /// Persists whatever is typed in the form when the editor closes.
  ///
  /// The screen's only save path was the "Calculate & Save" button, so a user
  /// who changed a weight and tapped back had the edit silently dropped —
  /// Profile then re-read the old file and the change looked lost. Runs from
  /// [dispose] so the back arrow and the system back gesture both count.
  void _persistIfChanged() {
    final shownWeight = double.tryParse(_weightCtrl.text);
    final shownHeight = double.tryParse(_heightCtrl.text);
    final a = int.tryParse(_ageCtrl.text);
    if (shownWeight == null ||
        shownHeight == null ||
        a == null ||
        shownWeight <= 0 ||
        shownHeight <= 0 ||
        a <= 0) {
      return; // a half-typed form is not a profile
    }
    final units = MeasurementUnits.instance;
    final w = units.weightToKg(shownWeight);
    final h = units.heightToCm(shownHeight);
    // The same 18.5 floor _calculate() enforces with a dialog, applied
    // silently here because dispose() cannot wait on one: a deficit is never
    // saved for somebody below the healthy BMI range, whichever button they
    // used to leave the screen.
    final bmi = BmiCalculator.value(weightKg: w, heightCm: h);
    if (_goal == Goal.loseWeight &&
        bmi != null &&
        BmiCalculator.isUnderweight(bmi)) {
      _goal = Goal.maintain;
    }
    final saved = _profile;
    if (saved != null &&
        (saved.weightKg - w).abs() < 0.005 &&
        (saved.heightCm - h).abs() < 0.01 &&
        saved.age == a &&
        saved.gender == _gender &&
        saved.goal == _goal &&
        saved.activity == _activity &&
        saved.diet == _diet) {
      return; // nothing changed, so nothing to write
    }
    DietPlanService.instance.save(
      DietProfile(
        weightKg: w,
        heightCm: h,
        age: a,
        gender: _gender,
        goal: _goal,
        activity: _activity,
        diet: _diet,
        avatar: DietPlanService.instance.avatar ?? _avatar,
      ),
    );
  }

  Future<void> _changeWeightUnit(bool isKg) async {
    final units = MeasurementUnits.instance;
    final current = double.tryParse(_weightCtrl.text);
    final kg = current == null
        ? null
        : units.weightToKg(current, metric: units.weightIsKg);
    await units.setWeightIsKg(isKg);
    if (!mounted) return;
    setState(() {
      if (kg != null) {
        _weightCtrl.text = _weightInput(kg);
      }
    });
  }

  Future<void> _changeHeightUnit(bool isCm) async {
    final units = MeasurementUnits.instance;
    final current = double.tryParse(_heightCtrl.text);
    final cm = current == null
        ? null
        : units.heightToCm(current, metric: units.heightIsCm);
    await units.setHeightIsCm(isCm);
    if (!mounted) return;
    setState(() {
      if (cm != null) {
        _heightCtrl.text = _heightInput(cm);
      }
    });
  }

  @override
  void dispose() {
    final listener = _profileListener;
    if (listener != null) DietPlanService.instance.removeListener(listener);
    _persistIfChanged();
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    _ageCtrl.dispose();
    _ai.dispose();
    super.dispose();
  }

  /// One half of the Food Preference segmented toggle.
  Widget _dietOption(DietPreference d) {
    final selected = _diet == d;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          final saved = _profile;
          if (saved == null) {
            // Before the first Calculate there is no real profile: the form
            // is empty, and inventing 70 kg / 170 cm / 25 here would save a
            // person the user never described — the targets card and the BMI
            // screen would then number-crunch from it. Until Calculate has
            // stored a profile, tapping only flips the preference; the saved
            // profile follows one honest Calculate.
            _diet = d;
          } else {
            _diet = d;
            // After that, copy the SAVED profile and change only the diet:
            // no half-typed form text, no skipped underweight check, and the
            // avatar is carried over untouched.
            final profile = DietProfile(
              weightKg: saved.weightKg,
              heightCm: saved.heightCm,
              age: saved.age,
              gender: saved.gender,
              goal: saved.goal,
              activity: saved.activity,
              diet: _diet,
              avatar: saved.avatar,
            );
            DietPlanService.instance.save(profile);
            _profile = profile;
          }
          // Preferences changed, so any previously generated AI plan no
          // longer applies and must disappear from the screen.
        });
        _resetAiPlan();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: StitchTokens.cardDecoration(
          color: StitchTokens.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? StitchTokens.emberOrange
                : StitchTokens.outlineVariant,
          ),
        ),
        child: Text(
          localizedDiet(context, d),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected
                ? StitchTokens.primary
                : StitchTokens.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  void _clearForm() {
    _weightCtrl.clear();
    _heightCtrl.clear();
    _ageCtrl.clear();
    setState(() {
      _gender = Gender.male;
      _goal = Goal.maintain;
      _activity = ActivityLevel.sedentary;
      _diet = DietPreference.vegetarian;
      _profile = null;
      _avatar = '😎';
    });
    _resetAiPlan();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: LocalizedText(AppText.uiFormClearedYourSavedPlanIsUnchanged),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _resetAiPlan() {
    ++_aiRequest;
    _ai.value = (generating: false, plan: null, error: '');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSavedPlan = _profile != null && !widget.editDetailsOnly;
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      bottomNavigationBar: _profile == null || widget.editDetailsOnly
          ? null
          : ValueListenableBuilder<_AiPlanState>(
              valueListenable: _ai,
              builder: (_, ai, _) => ai.plan != null
                  ? const SizedBox.shrink()
                  : Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: StitchTokens.surfaceContainerLowest,
                        border: Border(
                          top: BorderSide(color: StitchTokens.outlineVariant),
                        ),
                      ),
                      child: SafeArea(
                        minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                        child: SizedBox(
                          height: 52,
                          child: FilledButton.icon(
                            onPressed: ai.generating
                                ? null
                                : () {
                                    unawaited(Haptics.light());
                                    _generateAiPlan();
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: StitchTokens.primaryContainer,
                              foregroundColor: StitchTokens.onPrimaryContainer,
                              disabledBackgroundColor:
                                  StitchTokens.surfaceContainerHigh,
                              disabledForegroundColor:
                                  StitchTokens.onSurfaceVariant,
                              shape: const StadiumBorder(),
                              textStyle: StitchTokens.labelLg,
                            ),
                            icon: ai.generating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome_rounded),
                            label: Text(
                              ai.generating
                                  ? 'Generating…'
                                  : _subscribed
                                  ? 'Generate AI meal plan'
                                  : 'Unlock AI meal plans',
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final header = Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  _dietHeaderControl(
                    icon: Icons.arrow_back_rounded,
                    label: appLabel(context, AppText.back),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: Text(
                      widget.editDetailsOnly
                          ? 'Personal details & goals'
                          : 'Diet plan',
                      textAlign: TextAlign.center,
                      style: StitchTokens.headlineMd.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                  ),
                  if (hasSavedPlan)
                    _planStatusBadge()
                  else
                    _dietHeaderControl(
                      icon: Icons.clear_all_rounded,
                      label: appLabel(context, AppText.uiLabel0aec613d3e51),
                      onPressed: _clearForm,
                    ),
                ],
              ),
            );
            return Column(
              children: [
                header,
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasSavedPlan) ...[
                          _buildTargetsCard(isDark),
                          const SizedBox(height: 16),
                          _buildProfileSummary(),
                          const SizedBox(height: 16),
                          _buildMealPlan(),
                          ValueListenableBuilder<_AiPlanState>(
                            valueListenable: _ai,
                            builder: (_, ai, _) =>
                                ai.plan != null ||
                                    ai.generating ||
                                    ai.error.isNotEmpty
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 16),
                                    child: _buildAiSection(isDark, ai),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ] else
                          _buildInputSection(isDark),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _dietHeaderControl({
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

  Widget _planStatusBadge() {
    final label = _subscribed ? 'PRO' : 'FREE';
    final color = _subscribed
        ? StitchTokens.success
        : StitchTokens.onSurfaceVariant;
    return Container(
      constraints: const BoxConstraints(minWidth: 40),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainerHigh,
        borderRadius: BorderRadius.all(
          Radius.circular(StitchTokens.radiusFull),
        ),
      ),
      alignment: Alignment.center,
      child: Text(label, style: StitchTokens.labelSm.copyWith(color: color)),
    );
  }

  void _updateForm(VoidCallback apply) => setState(apply);
}
