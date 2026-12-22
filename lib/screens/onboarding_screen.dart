import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme.dart';
import '../core/local_preference_write.dart';
import '../core/save_feedback.dart';
import '../models/bmi.dart';
import '../models/diet_profile.dart';
import '../services/crash_reporting.dart';
import '../services/meal_sync_service.dart';
import '../services/onboarding_recovery_store.dart';
import '../services/measurement_units.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../widgets/snap_avatar.dart';

part 'onboarding_pages.dart';
part 'onboarding_activity_pages.dart';
part 'onboarding_measurements.dart';

/// Three onboarding steps for identity, body metrics, and nutrition preferences.
class OnboardingScreen extends StatefulWidget {
  final Widget nextScreen;

  const OnboardingScreen({super.key, required this.nextScreen});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  // Focus node for the name field, held explicitly so the keyboard can be
  // dismissed the moment the user leaves this step (see _dismissKeyboard).
  final _nameFocus = FocusNode();
  final _avatarSectionKey = GlobalKey();
  final ValueNotifier<int> _page = ValueNotifier(0);

  // Page entrance animation
  late AnimationController _entranceAnim;
  late Animation<double> _entranceOpacity;
  late Animation<Offset> _entranceSlide;

  // User data
  Gender _gender = Gender.male;
  int _age = 25;
  double _weight = 70;
  double _height = 170;
  bool _isKg = true;
  bool _isCm = true;
  bool _isFinishing = false;
  String _selectedAvatar = SnapAvatars.encode(SnapAvatars.all.first.id);
  bool _avatarChanged = false;
  // Neutral default — see diet_plan_screen: a deficit is never pre-selected.
  Goal _goal = Goal.maintain;
  ActivityLevel _activity = ActivityLevel.moderate;
  DietPreference _diet = DietPreference.vegetarian;

  static const _totalSteps = 3;

  @override
  void initState() {
    super.initState();
    _selectedAvatar = DietPlanService.instance.avatar ?? _selectedAvatar;
    _isKg = MeasurementUnits.instance.weightIsKg;
    _isCm = MeasurementUnits.instance.heightIsCm;
    _entranceAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _entranceOpacity = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _entranceAnim, curve: Curves.easeOut));
    _entranceSlide =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
          CurvedAnimation(parent: _entranceAnim, curve: Curves.easeOutCubic),
        );
    _entranceAnim.forward();
  }

  @override
  void dispose() {
    _entranceAnim.dispose();
    _pageController.dispose();
    _nameController.dispose();
    _nameFocus.dispose();
    _page.dispose();
    super.dispose();
  }

  /// Closes the soft keyboard.
  ///
  /// Tapping NEXT / BACK (or Skip) is NOT a focus change in Flutter — the
  /// name field keeps focus and the keyboard stays up over every step that
  /// follows, which is why it seemed to "stick" after entering a name.
  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// BMI from the dials as they currently stand.
  /// [_weight] is always kilograms and [_height] always centimetres; the
  /// dials convert only what they SHOW. Mixing stored and shown units is what
  /// made a one-tap switch to lbs read 70 kg as 31.8 kg.
  double? get _bmi => BmiCalculator.value(weightKg: _weight, heightCm: _height);

  bool get _isUnderweight {
    final bmi = _bmi;
    // Compare the ROUNDED number the dialog prints: 18.47 shows as "18.5" and
    // the old raw compare then said "Your BMI is 18.5, below the healthy range
    // (18.5–24.9)" — a sentence that contradicts itself.
    return bmi != null && BmiCalculator.isUnderweight(bmi);
  }

  /// Blocks a "Lose Weight" goal when the measurements entered put the user
  /// below the healthy BMI range.
  ///
  /// The diet plan already refuses to save a deficit for an underweight user,
  /// but onboarding could still hand them one-step-earlier: they left this
  /// screen with `loseWeight` stored and no explanation. Returns true when the
  /// goal has been switched to Maintain and onboarding may continue.
  Future<bool> _confirmHealthyGoal() async {
    final bmi = _bmi;
    if (bmi == null) return true;
    final keep = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const LocalizedText(AppText.uiLoseWeightIsNotSafeAtThis40f43b),
        content: Text(
          'Your BMI is ${BmiCalculator.displayValue(bmi).toStringAsFixed(1)}, '
          'below the healthy range (18.5–24.9). A calorie deficit can do more '
          'harm than good here, so we will keep your goal at Maintain Weight. '
          'You can change it later in Diet Plan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const LocalizedText(AppText.uiGoBackb8d99d),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const LocalizedText(AppText.uiUseMaintainWeight5a1e51),
          ),
        ],
      ),
    );
    // The dialog awaited; this screen may already be gone.
    if (!mounted || keep != true) return false;
    setState(() => _goal = Goal.maintain);
    return true;
  }

  /// Finishes onboarding without inventing a profile.
  ///
  /// Skip used to run the full [_complete], which SAVED the dial defaults
  /// (25 years, 70 kg, 170 cm, maintain, vegetarian) as if the user had entered
  /// them: Home then showed "personalized" targets nobody chose, and Diet Plan
  /// could not tell a real profile from a default. Now Skip stores only the
  /// name they actually typed and leaves the profile empty — Diet Plan's own
  /// form is where the numbers get asked for.
  Future<void> _finish({bool saveName = true}) async {
    final prefs = await SharedPreferences.getInstance().timeout(
      const Duration(seconds: 4),
    );
    final name = _nameController.text.trim();
    if (saveName && name.isNotEmpty) {
      await writeLocalPreference('name', () => prefs.setString('name', name));
      userNameNotifier.value = name;
    }
    // Mark completion only after every requested local value was saved.
    await writeLocalPreference(
      'onboarding completion',
      () => prefs.setBool('onboarding_v2_done', true),
    );
    if (saveName && name.isNotEmpty) {
      unawaited(MealSyncService.syncPreferences({'name': name}));
    }
  }

  /// The legacy preference backend can reject writes even after it has
  /// updated its in-memory cache. Save the whole setup to the independent
  /// recovery store before allowing navigation in that case.
  Future<bool> _recoverSetup(Map<String, dynamic> profile) async {
    final suffix = await OnboardingRecoveryStore.currentSuffix();
    final name = _nameController.text.trim();
    final saved = await OnboardingRecoveryStore.save(
      suffix: suffix,
      profile: profile,
      name: name,
    );
    if (!saved) return false;
    DietPlanService.instance.applyRecoveredSetup(suffix, profile);
    if (name.isNotEmpty) userNameNotifier.value = name;
    return true;
  }

  Future<void> _complete() async {
    if (_isFinishing) return;
    _dismissKeyboard();
    unawaited(HapticFeedback.heavyImpact());
    setState(() => _isFinishing = true);
    var leave = true;
    var saveStage = 'profile';
    DietProfile? profile;
    try {
      // The safe-goal check cannot be bypassed by jumping to the last step.
      if (_goal == Goal.loseWeight && _isUnderweight) {
        if (!await _confirmHealthyGoal()) {
          leave = false;
          return;
        }
      }

      profile = DietProfile(
        weightKg: _weight,
        heightCm: _height,
        age: _age,
        gender: _gender,
        goal: _goal,
        activity: _activity,
        diet: _diet,
        avatar: _selectedAvatar,
      );
      final profileSaved = await DietPlanService.instance.save(profile);
      if (!profileSaved) {
        throw StateError('Onboarding profile could not be saved');
      }
      saveStage = 'completion flag';
      await _finish();
    } catch (error, stack) {
      // Keep the entered values on screen so the person can retry. Leaving
      // here used to discard the only copy of the profile after a failed save
      // and send the user straight to login with setup still incomplete.
      logError('OnboardingScreen.complete ($saveStage)', error, stack);
      leave = profile != null && await _recoverSetup(profile.toJson());
      if (!leave && mounted) {
        showSaveFailed(
          context,
          message: 'Your details are still here. Tap Continue to retry saving.',
        );
      }
    } finally {
      if (mounted) {
        if (leave) {
          _leave();
        } else {
          setState(() => _isFinishing = false);
        }
      }
    }
  }

  /// Skip: no profile is written, only the fact that onboarding is done.
  Future<void> _skip() async {
    if (_isFinishing) return;
    _dismissKeyboard();
    unawaited(HapticFeedback.lightImpact());
    setState(() => _isFinishing = true);
    var saved = false;
    try {
      if (_avatarChanged &&
          !await DietPlanService.instance.saveAvatar(_selectedAvatar)) {
        throw StateError('Could not save the selected avatar');
      }
      await _finish();
      saved = true;
    } catch (error, stack) {
      logError('OnboardingScreen.skip', error, stack);
      saved = await _recoverSetup({
        if (_avatarChanged) 'avatar': _selectedAvatar,
      });
      if (!saved && mounted) {
        showSaveFailed(
          context,
          message: 'Setup could not be saved. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        if (saved) {
          _leave();
        } else {
          setState(() => _isFinishing = false);
        }
      }
    }
  }

  void _leave() {
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => widget.nextScreen));
  }

  Future<void> _next() async {
    _dismissKeyboard();
    unawaited(HapticFeedback.lightImpact());
    if (_page.value < _totalSteps - 1) {
      // The second page is the goal step: stop an underweight user from walking out of
      // it with a deficit selected.
      if (_page.value == 1 && _goal == Goal.loseWeight && _isUnderweight) {
        if (!await _confirmHealthyGoal()) return;
      }
      // Reset entrance animation for next page
      _entranceAnim.reset();
      _entranceAnim.forward();
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    } else {
      await _complete();
    }
  }

  void _prev() {
    _dismissKeyboard();
    HapticFeedback.lightImpact();
    if (_page.value > 0) {
      _entranceAnim.reset();
      _entranceAnim.forward();
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark
        ? MacroSnapTheme.surfaceDark
        : MacroSnapTheme.surfaceLight;
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: ValueListenableBuilder<int>(
                valueListenable: _page,
                builder: (_, page, _) => Column(
                  children: [
                    Row(
                      children: [
                        if (page > 0)
                          StitchIconButton(
                            icon: Icons.arrow_back_rounded,
                            label: appLabel(
                              context,
                              AppText.uiLabel318c1da8d9da,
                            ),
                            onTap: _prev,
                          )
                        else
                          Expanded(
                            child: LocalizedPhrase(
                              AppPhrase.uiPhraseeb0fea7e437e,
                              [(page + 1).toString(), _totalSteps.toString()],
                              style: StitchTokens.numberSm.copyWith(
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (page > 0)
                          Expanded(
                            child: Center(
                              child: LocalizedPhrase(
                                AppPhrase.uiPhraseeb0fea7e437e,
                                [(page + 1).toString(), _totalSteps.toString()],
                                textAlign: TextAlign.center,
                                style: StitchTokens.numberSm.copyWith(
                                  color: StitchTokens.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        TextButton(
                          onPressed: _isFinishing ? null : _skip,
                          style: TextButton.styleFrom(
                            foregroundColor: StitchTokens.onSurfaceVariant,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(48, 48),
                          ),
                          child: _isFinishing
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const LocalizedText(
                                  AppText.skip,
                                  style: StitchTokens.labelLg,
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: StitchTokens.gutterMd),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (page + 1) / _totalSteps,
                        backgroundColor: StitchTokens.surfaceContainerHigh,
                        color: StitchTokens.emberOrange,
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Pages
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) {
                  setState(() => _page.value = i);
                  // Leaving the name step always drops keyboard focus, so the
                  // field can never hold it while it is off screen.
                  if (i != 0) _dismissKeyboard();
                },
                itemCount: _totalSteps,
                itemBuilder: (_, i) => _buildPage(i),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: ValueListenableBuilder<int>(
                valueListenable: _page,
                builder: (_, page, _) => SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isFinishing ? null : _next,
                    iconAlignment: page == 2
                        ? IconAlignment.start
                        : IconAlignment.end,
                    style: FilledButton.styleFrom(
                      backgroundColor: StitchTokens.primaryContainer,
                      foregroundColor: StitchTokens.onPrimaryContainer,
                      shape: const StadiumBorder(),
                      minimumSize: const Size(48, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    icon: Icon(
                      page == 2
                          ? Icons.check_circle_rounded
                          : Icons.arrow_forward_rounded,
                      size: 18,
                    ),
                    label: _isFinishing
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: StitchTokens.gutterSm),
                              LocalizedText(
                                AppText.uiSavingSetup0e97f9,
                                style: StitchTokens.labelLg,
                              ),
                            ],
                          )
                        : Text(
                            switch (page) {
                              1 => 'Build my plan',
                              2 => 'Start tracking',
                              _ => 'Continue',
                            },
                            style: StitchTokens.labelLg,
                            textAlign: TextAlign.center,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _editDraft(VoidCallback apply) => setState(apply);
}
