import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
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
  final _perGram = <TextEditingController, double>{};
  int _grams = 100;
  int _baseGrams = 100;
  String _selectedUnit = 'g';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_description, _calories, _protein, _carbs, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _speak() async {
    final consent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const LocalizedText(AppText.uiVoiceInput),
        content: const LocalizedText(
          AppText
              .uiYourDeviceSpeechServiceMayProcessAudioOnlineContinueToTheSystemSpeechScreen,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const LocalizedText(AppText.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const LocalizedText(AppText.continueLabel),
          ),
        ],
      ),
    );
    if (consent != true || !mounted) return;
    try {
      final text = await _speech.invokeMethod<String>('recognize', {
        'language': Localizations.localeOf(context).toLanguageTag(),
      });
      if (mounted && text != null) {
        setState(() => _description.text = text);
      }
    } on PlatformException {
      if (mounted) {
        setState(
          () => _error =
              'Speech input is unavailable on this device. You can type your meal.',
        );
      }
    }
  }

  Future<void> _estimate() async {
    if (!SubscriptionService.instance.isPro) return;
    if (_description.text.trim().length < 3 || _busy) return;
    if (!await PrivacyChoices.ensureAiConsent(context) || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await AuthHttp.post(
        Uri.parse('${GeminiService.serverUrl}/analyze/text'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'description': _description.text.trim()}),
      ).timeout(const Duration(seconds: 40));
      if (response.statusCode != 200) {
        if (mounted) {
          setState(
            () => _error = response.statusCode == 429
                ? 'Daily estimate limit reached.'
                : response.statusCode == 403
                ? 'A Pro subscription is required for estimates.'
                : 'Could not estimate this meal. Check your connection or retry.',
          );
        }
        return;
      }
      final e =
          (jsonDecode(response.body) as Map<String, dynamic>)['estimate']
              as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _description.text = e['name'] as String;
        _calories.text = (e['calories'] as num).round().toString();
        _protein.text = (e['protein'] as num).toStringAsFixed(1);
        _carbs.text = (e['carbs'] as num).toStringAsFixed(1);
        _fat.text = (e['fat'] as num).toStringAsFixed(1);
        _grams = (e['grams'] as num).round().clamp(1, 5000);
        _baseGrams = _grams;
        for (final pair in [
          (_calories, 'calories'),
          (_protein, 'protein'),
          (_carbs, 'carbs'),
          (_fat, 'fat'),
        ]) {
          _perGram[pair.$1] = (e[pair.$2] as num).toDouble() / _grams;
        }
        _selectedUnit = 'g';
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not estimate this meal. Check your connection or retry.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _save() async {
    if (!SubscriptionService.instance.isPro) {
      setState(() => _error = 'A Pro subscription is required.');
      return;
    }
    final values = [
      _calories,
      _protein,
      _carbs,
      _fat,
    ].map((c) => double.tryParse(c.text.trim())).toList();
    if (_description.text.trim().isEmpty ||
        values.any((v) => v == null || !v.isFinite || v < 0 || v > 10000)) {
      setState(() => _error = 'Enter a meal name and valid nutrition totals.');
      return;
    }
    setState(() => _busy = true);
    try {
      await MealStore.instance.add(
        MealRecord(
          id: const Uuid().v4(),
          date: DateTime.now(),
          name: _description.text.trim(),
          category: 'Text meal',
          calories: values[0]!.round(),
          protein: values[1]!,
          carbs: values[2]!,
          fats: values[3]!,
          fiber: 0,
          serving: '$_grams g',
          servingGrams: _grams,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not save the meal. Please retry.';
        });
      }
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
    final strings =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    if (!SubscriptionService.instance.isPro) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(StitchTokens.pageMargin),
              child: StitchSurface.hero(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LocalizedText(
                      AppText.uiAProSubscriptionIsRequiredForEstimates,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.push(
                        context,
                        habitFlowRoute(const SubscriptionScreen()),
                      ),
                      child: const LocalizedText(AppText.uiViewProPlans04a50a),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  StitchIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: strings.back,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  Expanded(
                    child: Text(
                      strings.textVoiceLogTitle,
                      textAlign: TextAlign.center,
                      style: StitchTokens.headlineMd.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: StitchTokens.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(
                        StitchTokens.radiusFull,
                      ),
                    ),
                    child: Text(
                      'PRO',
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.emberOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  StitchSurface.hero(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                strings.whatDidYouEat,
                                style: StitchTokens.titleMd.copyWith(
                                  color: StitchTokens.onSurface,
                                ),
                              ),
                            ),
                            Text(
                              '${_description.text.length}/500',
                              style: StitchTokens.monoSm.copyWith(
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _description,
                          maxLength: 500,
                          minLines: 3,
                          maxLines: 5,
                          onChanged: (_) => setState(() {}),
                          style: StitchTokens.bodyMd.copyWith(
                            color: StitchTokens.onSurface,
                          ),
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: appLabel(
                              context,
                              AppText.uiLabele759385f69ea,
                            ),
                            filled: true,
                            fillColor: StitchTokens.surfaceContainerLow,
                            border: OutlineInputBorder(
                              borderRadius: StitchTokens.borderLg,
                              borderSide: const BorderSide(
                                color: StitchTokens.outlineVariant,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _actionButton(
                                strings.speakAction,
                                Icons.mic_rounded,
                                _busy ? null : _speak,
                                primary: false,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _actionButton(
                                strings.estimateAction,
                                Icons.auto_awesome_rounded,
                                _busy ? null : _estimate,
                                primary: true,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: StitchTokens.cardDecoration(
                      color: StitchTokens.surfaceContainerLow,
                      borderRadius: StitchTokens.borderXl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    strings.estimatedTotals,
                                    style: StitchTokens.titleMd.copyWith(
                                      color: StitchTokens.onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    strings.reviewEditBeforeLogging,
                                    style: StitchTokens.bodyMd.copyWith(
                                      color: StitchTokens.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _chooseServing('g', edit: true),
                              icon: const Icon(Icons.scale_outlined, size: 16),
                              label: Text(
                                '$_grams g',
                                style: StitchTokens.monoSm,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final unit in ['g', 'oz', 'cup', 'slice'])
                              ChoiceChip(
                                label: Text(switch (unit) {
                                  'g' => '$_baseGrams g',
                                  'oz' => '10 oz',
                                  'cup' => strings.servingCup,
                                  _ => strings.servingSlice,
                                }),
                                selected: _selectedUnit == unit,
                                onSelected: _busy
                                    ? null
                                    : (_) => _chooseServing(unit),
                                showCheckmark: false,
                                labelStyle: StitchTokens.labelSm.copyWith(
                                  color: _selectedUnit == unit
                                      ? StitchTokens.onPrimaryContainer
                                      : StitchTokens.onSurfaceVariant,
                                ),
                                selectedColor: StitchTokens.primaryContainer,
                                backgroundColor: StitchTokens.cardSurface,
                                side: const BorderSide(
                                  color: StitchTokens.outlineVariant,
                                ),
                                shape: const StadiumBorder(),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final tiles = [
                              (
                                '${strings.caloriesLabel} (kcal)',
                                _calories,
                                StitchTokens.emberOrange,
                              ),
                              (
                                '${strings.protein} (g)',
                                _protein,
                                StitchTokens.macroProtein,
                              ),
                              (
                                '${strings.carbs} (g)',
                                _carbs,
                                StitchTokens.macroCarbs,
                              ),
                              (
                                '${strings.fats} (g)',
                                _fat,
                                StitchTokens.macroFats,
                              ),
                            ];
                            final columns =
                                constraints.maxWidth <
                                    220 *
                                        MediaQuery.textScalerOf(
                                          context,
                                        ).scale(1)
                                ? 1
                                : 2;
                            final width =
                                (constraints.maxWidth - (columns - 1) * 8) /
                                columns;
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final tile in tiles)
                                  SizedBox(
                                    width: width,
                                    child: _nutritionTile(
                                      tile.$1,
                                      tile.$2,
                                      tile.$3,
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: StitchTokens.error),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: StitchTokens.primaryContainer,
                    foregroundColor: StitchTokens.onPrimaryContainer,
                    minimumSize: const Size(0, 48),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 20,
                  ),
                  label: Text(strings.logMeal, style: StitchTokens.labelLg),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton(
    String label,
    IconData icon,
    VoidCallback? onPressed, {
    required bool primary,
  }) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: primary
            ? StitchTokens.primaryContainer
            : StitchTokens.surfaceContainerHigh,
        foregroundColor: primary
            ? StitchTokens.onPrimaryContainer
            : StitchTokens.onSurface,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      icon: Icon(
        icon,
        size: 18,
        color: primary
            ? StitchTokens.onPrimaryContainer
            : StitchTokens.secondary,
      ),
      label: Text(label, style: StitchTokens.labelLg),
    );
  }

  Widget _nutritionTile(
    String label,
    TextEditingController controller,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: StitchTokens.cardDecoration(
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: StitchTokens.labelSm.copyWith(color: color)),
          TextField(
            controller: controller,
            onChanged: (text) {
              final value = double.tryParse(text);
              if (value == null) {
                _perGram.remove(controller);
              } else {
                _perGram[controller] = value / _grams;
              }
            },
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: StitchTokens.monoLg.copyWith(color: StitchTokens.onSurface),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              hintText: '0',
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _chooseServing(String unit, {bool edit = false}) async {
    int? grams;
    if (!edit && unit == 'g' && _selectedUnit != 'g') {
      grams = _baseGrams;
    } else if (!edit && unit == 'oz') {
      grams = 283;
    } else {
      grams = await showDialog<int>(
        context: context,
        builder: (_) =>
            ServingAmountDialog(initialGrams: _grams, initialUnit: unit),
      );
    }
    if (grams == null || !mounted || grams <= 0) return;
    final nextGrams = grams;
    setState(() {
      for (final controller in [_calories, _protein, _carbs, _fat]) {
        final value = double.tryParse(controller.text);
        if (value != null) {
          final basis = _perGram.putIfAbsent(controller, () => value / _grams);
          controller.text = (basis * nextGrams).toStringAsFixed(
            controller == _calories ? 0 : 1,
          );
        }
      }
      _grams = nextGrams;
      _selectedUnit = unit;
      if (unit == 'g') _baseGrams = _grams;
    });
  }
}
