import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import '../services/privacy_choices.dart';
import '../widgets/serving_amount_dialog.dart';
import '../ui/stitch/stitch_widgets.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../core/save_feedback.dart';
import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../models/health_score.dart';
import '../models/milk_drink_estimate.dart';
import '../models/meal_record.dart';
import '../data/meal_repository.dart';
import '../data/scan_analysis_repository.dart';
import '../services/gemini_service.dart';
import '../services/meal_image_store.dart';
import '../services/recent_food_service.dart';
import '../services/scan_history_store.dart';
import '../services/scan_error_copy.dart';
import '../services/scan_gate.dart';
import '../services/scan_image_preparer.dart' show scanImageMaxEdge;
import '../widgets/animations.dart';
import '../widgets/calorie_reveal.dart';
import '../widgets/gradient_button.dart';
import '../widgets/meal_photo.dart';
import '../widgets/scan_animation.dart';
import '../services/crash_reporting.dart';
import '../widgets/nutrient_row.dart';
import 'subscription_screen.dart';

part 'result_screen_states.dart';
part 'result_screen_results.dart';
part 'result_screen_dish.dart';
part 'result_screen_dialogs.dart';
part 'result_screen_card.dart';

class ResultScreen extends StatefulWidget {
  final String imagePath;

  /// When set, the screen renders as a read-only detail view for an
  /// already-logged meal (no photo, no AI analysis, no edit/log actions) —
  /// the same nutrition layout shown right after a scan.
  final MealRecord? existingMeal;

  /// A local fixture for Android design review; production scan routes omit it.
  final NutritionResult? reviewResult;
  final ScanAnalysisRepository scanRepository;
  final ScanAllowance scanAllowance;
  final MealRepository mealRepository;

  const ResultScreen({
    super.key,
    required this.imagePath,
    this.existingMeal,
    this.reviewResult,
    this.scanRepository = const GeminiScanAnalysisRepository(),
    this.scanAllowance = const LocalScanAllowance(),
    this.mealRepository = const LocalMealRepository(),
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  bool _isAnalyzing = true;
  bool _isRechecking = false;
  String? _error;
  NutritionResult? _result;
  bool _loggingMeal = false;
  late final Future<String> _historyAccountKey = ScanHistoryStore.captureAccountKey();
  final String _scanHistoryId = const Uuid().v4();
  final DateTime _scanHistoryDate = DateTime.now();
  bool _historyEligible = false;


  /// Current total serving in grams. Starts at 100 g (the baseline the AI
  /// reports per-100g values against) and is replaced by the weight the
  /// analyzer estimated for the whole photo as soon as the result arrives.
  /// The +/- adjuster always lets the user override it.
  int _grams = 100;
  bool _showPerDish = false;
  final Map<int, MilkDrinkChoice> _milkDrinkChoices = {};

  bool get _hasMilkDrinkChoices =>
      _milkDrinkChoices.isNotEmpty && widget.existingMeal == null;

  /// True while the detected dish names are popping onto the photo (phase 2 of
  /// the scan animation). The results UI only appears once the reveal ends.
  bool _revealing = false;

  /// Keeps the calorie reveal's state — and so its spin — alive across the
  /// "Show per Dish" rebuilds instead of replaying it.
  final GlobalKey _calorieKey = GlobalKey();

  /// Same for the other three macro tiles: the reveal now rolls every
  /// highlighted nutrient, and each must keep its own landed state across
  /// dish-view rebuilds (a shared key would merge their states).
  final GlobalKey _carbsKey = GlobalKey();
  final GlobalKey _proteinKey = GlobalKey();
  final GlobalKey _fatsKey = GlobalKey();

  /// Session-only overrides applied on top of the analysis: a renamed dish, a
  /// hand-picked health score, and the user's tastiness verdict. They describe
  /// this one result, so they reset with the screen instead of being stored on
  /// their own (tastiness rides along on the meal when it is logged).
  String? _titleOverride;
  int? _healthOverride;
  Tastiness? _tastiness;

  /// A copy of the scanned photo, taken as soon as this screen opens.
  ///
  /// The scanner hands us a file in the OS temp/cache directory, and Android
  /// is free to delete that at any moment — including while the user is
  /// reading the result or correcting the portion. Logging then copied a file
  /// that was already gone, quietly returned no path, and the meal card showed
  /// its icon instead of the photo. Copied here, under a temporary name, and
  /// renamed to the meal id when the meal is actually logged.
  String? _stagedImagePath;
  MealRecord? _restoredMealPhoto;
  String _analysisStage = 'Analyzing your meal...';
  String _analysisSub =
      'Our AI is identifying each dish\nand calculating nutrition';

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
        );

    final review = widget.reviewResult;
    final existing = widget.existingMeal;
    if (review != null) {
      _result = _prepareMilkDrinkChoices(review);
      _grams = _result!.grams;
      _isAnalyzing = false;
      _animController.value = 1;
    } else if (existing != null) {
      // View mode: render the logged meal's stored nutrition directly —
      // nothing to analyze and no scan counted. When the meal was logged
      // from a scan, the scan's per-item breakdown was stored with it, so
      // one dish is rebuilt per item: the same item names, gram weights and
      // per-dish cards the scan screen showed. Older records (and manual or
      // barcode entries, which never had a breakdown) fall back to the
      // single aggregate dish.
      final items = existing.items;
      final totalGrams =
          existing.servingGrams ??
          (items.any((i) => i.grams > 0)
              ? items.fold<int>(0, (s, i) => s + i.grams.round())
              : 100);
      _result = NutritionResult(
        dishes: items.isNotEmpty
            ? [
                for (final item in items)
                  DishItem(
                    name: item.name,
                    portionDescription: item.serving,
                    caloriesPer100g: item.calories,
                    proteinPer100g: item.protein,
                    carbsPer100g: item.carbs,
                    fatsPer100g: item.fats,
                    fiberPer100g: item.fiber,
                    grams: item.grams,
                    volumeMl: MilkDrinkEstimate.isSelectedName(item.name)
                        ? MilkDrinkEstimate.volumeFromDescription(item.serving)
                        : null,
                    ingredients: [
                      for (final ing in item.ingredients)
                        DishIngredient(name: ing.name, grams: ing.grams),
                    ],
                  ),
              ]
            : [
                DishItem(
                  name: existing.name,
                  portionDescription: existing.serving,
                  caloriesPer100g: existing.calories,
                  proteinPer100g: existing.protein,
                  carbsPer100g: existing.carbs,
                  fatsPer100g: existing.fats,
                  fiberPer100g: existing.fiber,
                ),
              ],
        description: existing.serving,
        confidence: 1.0,
        grams: items.isNotEmpty ? totalGrams.clamp(5, 3000).toInt() : 100,
      );
      _isAnalyzing = false;
      _animController.forward();
      unawaited(_loadMealPhoto(existing.id));
    } else {
      unawaited(_stagePhoto());
      _analyze();
      _animateStages();
    }
  }

  Future<void> _loadMealPhoto(String id) async {
    final restored = await widget.mealRepository.restorePhoto(id);
    if (!mounted || restored?.imagePath == null) return;
    setState(() => _restoredMealPhoto = restored);
  }

  /// Copies the scanned photo into app storage right away so it outlives the
  /// temp file the camera wrote.
  Future<void> _stagePhoto() async {
    if (widget.imagePath.isEmpty) return;
    final staged = await MealImageStore.instance.stage(
      sourcePath: widget.imagePath,
    );
    if (!mounted) {
      // The screen went away while the copy was running — the file it just
      // made has no owner, so clean it up instead of leaving it for the sweep.
      await MealImageStore.instance.remove(staged);
      return;
    }
    _stagedImagePath = staged;
  }

  void _animateStages() {
    Future.delayed(const Duration(seconds: 4), () {
      // Never overwrite the reveal's own captions.
      if (mounted && _isAnalyzing && !_revealing) {
        setState(() {
          _analysisStage = 'Still working...';
          _analysisSub =
              'Food identification may take a moment\nfor complex dishes';
        });
      }
    });
    Future.delayed(const Duration(seconds: 10), () {
      if (mounted && _isAnalyzing && !_revealing) {
        setState(() {
          _analysisStage = 'Taking longer than expected';
          _analysisSub = 'The server may be busy. Please retry in a moment.';
        });
      }
    });
  }

  Future<void> _analyze() async {
    // AI is the ONLY identifier — there is no offline fallback. If the AI
    // can't be reached or fails, show a clear error instead of a wrong
    // offline guess.
    if (!widget.scanRepository.isAvailable) {
      if (mounted) {
        setState(() {
          // Build misconfiguration, not a user error: say so plainly instead of
          // pointing at a Settings field that does not exist.
          _error =
              "Analysis isn't available in this build.\n"
              'Please update MacroSnap from the Play Store.';
          _isAnalyzing = false;
        });
      }
      return;
    }
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (!await PrivacyChoices.ensureAiConsent(context)) {
      if (mounted) setState(() { _isAnalyzing = false; _error = 'AI processing was declined. You can log a meal from the Scan page.'; });
      return;
    }
    if (!mounted) return;
    try {
      final analyzedResult = await widget.scanRepository.analyze(
        _stagedImagePath ?? widget.imagePath,
      );
      if (!mounted) return;
      final result = _prepareMilkDrinkChoices(analyzedResult);

      final isUnidentified =
          result.confidence < 0.5 ||
          result.dishes.any((d) => d.name.toLowerCase() == 'unknown');

      if (isUnidentified) {
        // Low confidence / unidentified results still use one AI scan attempt,
        // but do not become meal or leaderboard evidence. Mirror the server's
        // count so the daily cap stays consistent across photo and barcode.
        unawaited(_recordScanCounts(result, countLocally: false));
        if (!mounted) return;
        setState(() {
          _result = result;
          _grams = result.grams;
          _isAnalyzing = false;
          _showLowConfidenceWarning = true;
        });
        _animController.forward();
      } else {
        // Good identification — the scan counts. The SERVER is the authority
        // (it has already incremented its own per-IST-day counter), so mirror
        // the numbers it reported; the local counter stays a display estimate.
        unawaited(_recordScanCounts(result));
        // Re-check after the async count — the screen may have been
        // closed while the count was being persisted.
        if (!mounted) return;

        // Save to recent foods for quick re-add
        if (result.dishes.isNotEmpty && _milkDrinkChoices.isEmpty) {
          final dish = result.dishes.first;
          unawaited(
            RecentFoodService.instance.add(
              RecentFood(
                id: const Uuid().v4(),
                name: dish.name,
                calories: (dish.caloriesPer100g * result.amountFor(0) / 100)
                    .round(),
                protein: dish.proteinPer100g * result.amountFor(0) / 100,
                carbs: dish.carbsPer100g * result.amountFor(0) / 100,
                fats: dish.fatsPer100g * result.amountFor(0) / 100,
                fiber: dish.fiberPer100g * result.amountFor(0) / 100,
                serving: result.description,
                scannedAt: DateTime.now(),
              ),
            ),
          );
        }

        // Saving to recent foods awaits, and the screen may have been closed
        // meanwhile — without this the reveal's setState fired on a disposed
        // State, which throws.
        if (!mounted) return;

        // The analysis is done but the "magic trick" is not: pop the detected
        // dish names onto the photo one by one, and only then show the results.
        _historyEligible = true;
        setState(() {
          _result = result;
          // Start at the weight the AI saw in the photo (two eggs ≈ 100 g).
          // The +/- adjuster still overrides it.
          _grams = result.grams;
          _revealing = true;
          _analysisStage = result.dishes.length == 1
              ? 'Found it!'
              : 'Found ${result.dishes.length} items!';
          _analysisSub = 'Calculating your macros...';
        });
        _saveScanHistory();
        await Future.delayed(
          ScanAnimationView.revealDuration(result.dishes.length),
        );
        if (!mounted) return;
        setState(() {
          _isAnalyzing = false;
          _revealing = false;
        });
        _animController.forward();
      }
    } catch (e) {
      // Scan limit reached is not a recognition failure — show the clear
      // upsell message.
      if (e.toString().contains('Daily Pro scan limit')) {
        // The backend owns the shared AI scan allowance.
        await widget.scanAllowance.markLimitReached();
        if (!mounted) return;
        setState(() {
          _error =
              'Your ${ScanGate.dailyLimit} Pro scans for today are used.\n'
              'They reset at midnight.';
          _isAnalyzing = false;
        });
        return;
      }
      if (e.toString().contains('MacroSnap Pro is required to scan')) {
        if (!mounted) return;
        setState(() {
          _error = 'AI meal scanning requires MacroSnap Pro.';
          _isAnalyzing = false;
        });
        return;
      }
      if (e.toString().contains('sign in')) {
        if (mounted) {
          setState(() {
            _error = 'Please sign in to use AI scans.';
            _isAnalyzing = false;
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _error = _friendlyErrorMessage(e.toString());
          _isAnalyzing = false;
        });
      }
      _animController.forward();
    }
  }

  Future<void> _recheckItem(int index, String name) async {
    final previous = _result;
    if (_isRechecking || previous == null || index >= previous.dishes.length) {
      return;
    }
    if (previous.scanReceipt == null || previous.scanReceipt!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Recheck is unavailable for this result. Please take a new scan.'),
      ));
      return;
    }
    if (!await PrivacyChoices.ensureAiConsent(context) || !mounted) return;
    setState(() => _isRechecking = true);
    try {
      final result = await widget.scanRepository.analyze(
        _stagedImagePath ?? widget.imagePath,
        itemNameCorrection: {
          'index': index,
          'name': name,
          'dishes': [for (final dish in previous.dishes) dish.name],
          'targetOnly': true,
          'receipt': previous.scanReceipt,
        },
      );
      if (!mounted) return;
      // Older servers return the full plate. New servers return just the
      // corrected dish, so unrelated model names/order cannot block a recheck.
      final targetIndex = result.correctionTargetOnly ? 0 : index;
      if (result.confidence < 0.5 ||
          result.dishes.length !=
              (result.correctionTargetOnly ? 1 : previous.dishes.length) ||
          targetIndex >= result.dishes.length ||
          result.dishes[targetIndex].name.trim().toLowerCase() !=
              name.toLowerCase()) {
        throw Exception('The corrected item could not be verified.');
      }
      final corrected = result.dishes[targetIndex];
      final oldName = RegExp(RegExp.escape(previous.dishes[index].name),
          caseSensitive: false);
      final description = previous.dishes.length == 1
          ? result.description
          : oldName.hasMatch(previous.description)
              ? previous.description.replaceAll(oldName, name)
              : '';
      final updated = NutritionResult(
        dishes: [
          for (var i = 0; i < previous.dishes.length; i++)
            (i == index ? corrected.copyWith(name: name) : previous.dishes[i])
                .withPortion(previous.amountFor(i)),
        ],
        description: description,
        confidence: result.confidence,
        grams: _grams,
        scansUsed: result.scansUsed,
        scansLimit: result.scansLimit,
        serverScansKnown: result.serverScansKnown,
        serverResetAt: result.serverResetAt,
        scanReceipt: previous.scanReceipt,
      );
      if (!mounted) return;
      setState(() {
        final preserved = Map<int, MilkDrinkChoice>.of(_milkDrinkChoices)
          ..remove(index);
        _result = _prepareMilkDrinkChoices(
          updated,
          preservedChoices: preserved,
          confirmedNames: {index},
        );
        _grams = _result!.grams;
        if (previous.dishes.length == 1) _titleOverride = null;
        _healthOverride = null;
        _showLowConfidenceWarning = false;
      });
      _saveScanHistory();
      // A local preferences failure must never discard a successful recheck.
      unawaited(_recordScanCounts(result, countLocally: false));
    } catch (error, stack) {
      logError('ResultScreen.recheck', error, stack);
      if (mounted) {
        final message = error.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: error is RecheckUnavailableException
                ? const Text('Recheck expired or its limit was reached. Take a new scan.')
                : message.contains('Daily Pro scan limit reached')
                ? const Text('Your daily scan allowance has been used.')
                : message.contains('monthly AI allowance')
                ? const Text('Your monthly AI allowance has been reached.')
                : const LocalizedText(AppText.uiCouldNotRecheckThePhotoYourPrevious66f25a),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRechecking = false);
    }
  }

  Future<void> _recordScanCounts(
    NutritionResult result, {
    bool countLocally = true,
  }) async {
    try {
      if (result.serverScansKnown) {
        await widget.scanAllowance.recordServerCounts(
          used: result.scansUsed,
          limit: result.scansLimit,
          resetAt: result.serverResetAt,
        );
      } else if (countLocally) {
        await widget.scanAllowance.incrementScan();
      }
    } catch (error, stack) {
      logError('ResultScreen.scanCounts', error, stack);
    }
  }

  /// Convert raw error messages to user-friendly guidance.
  ///
  /// The mapping lives in `services/scan_error_copy.dart` so it can be tested
  /// directly: this used to hand a slow scan the "cannot reach the server"
  /// advice, because the timeout copy itself mentions the connection.
  String _friendlyErrorMessage(String raw) => scanErrorCopy(raw);

  /// Whether to show the low-confidence warning banner.
  bool _showLowConfidenceWarning = false;

  /// Retry the scan with the same image.
  void _retryScan() {
    _saveScanHistory();
    _historyEligible = false;
    setState(() {
      _showLowConfidenceWarning = false;
      _isAnalyzing = true;
      _result = null;
      _error = null;
    });
    _analyze();
  }

  Future<void> _editItemName(int index, DishItem dish) async {
    if (_isRechecking) return;
    final controller = TextEditingController(text: dish.name);
    ModalRoute<dynamic>? dialogRoute;
    String? correctedName;
    try {
      correctedName = await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          dialogRoute = ModalRoute.of(dialogContext);
          return AlertDialog(
            title: const LocalizedText(AppText.uiCorrectItemNameb69516),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: appLabel(context, AppText.uiLabel0ca86defa1e7),
                hintText: appLabel(context, AppText.uiLabel79d87b8f40e6),
              ),
              onSubmitted: (_) =>
                  Navigator.pop(dialogContext, controller.text.trim()),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const LocalizedText(AppText.cancel),
              ),
              FilledButton.icon(
                onPressed: () {
                  final name = controller.text.trim();
                  if (name.isEmpty) return;
                  Navigator.pop(dialogContext, name);
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const LocalizedText(AppText.uiRecheckPhoto361614),
              ),
            ],
          );
        },
      );
    } finally {
      await dialogRoute?.completed;
      controller.dispose();
    }
    final name = correctedName?.trim();
    if (!mounted || name == null || name.isEmpty || name == dish.name) return;
    unawaited(Haptics.medium());
    await _recheckItem(index, name);
  }

  void _openProPlans() {
    unawaited(Haptics.tap());
    Navigator.push(context, habitFlowRoute(const SubscriptionScreen()));
  }

  /// Adds an on-device choice for an ambiguous hot milk drink. Nutrition is
  /// estimated locally and recalculated from the selected volume; this never
  /// sends another image or consumes another scan.
  NutritionResult _prepareMilkDrinkChoices(
    NutritionResult result, {
    Map<int, MilkDrinkChoice> preservedChoices = const {},
    Set<int> confirmedNames = const {},
  }) {
    _milkDrinkChoices.clear();
    for (var index = 0; index < result.dishes.length; index++) {
      if (confirmedNames.contains(index)) continue;
      final dish = result.dishes[index];
      if (!MilkDrinkEstimate.isAmbiguousCandidate(dish.name)) continue;
      final amount = result.amountFor(index).round().clamp(10, 2000);
      _milkDrinkChoices[index] = MilkDrinkChoice(volumeMl: amount);
    }
    for (final entry in preservedChoices.entries) {
      if (entry.key < result.dishes.length &&
          MilkDrinkEstimate.isSelectedName(result.dishes[entry.key].name)) {
        _milkDrinkChoices[entry.key] = entry.value;
      }
    }
    return _applyMilkDrinkChoices(result, skip: preservedChoices.keys.toSet());
  }

  NutritionResult _applyMilkDrinkChoices(
    NutritionResult result, {
    Set<int> skip = const {},
    Set<int>? only,
  }) {
    if (_milkDrinkChoices.isEmpty) return result;
    final dishes = <DishItem>[];
    var totalAmount = 0.0;
    for (var index = 0; index < result.dishes.length; index++) {
      final dish = result.dishes[index];
      final choice = _milkDrinkChoices[index];
      if (choice == null || skip.contains(index) ||
          (only != null && !only.contains(index))) {
        final amount = result.amountFor(index);
        totalAmount += amount;
        dishes.add(dish.withPortion(amount));
        continue;
      }
      totalAmount += choice.volumeMl;
      final nutrition = MilkDrinkEstimate.per100Ml(
        choice.kind,
        withSugar: choice.withSugar,
      );
      dishes.add(
        dish.copyWith(
          name: MilkDrinkEstimate.resultName(choice.kind),
          portionDescription:
              '${choice.volumeMl} ml · ${choice.withSugar ? 'with sugar' : 'without added sugar'}',
          caloriesPer100g: nutrition.calories,
          proteinPer100g: nutrition.protein,
          carbsPer100g: nutrition.carbs,
          fatsPer100g: nutrition.fats,
          fiberPer100g: nutrition.fiber,
          sugarPer100g: nutrition.sugar,
          grams: choice.volumeMl.toDouble(),
          volumeMl: choice.volumeMl,
          // The AI's components may describe a different drink. Do not show
          // them after the user has replaced its identity and nutrition.
          ingredients: const [],
        ),
      );
    }
    return NutritionResult(
      dishes: dishes,
      description: result.description,
      confidence: result.confidence,
      scansUsed: result.scansUsed,
      scansLimit: result.scansLimit,
      grams: totalAmount.round().clamp(5, 3000),
      serverScansKnown: result.serverScansKnown,
      serverResetAt: result.serverResetAt,
      scanReceipt: result.scanReceipt,
    );
  }

  void _setMilkDrinkChoice(int index, MilkDrinkChoice choice) {
    if (!_milkDrinkChoices.containsKey(index)) return;
    unawaited(Haptics.tap());
    _rebuild(() {
      _milkDrinkChoices[index] = choice;
      final result = _result;
      if (result != null) {
        _result = _applyMilkDrinkChoices(result, only: {index});
        _grams = _result!.grams;
      }
    });
  }

  /// Applies a new total serving size: updates the slider value AND rebuilds
  /// the [NutritionResult] with the new grams so every macro (calories,
  /// protein, carbs, fats, fiber, sugar) rescales from its per-100g value.
  void _setGrams(int g) {
    setState(() {
      _grams = g;
      final r = _result;
      if (r != null) {
        final scaled = r.withGrams(g);
        _result = scaled;
        for (final entry in _milkDrinkChoices.entries.toList()) {
          _milkDrinkChoices[entry.key] = MilkDrinkChoice(
            kind: entry.value.kind,
            withSugar: entry.value.withSugar,
            volumeMl: scaled.amountFor(entry.key).round().clamp(1, 3000),
          );
        }
      }
    });
  }

  void _setTastiness(Tastiness value) {
    HapticFeedback.selectionClick();
    _rebuild(() => _tastiness = value);
  }

  /// Replaces one macro total, scaling every dish's per-100 g value by the
  /// same factor so a multi-item plate keeps its proportions instead of
  /// dumping the whole correction onto the first dish.
  ///
  /// The edit arrives as a total (what the card shows) and is converted back
  /// through the serving weight, so the gram adjuster still rescales correctly
  /// afterwards. Editing a macro the dish has none of (0 g protein) puts the
  /// value on the first dish rather than multiplying by infinity.
  void _applyMacroEdit(_MacroField field, double value) {
    final r = _result;
    if (r == null || !value.isFinite || value < 0) return;
    final firstAmount = r.amountFor(0);
    final old = switch (field) {
      _MacroField.calories => r.calories.toDouble(),
      _MacroField.protein => r.protein,
      _MacroField.carbs => r.carbs,
      _MacroField.fats => r.fats,
    };
    final factor = old > 0 ? value / old : 0.0;

    double edited(double per100, int index) => old > 0
        ? per100 * factor
        : (index == 0 && firstAmount > 0
              ? per100 + value * 100 / firstAmount
              : per100);

    DishItem next(DishItem dish, int index) => DishItem(
      name: dish.name,
      portionDescription: dish.portionDescription,
      caloriesPer100g: field == _MacroField.calories
          ? edited(dish.caloriesPer100g.toDouble(), index).round()
          : dish.caloriesPer100g,
      proteinPer100g: field == _MacroField.protein
          ? edited(dish.proteinPer100g, index)
          : dish.proteinPer100g,
      carbsPer100g: field == _MacroField.carbs
          ? edited(dish.carbsPer100g, index)
          : dish.carbsPer100g,
      fatsPer100g: field == _MacroField.fats
          ? edited(dish.fatsPer100g, index)
          : dish.fatsPer100g,
      fiberPer100g: dish.fiberPer100g,
      sugarPer100g: dish.sugarPer100g,
      suitableFor: dish.suitableFor,
      grams: dish.grams,
      volumeMl: dish.volumeMl,
      ingredients: dish.ingredients,
    );

    HapticFeedback.selectionClick();
    _rebuild(() {
      _result = NutritionResult(
        dishes: [
          for (var i = 0; i < r.dishes.length; i++) next(r.dishes[i], i),
        ],
        description: r.description,
        confidence: r.confidence,
        scansUsed: r.scansUsed,
        scansLimit: r.scansLimit,
        grams: r.grams,
        serverScansKnown: r.serverScansKnown,
        serverResetAt: r.serverResetAt,
        scanReceipt: r.scanReceipt,
      );
    });
  }

  /// Rebuild helper for the builders that now live in part files.
  ///
  /// `setState` is `@protected`, and an extension is not a `State` subclass,
  /// so calling it directly from a part file is rejected by the analyzer.
  /// Routing through a real member keeps the lint honest instead of silencing it.
  void _rebuild(VoidCallback fn) => setState(fn);

  void _saveScanHistory() {
    final result = _result;
    if (!_historyEligible || result == null) return;
    unawaited(ScanHistoryStore.save(_recordForResult(
      result, _scanHistoryId, _scanHistoryDate,
    ), accountKey: _historyAccountKey));
  }

  MealRecord _recordForResult(
    NutritionResult r, String id, DateTime date, {String? imagePath}
  ) => MealRecord(
    id: id,
    date: date,
    name: _cardTitle,
    category: _historyEligible ? 'scan_history' : 'manual',
    calories: r.calories,
    protein: r.protein,
    carbs: r.carbs,
    fats: r.fats,
    fiber: r.fiber,
    serving: r.description,
    items: [
      for (final (index, d) in r.dishes.indexed)
        MealItem(
          name: d.name,
          serving: d.portionDescription,
          grams: r.amountFor(index),
          calories: d.caloriesPer100g,
          protein: d.proteinPer100g,
          carbs: d.carbsPer100g,
          fats: d.fatsPer100g,
          fiber: d.fiberPer100g,
          ingredients: [
            for (final i in d.ingredients)
              MealIngredient(
                name: i.name,
                grams: d.grams > 0 ? i.grams * r.amountFor(index) / d.grams : i.grams,
              ),
          ],
        ),
    ],
    servingGrams: r.grams,
    tastiness: _cardTastiness?.id,
    imagePath: imagePath,
  );

  @override
  void dispose() {
    _saveScanHistory();
    _animController.stop();
    _animController.dispose();
    // Clean up temp image file
    try {
      final file = File(widget.imagePath);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (e, st) {
      logError('ResultScreen.dispose (temp image)', e, st);
    }
    // An unclaimed staged copy (the user closed the result without logging)
    // goes with the screen — keeping it would leave a photo of nobody's meal.
    final staged = _stagedImagePath;
    _stagedImagePath = null;
    if (staged != null) unawaited(MealImageStore.instance.remove(staged));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: StitchTokens.surface,
        centerTitle: true,
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: IconButton(
            tooltip: appLabel(context, AppText.back),
            icon: const Icon(Icons.arrow_back_rounded, size: 22),
            style: IconButton.styleFrom(
              backgroundColor: StitchTokens.surfaceContainer,
              foregroundColor: StitchTokens.onSurfaceVariant,
              minimumSize: const Size(40, 40),
              maximumSize: const Size(40, 40),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: StitchTokens.borderMd,
              ),
            ),
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
          ),
        ),
        title: Text(
          _isAnalyzing
              ? 'Analyzing...'
              : _error != null
              ? 'Error'
              : widget.existingMeal != null
              ? widget.existingMeal!.name
              : 'Nutrition analysis',
          style: StitchTokens.titleMd.copyWith(color: StitchTokens.secondary),
        ),
        actions: [
          if (!_isAnalyzing &&
              _error == null &&
              widget.existingMeal == null &&
              _result != null)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: IconButton(
                tooltip: appLabel(context, AppText.edit),
                icon: const Icon(Icons.edit_outlined, size: 20),
                style: IconButton.styleFrom(
                  backgroundColor: StitchTokens.surfaceContainer,
                  foregroundColor: StitchTokens.secondary,
                  minimumSize: const Size(40, 40),
                  maximumSize: const Size(40, 40),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: StitchTokens.borderMd,
                  ),
                ),
                onPressed: _loggingMeal
                    ? null
                    : () {
                        unawaited(Haptics.light());
                        _showEditDialog(isDark, _result!);
                      },
              ),
            ),
          // A logged meal is opened here from Home's list, and this detail view
          // had no way to remove it: delete only existed behind the small bolt
          // button on the list card, which is not where people look once they
          // have tapped through to the meal.
          if (widget.existingMeal != null)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: IconButton(
                tooltip: appLabel(context, AppText.uiLabela60475e6a3a8),
                icon: const Icon(Icons.delete_outline_rounded, size: 22),
                style: IconButton.styleFrom(
                  backgroundColor: StitchTokens.surfaceContainer,
                  foregroundColor: StitchTokens.onSurfaceVariant,
                  minimumSize: const Size(40, 40),
                  maximumSize: const Size(40, 40),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: StitchTokens.borderMd,
                  ),
                ),
                onPressed: _deleteLoggedMeal,
              ),
            ),
          if (_isAnalyzing || _error != null) const SizedBox(width: 60),
        ],
      ),
      bottomNavigationBar:
          !_isAnalyzing &&
              _error == null &&
              widget.existingMeal == null &&
              _result != null
          ? _buildLogBar(_result!)
          : null,
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.of(context).popUntil((route) => route.isFirst);
        },
        child: SafeArea(
          child: _isAnalyzing
              ? _buildLoadingState(isDark)
              : _error != null
              ? _buildError(isDark)
              : Column(
                  children: [
                    if (_isRechecking)
                      Semantics(
                        liveRegion: true,
                        child: Column(
                          children: [
                            LinearProgressIndicator(),
                            Padding(
                              padding: EdgeInsets.all(8),
                              child: Text(appLabel(context, AppText.uiLabel39bb61d568d5)),
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: AbsorbPointer(
                        absorbing: _isRechecking,
                        child: _buildResults(isDark),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Deletes the logged meal this page is showing.
  ///
  /// Confirmed first: the page closes afterwards, so a mis-tap would be
  /// unrecoverable. The store removes the record, its photo and the cloud
  /// copy (or queues the delete), exactly like Home's delete action.
  Future<void> _deleteLoggedMeal() async {
    final meal = widget.existingMeal;
    if (meal == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const LocalizedText(AppText.uiDeleteThisMeal9999cb),
        content: Text(
          '${meal.name} will be removed from your log. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const LocalizedText(AppText.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: MacroSnapTheme.neonPink,
              foregroundColor: Colors.white,
            ),
            child: const LocalizedText(AppText.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await widget.mealRepository.remove(meal.id);
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Serving-weight parentheticals like "(6g)", "(400 g)" or "(approx. 10g)"
  /// are stripped from every display on this screen: per-item gram weights
  /// are hidden, and nutrition is always calculated from the adjustable
  /// total-serving baseline (default 100 g) shown in the gram adjuster.
  String _stripGrams(String text) => text.replaceAll(
    RegExp(r'\s*\([^)]*\b\d+(?:\.\d+)?\s*g\b[^)]*\)', caseSensitive: false),
    '',
  );
}
