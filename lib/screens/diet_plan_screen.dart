import '../ui/stitch/stitch_widgets.dart';

import 'dart:async';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/auth_http.dart';
import '../core/save_feedback.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../models/bmi.dart';
import '../models/diet_profile.dart';
import '../services/crash_reporting.dart';
import '../services/gemini_service.dart';
import '../services/subscription_service.dart';
import '../services/measurement_units.dart';
import '../widgets/app_text_field.dart';
import 'subscription_screen.dart';

part 'diet_plan_form.dart';
part 'diet_plan_ai_cards.dart';
part 'diet_plan_summary.dart';

class DietPlanScreen extends StatefulWidget {
  const DietPlanScreen({super.key, this.editDetailsOnly = false});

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

  String _weightInput(double kg) => MeasurementUnits.instance
      .weightForDisplay(kg)
      .toStringAsFixed(MeasurementUnits.instance.weightIsKg ? 1 : 2);

  String _heightInput(double cm) => MeasurementUnits.instance
      .heightForDisplay(cm)
      .toStringAsFixed(MeasurementUnits.instance.heightIsCm ? 1 : 2);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    await DietPlanService.instance.load();
    final p = DietPlanService.instance.profile;
    await SubscriptionService.instance.load();
    // The admin's lifetime grant: the claim check is cached per process, so
    // this stays cheap while keeping the label truthful on a cold start.
    final subscribed =
        SubscriptionService.instance.isSubscribed ||
        await SubscriptionService.instance.isAdmin();
    if (mounted) {
      setState(() => _subscribed = subscribed);
      final plan = DietPlanService.instance;
      if (p == null) {
        _avatar = plan.avatar ?? _avatar;
        if (_weightCtrl.text.isEmpty) {
          final kg = plan.weightKg;
          _weightCtrl.text = kg == null ? '' : _weightInput(kg);
        }
        if (_heightCtrl.text.isEmpty) {
          final cm = plan.heightCm;
          _heightCtrl.text = cm == null ? '' : _heightInput(cm);
        }
      }
      if (p != null) {
        setState(() {
          _profile = p;
          _avatar = p.avatar;
          _weightCtrl.text = _weightInput(p.weightKg);
          _heightCtrl.text = _heightInput(p.heightCm);
          _ageCtrl.text = p.age.toString();
          _gender = p.gender;
          _goal = p.goal;
          _activity = p.activity;
          _diet = p.diet;
        });
        _ai.value = (generating: false, plan: plan.aiMealPlanFor(p), error: '');
      }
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
        decoration: BoxDecoration(
          color: StitchTokens.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? StitchTokens.emberOrange
                : StitchTokens.outlineVariant,
          ),
        ),
        child: Text(
          d == DietPreference.nonVegetarian
              ? 'Non-veg'
              : DietPlanService.dietLabel(d),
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

  Future<void> _calculate() async {
    final shownWeight = double.tryParse(_weightCtrl.text);
    final shownHeight = double.tryParse(_heightCtrl.text);
    final a = int.tryParse(_ageCtrl.text);
    if (shownWeight == null ||
        shownHeight == null ||
        a == null ||
        shownWeight <= 0 ||
        shownHeight <= 0 ||
        a <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Enter valid weight, height & age'),
          backgroundColor: MacroSnapTheme.macroProtein,
        ),
      );
      return;
    }
    final units = MeasurementUnits.instance;
    final w = units.weightToKg(shownWeight);
    final h = units.heightToCm(shownHeight);

    // A deficit is not a safe plan below the healthy BMI range. The BMI screen
    // already tells an underweight user to eat a small surplus; handing them a
    // weight-loss target on the next screen contradicted that advice.
    if (_goal == Goal.loseWeight) {
      final bmi = BmiCalculator.value(weightKg: w, heightCm: h);
      if (bmi != null && BmiCalculator.isUnderweight(bmi)) {
        final switchToMaintain = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Weight loss is not safe at this weight'),
            content: Text(
              'Your BMI is ${BmiCalculator.displayValue(bmi).toStringAsFixed(1)}, '
              'below the healthy range (18.5–24.9). A calorie deficit can do more '
              'harm than good here — MacroSnap will use Maintain instead. If you '
              'want to lose weight at this size, please talk to a doctor first.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Use Maintain'),
              ),
            ],
          ),
        );
        if (switchToMaintain != true) return;
        if (!mounted) return;
        setState(() => _goal = Goal.maintain);
      }
    }

    final profile = DietProfile(
      weightKg: w,
      heightCm: h,
      age: a,
      gender: _gender,
      goal: _goal,
      activity: _activity,
      diet: _diet,
      avatar: DietPlanService.instance.avatar ?? _avatar,
    );
    unawaited(HapticFeedback.heavyImpact());
    // Await the write so the confirmation is truthful: this used to fire and
    // forget, so "Calculate & Save" showed nothing at all and a failed write
    // was indistinguishable from a saved plan.
    final saved = await DietPlanService.instance.save(profile);
    if (!mounted) return;
    setState(() => _profile = profile);
    _resetAiPlan();
    if (saved) {
      showSaved(context, message: 'Diet plan saved');
    } else {
      showSaveFailed(context);
    }
  }

  Future<void> _generateAiPlan() async {
    final profile = _profile;
    if (profile == null || _ai.value.generating) return;
    final diet = _diet;
    final request = ++_aiRequest;
    _ai.value = (generating: true, plan: null, error: '');
    bool current() => mounted && request == _aiRequest;
    try {
      final unlocked = await SubscriptionService.instance.unlocksPro();
      if (!mounted || request != _aiRequest) return;
      if (!unlocked) {
        _ai.value = (generating: false, plan: null, error: '');
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
        );
        return;
      }
      final resp = await AuthHttp.post(
        Uri.parse('${GeminiService.serverUrl}/generate-diet-plan'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'weight': profile.weightKg,
          'height': profile.heightCm,
          'age': profile.age,
          'gender': profile.gender.name,
          'goal': profile.goal.name,
          'activity': profile.activity.name,
          // The generated plan has to respect the food preference too. Read
          // the toggle, not a saved field, so the request can never disagree
          // with what the screen shows.
          'diet': diet.name,
        }),
        // Plan generation is a model call on the server: it is slow, and a
        // hung request used to sit on the spinner forever.
      ).timeout(const Duration(seconds: 45));

      // Status first, body second: a gateway 502/504 answers with HTML, and
      // decoding before checking turned "the server is down" into raw
      // FormatException text on screen.
      if (!current()) return;
      final data = _jsonBody(resp.body);
      if (resp.statusCode != 200) {
        // A non-2xx body carries `message` (human-readable, e.g. the 429
        // rate-limit text) and, failing that, `error` (a machine code). Prefer
        // the message so the user never reads a bare `pro_required`.
        final serverMessage = (data?['message'] ?? data?['error'])?.toString();
        if (data?['error'] == 'pro_required') {
          // The server says this account is not Pro. That happens when the local
          // flag is stale — a free plan that expired since this screen loaded —
          // so update the button and send them to the plans.
          if (!mounted || request != _aiRequest) return;
          setState(() => _subscribed = false);
          _ai.value = (
            generating: false,
            plan: null,
            error:
                serverMessage ??
                'The AI meal plan is a Pro feature. Upgrade to build your plan.',
          );
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
          );
          return;
        }
        if (resp.statusCode == 429) {
          throw Exception(
            serverMessage ??
                'Too many plan requests. Wait a minute and try again.',
          );
        }
        if (resp.statusCode >= 500) {
          throw Exception(
            'The plan service is down right now. Try again in a few minutes.',
          );
        }
        throw Exception(serverMessage ?? 'Failed to generate');
      }
      if (data == null) {
        throw Exception('The server sent an unexpected response. Try again.');
      }
      final saved = await DietPlanService.instance.saveAiMealPlan(
        data,
        profile: profile,
      );
      if (!current()) return;
      if (!saved) {
        logError(
          'DietPlanScreen.saveGeneratedPlan',
          StateError('The generated plan could not be saved locally'),
          StackTrace.current,
        );
      }
      _ai.value = (generating: false, plan: data, error: '');
    } on TimeoutException {
      if (current()) {
        _ai.value = (
          generating: false,
          plan: null,
          error: 'The plan took too long. Check your connection and retry.',
        );
      }
    } catch (e, st) {
      logError('DietPlanScreen._generateAiPlan', e, st);
      if (current()) {
        _ai.value = (
          generating: false,
          plan: null,
          error: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  /// The response body as a JSON object, or null when it is not one.
  ///
  /// Error responses are not always JSON — a gateway 502/504 sends an HTML
  /// page — and `jsonDecode(...) as Map` there put a FormatException's text in
  /// front of the user.
  static Map<String, dynamic>? _jsonBody(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Empties the editor WITHOUT touching the saved profile.
  ///
  /// This used to save a fabricated 70 kg / 170 cm / 25-year-old male profile
  /// over the real one, from an unlabelled icon a few pixels from the back
  /// button — one mis-tap permanently lost the numbers onboarding collected.
  /// Clearing the form is all this action can honestly do; the stored plan is
  /// only replaced by a real [_calculate] with real numbers.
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
        content: Text('Form cleared — your saved plan is unchanged'),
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
                    label: 'Back',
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
                      label: 'Clear form',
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
