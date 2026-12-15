import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import '../services/privacy_choices.dart';
import '../services/subscription_service.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_localizations.dart';
import '../models/meal_record.dart';
import '../services/auth_http.dart';
import '../services/gemini_service.dart';
import '../services/meal_store.dart';
import '../widgets/serving_amount_dialog.dart';
import '../widgets/animations.dart';
import 'subscription_screen.dart';

class TextMealScreen extends StatefulWidget {
  const TextMealScreen({super.key});
  @override
  State<TextMealScreen> createState() => _TextMealScreenState();
}

class _TextMealScreenState extends State<TextMealScreen> {
  static const _speech = MethodChannel('macrosnap/speech');
  final _description = TextEditingController();
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  int _grams = 100;
  bool _busy = false;
  bool _estimated = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_description, _calories, _protein, _carbs, _fat]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _speak() async {
    final consent = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const LocalizedText(AppText.uiVoiceInput),
      content: const LocalizedText(AppText.uiYourDeviceSpeechServiceMayProcessAudioOnlineContinueToTheSystemSpeechScreen),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const LocalizedText(AppText.cancel)),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const LocalizedText(AppText.continueLabel)),
      ],
    ));
    if (consent != true || !mounted) return;
    try {
      final text = await _speech.invokeMethod<String>('recognize', {
        'language': Localizations.localeOf(context).toLanguageTag(),
      });
      if (mounted && text != null) setState(() => _description.text = text);
    } on PlatformException {
      if (mounted) setState(() => _error = 'Speech input is unavailable on this device. You can type your meal.');
    }
  }

  Future<void> _estimate() async {
    if (!SubscriptionService.instance.isPro) return;
    if (_description.text.trim().length < 3 || _busy) return;
    if (!await PrivacyChoices.ensureAiConsent(context) || !mounted) return;
    setState(() { _busy = true; _error = null; });
    try {
      final response = await AuthHttp.post(Uri.parse('${GeminiService.serverUrl}/analyze/text'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'description': _description.text.trim()})).timeout(const Duration(seconds: 40));
      if (response.statusCode != 200) {
        if (mounted) {
          setState(() => _error = response.statusCode == 429
              ? 'Daily estimate limit reached.'
              : response.statusCode == 403 ? 'A Pro subscription is required for estimates.'
              : 'Could not estimate this meal. Check your connection or retry.');
        }
        return;
      }
      final e = (jsonDecode(response.body) as Map<String, dynamic>)['estimate'] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _description.text = e['name'] as String;
        _calories.text = (e['calories'] as num).round().toString();
        _protein.text = (e['protein'] as num).toStringAsFixed(1);
        _carbs.text = (e['carbs'] as num).toStringAsFixed(1);
        _fat.text = (e['fat'] as num).toStringAsFixed(1);
        _grams = (e['grams'] as num).round();
        _estimated = true;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not estimate this meal. Check your connection or retry.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _save() async {
    if (!SubscriptionService.instance.isPro) {
      setState(() => _error = 'A Pro subscription is required.');
      return;
    }
    final values = [_calories, _protein, _carbs, _fat]
        .map((c) => double.tryParse(c.text.trim())).toList();
    if (_description.text.trim().isEmpty || values.any((v) => v == null || !v.isFinite || v < 0 || v > 10000)) {
      setState(() => _error = 'Enter a meal name and valid nutrition totals.');
      return;
    }
    setState(() => _busy = true);
    try {
      await MealStore.instance.add(MealRecord(id: const Uuid().v4(), date: DateTime.now(),
        name: _description.text.trim(), category: 'Text meal', calories: values[0]!.round(),
        protein: values[1]!, carbs: values[2]!, fats: values[3]!, fiber: 0,
        serving: '$_grams g', servingGrams: _grams));
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() { _busy = false; _error = 'Could not save the meal. Please retry.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SubscriptionService.instance,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final strings = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    if (!SubscriptionService.instance.isPro) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LocalizedText(AppText.uiAProSubscriptionIsRequiredForEstimates),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.push(context, habitFlowRoute(const SubscriptionScreen())),
                    child: const LocalizedText(AppText.uiViewProPlans04a50a),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(strings.textLog)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        TextField(controller: _description, maxLength: 500, maxLines: 3,
          decoration: InputDecoration(labelText: appLabel(context, AppText.whatDidYouEat), hintText: appLabel(context, AppText.uiLabele759385f69ea))),
        TextButton.icon(onPressed: _busy ? null : _speak, icon: const Icon(Icons.mic), label: Text(strings.speakLog)),
        if (SubscriptionService.instance.isPro)
          FilledButton(onPressed: _busy ? null : _estimate, child: const LocalizedText(AppText.estimateNutrition)),
        ...[
          const SizedBox(height: 16),
          LocalizedText(_estimated ? AppText.uiReviewAndEditTheEstimatedTotalsBeforeLogging : AppText.uiEnterTheNutritionTotalsForTheWholeMeal),
          for (final entry in [(_calories, 'Calories (kcal)'), (_protein, 'Protein (g)'), (_carbs, 'Carbs (g)'), (_fat, 'Fat (g)')])
            TextField(controller: entry.$1, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: entry.$2)),
          TextButton(onPressed: () async {
            final g = await showDialog<int>(context: context, builder: (_) => ServingAmountDialog(initialGrams: _grams));
            if (g != null && mounted) {
              setState(() {
                final ratio = g / _grams;
                for (final c in [_calories, _protein, _carbs, _fat]) {
                  final n = double.tryParse(c.text);
                  if (n != null) c.text = (n * ratio).toStringAsFixed(1);
                }
                _grams = g;
              });
            }
          }, child: LocalizedPhrase(AppPhrase.uiPhrase7aeb0b235730, [_grams.toString()])),
          FilledButton(onPressed: _busy ? null : _save, child: Text(strings.logMeal)),
        ],
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!)),
      ]),
    );
  }
}
