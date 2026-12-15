part of 'result_screen.dart';

// Split out of result_screen.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _ResultDialogs on _ResultScreenState {
  /// Show manual entry dialog for food not identified.
  Future<void> _showManualEntryDialog(bool isDark) async {
    final nameCtrl = TextEditingController();
    final calCtrl = TextEditingController();
    final proCtrl = TextEditingController();
    final carbCtrl = TextEditingController();
    final fatCtrl = TextEditingController();
    ModalRoute<dynamic>? dialogRoute;

    await showDialog(
      context: context,
      builder: (ctx) {
        dialogRoute = ModalRoute.of(ctx);
        return AlertDialog(
          backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
          shape: RoundedRectangleBorder(
            side: StitchTokens.popupBorder,
            borderRadius: BorderRadius.circular(24),
          ),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.edit_rounded,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonGreen,
                  ),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const LocalizedText(AppText.uiManualEntry167125),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LocalizedText(AppText.uiEnterTheFoodDetailsYourself42cc1e,
                  style: TextStyle(
                    fontSize: 13,
                    color: MacroSnapTheme.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: appLabel(context, AppText.uiLabel967bf691ba91),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: calCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: appLabel(context, AppText.uiLabelbafda194dde3),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: proCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: appLabel(context, AppText.uiLabel99ba4bd57b57),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: carbCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: appLabel(context, AppText.uiLabel693a2d91fa60),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: appLabel(context, AppText.uiLabelaf3545ae715c),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const LocalizedText(AppText.cancel),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final cal = int.tryParse(calCtrl.text) ?? 200;
                final pro = double.tryParse(proCtrl.text) ?? 0;
                final carb = double.tryParse(carbCtrl.text) ?? 0;
                final fat = double.tryParse(fatCtrl.text) ?? 0;
                _rebuild(() {
                  _titleOverride = null;
                  _healthOverride = null;
                  _milkDrinkChoices.clear();
                  _grams = 100;
                  _result = NutritionResult(
                    dishes: [
                      DishItem(
                        name: name,
                        caloriesPer100g: cal,
                        proteinPer100g: pro,
                        carbsPer100g: carb,
                        fatsPer100g: fat,
                      ),
                    ],
                    description: 'Manually entered',
                    confidence: 1.0,
                    grams: 100,
                  );
                  _showLowConfidenceWarning = false;
                });
                // Save to recent foods
                await RecentFoodService.instance.add(
                  RecentFood(
                    id: const Uuid().v4(),
                    name: name,
                    calories: cal,
                    protein: pro,
                    carbs: carb,
                    fats: fat,
                    serving: 'Manually entered',
                    scannedAt: DateTime.now(),
                  ),
                );
                unawaited(HapticFeedback.mediumImpact());
                // The recent-food save above awaits — guard the pop for it.
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const LocalizedText(AppText.uiAdd9fd728),
            ),
          ],
        );
      },
    );
    await dialogRoute?.completed;
    nameCtrl.dispose();
    calCtrl.dispose();
    proCtrl.dispose();
    carbCtrl.dispose();
    fatCtrl.dispose();
  }

  Future<void> _showEditDialog(bool isDark, NutritionResult r) async {
    final calCtrl = TextEditingController(text: r.calories.toString());
    final proCtrl = TextEditingController(text: r.protein.toStringAsFixed(1));
    final carbCtrl = TextEditingController(text: r.carbs.toStringAsFixed(1));
    final fatCtrl = TextEditingController(text: r.fats.toStringAsFixed(1));

    /// The portion the AI assumed is 1×. Most corrections are "I ate half" or
    /// "that was a double portion", and scaling every number in one tap is far
    /// safer than asking people to retype calories *and* three macros — the
    /// retyping is where wrong numbers get saved.
    var portion = 1.0;
    ModalRoute<dynamic>? dialogRoute;

    await showDialog(
      context: context,
      builder: (ctx) {
        dialogRoute = ModalRoute.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
            shape: RoundedRectangleBorder(
              side: StitchTokens.popupBorder,
              borderRadius: BorderRadius.circular(24),
            ),
            title: const LocalizedText(AppText.uiEditNutritiona6918a),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      LocalizedText(AppText.uiPortionbb8a7d,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: MacroSnapTheme.textSecondary(context),
                        ),
                      ),
                      const Spacer(),
                      for (final factor in const [0.5, 1.0, 1.5, 2.0])
                        Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: ChoiceChip(
                            label: Text(
                              factor == 0.5
                                  ? '½×'
                                  : (factor == 1.0
                                        ? '1×'
                                        : (factor == 1.5 ? '1½×' : '2×')),
                              style: TextStyle(
                                fontSize: 12,
                                color: portion == factor
                                    ? Theme.of(
                                        ctx,
                                      ).colorScheme.onPrimaryContainer
                                    : Theme.of(
                                        ctx,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            selected: portion == factor,
                            showCheckmark: false,
                            selectedColor:
                                Theme.of(ctx).brightness == Brightness.dark
                                ? MacroSnapTheme.neonOrange
                                : Theme.of(ctx).colorScheme.primaryContainer,
                            backgroundColor: Theme.of(
                              ctx,
                            ).colorScheme.surfaceContainerLow,
                            side: BorderSide.none,
                            onSelected: (_) {
                              portion = factor;
                              calCtrl.text = (r.calories * factor)
                                  .round()
                                  .toString();
                              proCtrl.text = (r.protein * factor)
                                  .toStringAsFixed(1);
                              carbCtrl.text = (r.carbs * factor)
                                  .toStringAsFixed(1);
                              fatCtrl.text = (r.fats * factor).toStringAsFixed(
                                1,
                              );
                              setDialogState(() {});
                              HapticFeedback.selectionClick();
                            },
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: calCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: appLabel(context, AppText.uiLabelbafda194dde3),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: proCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: appLabel(context, AppText.uiLabel99ba4bd57b57),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: carbCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: appLabel(context, AppText.uiLabel693a2d91fa60),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: fatCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: appLabel(context, AppText.uiLabelaf3545ae715c),
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const LocalizedText(AppText.cancel),
              ),
              FilledButton(
                onPressed: () {
                  final cal = int.tryParse(calCtrl.text) ?? r.calories;
                  final pro = double.tryParse(proCtrl.text) ?? r.protein;
                  final carb = double.tryParse(carbCtrl.text) ?? r.carbs;
                  final fat = double.tryParse(fatCtrl.text) ?? r.fats;
                  if (!cal.isFinite ||
                      !pro.isFinite ||
                      !carb.isFinite ||
                      !fat.isFinite ||
                      cal < 0 ||
                      pro < 0 ||
                      carb < 0 ||
                      fat < 0) {
                    return;
                  }
                  _applyMacroEdit(_MacroField.calories, cal.toDouble());
                  _applyMacroEdit(_MacroField.protein, pro);
                  _applyMacroEdit(_MacroField.carbs, carb);
                  _applyMacroEdit(_MacroField.fats, fat);
                  HapticFeedback.mediumImpact();
                  Navigator.pop(ctx);
                },
                child: const LocalizedText(AppText.apply),
              ),
            ],
          ),
        );
      },
    );
    await dialogRoute?.completed;
    calCtrl.dispose();
    proCtrl.dispose();
    carbCtrl.dispose();
    fatCtrl.dispose();
  }
}
