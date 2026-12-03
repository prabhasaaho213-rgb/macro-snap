import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme.dart';
import '../models/bmi.dart';
import '../models/diet_profile.dart';
import '../services/meal_sync_service.dart';
import '../widgets/nickname_prompt.dart' show kNicknameMaxLength;

part 'onboarding_pages.dart';
part 'onboarding_measurements.dart';

/// MacroSnap onboarding: collects user profile data before first use.
///
/// Flow: Welcome → Name → Gender → Age → Weight → Height → Goal → Activity
/// Features scroll-wheel dial pickers for age/weight/height, animated number
/// transitions, gradient glow effects, and haptic feedback on every interaction.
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
  final ValueNotifier<int> _page = ValueNotifier(0);

  // Page entrance animation
  late AnimationController _entranceAnim;
  late Animation<double> _entranceOpacity;
  late Animation<Offset> _entranceSlide;

  // User data
  String _name = '';
  Gender _gender = Gender.male;
  int _age = 25;
  double _weight = 70;
  double _height = 170;
  bool _isKg = true;
  bool _isCm = true;
  // Neutral default — see diet_plan_screen: a deficit is never pre-selected.
  Goal _goal = Goal.maintain;
  ActivityLevel _activity = ActivityLevel.moderate;
  DietPreference _diet = DietPreference.vegetarian;

  static const _totalSteps = 9;

  @override
  void initState() {
    super.initState();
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
        title: const Text('Lose Weight is not safe at this BMI'),
        content: Text(
          'Your BMI is ${BmiCalculator.displayValue(bmi).toStringAsFixed(1)}, '
          'below the healthy range (18.5–24.9). A calorie deficit can do more '
          'harm than good here, so we will keep your goal at Maintain Weight. '
          'You can change it later in Diet Plan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Go Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Use Maintain Weight'),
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_v2_done', true);
    final name = _name.isNotEmpty ? _name : _nameController.text.trim();
    if (saveName && name.isNotEmpty) {
      await prefs.setString('name', name);
      userNameNotifier.value = name;
      // Auto-save the name to the cloud too (no-op for guests).
      unawaited(MealSyncService.syncPreferences({'name': name}));
    }
  }

  Future<void> _complete() async {
    _dismissKeyboard();
    unawaited(HapticFeedback.heavyImpact());
    // The safe-goal check cannot be bypassed by jumping to the last step.
    if (_goal == Goal.loseWeight && _isUnderweight) {
      if (!await _confirmHealthyGoal()) return;
    }
    await _finish();

    final profile = DietProfile(
      weightKg: _weight,
      heightCm: _height,
      age: _age,
      gender: _gender,
      goal: _goal,
      activity: _activity,
      diet: _diet,
    );
    await DietPlanService.instance.save(profile);
    _leave();
  }

  /// Skip: no profile is written, only the fact that onboarding is done.
  Future<void> _skip() async {
    _dismissKeyboard();
    unawaited(HapticFeedback.lightImpact());
    await _finish();
    _leave();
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
      // Page 6 is the goal step: stop an underweight user from walking out of
      // it with a deficit selected.
      if (_page.value == 6 && _goal == Goal.loseWeight && _isUnderweight) {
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
      unawaited(_complete());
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
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final subText = MacroSnapTheme.textSecondary(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // Skip + progress
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: ValueListenableBuilder<int>(
                valueListenable: _page,
                builder: (_, p, _) => Row(
                  children: [
                    if (p > 0)
                      IconButton(
                        tooltip: 'Previous step',
                        onPressed: _prev,
                        icon: Icon(Icons.arrow_back_rounded, color: textColor),
                      )
                    else
                      const SizedBox(width: 48),
                    // Flexible, not Spacer-flanked: at 2x text the full
                    // "Step 1 of 9" pill used to push the row 179 px past the
                    // edge. It now takes the middle space it needs and falls
                    // back to the fraction when the system font is huge.
                    Expanded(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: MacroSnapTheme.neonGreen.withValues(
                              alpha: isDark ? 0.16 : 0.12,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            MediaQuery.textScalerOf(context).scale(1) > 1.5
                                ? '${p + 1}/$_totalSteps'
                                : 'Step ${p + 1} of $_totalSteps',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                              color: MacroSnapTheme.greenText(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _skip,
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          color: subText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Progress bar
            ValueListenableBuilder<int>(
              valueListenable: _page,
              builder: (_, p, _) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  // Animated: the bar used to jump a whole step in one frame,
                  // which made the flow feel like separate screens rather than
                  // one continuous setup.
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: (p + 1) / _totalSteps),
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      backgroundColor: isDark
                          ? Colors.white10
                          : const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation(
                        MacroSnapTheme.neonGreen,
                      ),
                      minHeight: 6,
                    ),
                  ),
                ),
              ),
            ),
            // Pages
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) {
                  _page.value = i;
                  // Leaving the name step always drops keyboard focus, so the
                  // field can never hold it while it is off screen.
                  if (i != 1) _dismissKeyboard();
                },
                itemCount: _totalSteps,
                itemBuilder: (_, i) =>
                    _buildPage(i, textColor, subText, isDark),
              ),
            ),
            // Next / Done button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: ValueListenableBuilder<int>(
                valueListenable: _page,
                builder: (_, p, _) => SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: MacroSnapTheme.neonGreen,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          p == _totalSteps - 1 ? 'GET STARTED' : 'NEXT',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          p == _totalSteps - 1
                              ? Icons.rocket_launch_rounded
                              : Icons.arrow_forward_rounded,
                          size: 19,
                        ),
                      ],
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
