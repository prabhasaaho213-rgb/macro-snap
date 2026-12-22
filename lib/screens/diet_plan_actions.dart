part of 'diet_plan_screen.dart';

extension _DietPlanActions on _DietPlanScreenState {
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
          content: const LocalizedText(AppText.uiEnterValidWeightHeightAge),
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
              side: StitchTokens.popupBorder,
              borderRadius: BorderRadius.circular(24),
            ),
            title: const LocalizedText(AppText.uiWeightLossIsNotSafeAtThisWeight),
            content: Text(
              'Your BMI is ${BmiCalculator.displayValue(bmi).toStringAsFixed(1)}, '
              'below the healthy range (18.5–24.9). A calorie deficit can do more '
              'harm than good here — MacroSnap will use Maintain instead. If you '
              'want to lose weight at this size, please talk to a doctor first.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const LocalizedText(AppText.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const LocalizedText(AppText.uiUseMaintain),
              ),
            ],
          ),
        );
        if (switchToMaintain != true) return;
        if (!mounted) return;
        _updateForm(() => _goal = Goal.maintain);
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
    _updateForm(() => _profile = profile);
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
      if (!await PrivacyChoices.ensureAssistantConsent(context) || !current()) {
        if (current()) _ai.value = (generating: false, plan: null, error: '');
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
      if (!mounted || request != _aiRequest) return;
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
          _updateForm(() => _subscribed = false);
          _ai.value = (
            generating: false,
            plan: null,
            error:
                serverMessage ??
                appLabel(context, AppText.uiLabel13ba7f842b23),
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
                appLabel(context, AppText.uiLabel6872d3a58b9d),
          );
        }
        if (resp.statusCode >= 500) {
          throw Exception(
            appLabel(context, AppText.uiLabel2c4ec8aa1b97),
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
}
