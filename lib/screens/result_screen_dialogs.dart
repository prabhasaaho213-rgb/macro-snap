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
              const Text('Manual Entry'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Enter the food details yourself',
                  style: TextStyle(
                    fontSize: 13,
                    color: MacroSnapTheme.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Food Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: calCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Calories (kcal)',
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
                        decoration: const InputDecoration(
                          labelText: 'Protein (g)',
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
                        decoration: const InputDecoration(
                          labelText: 'Carbs (g)',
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
                        decoration: const InputDecoration(
                          labelText: 'Fats (g)',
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
              child: const Text('Cancel'),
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
              child: const Text('Add'),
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
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Edit Nutrition'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        'Portion',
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
                    decoration: const InputDecoration(
                      labelText: 'Calories (kcal)',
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
                          decoration: const InputDecoration(
                            labelText: 'Protein (g)',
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
                          decoration: const InputDecoration(
                            labelText: 'Carbs (g)',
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
                          decoration: const InputDecoration(
                            labelText: 'Fats (g)',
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
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final cal = int.tryParse(calCtrl.text) ?? r.calories;
                  final pro = double.tryParse(proCtrl.text) ?? r.protein;
                  final carb = double.tryParse(carbCtrl.text) ?? r.carbs;
                  final fat = double.tryParse(fatCtrl.text) ?? r.fats;
                  _rebuild(() {
                    _result = NutritionResult(
                      dishes: r.dishes,
                      description: r.description,
                      confidence: r.confidence,
                      grams: r.grams,
                    );
                    // Override the computed values by modifying dishes
                    if (r.dishes.isNotEmpty) {
                      final ratio = (r.grams > 0 ? r.grams : 100) / 100.0;
                      final count = r.dishes.length;
                      double totalOf(double Function(DishItem d) pick) =>
                          r.dishes.fold(0.0, (sum, d) => sum + pick(d) * ratio);
                      final calTotal = totalOf(
                        (d) => d.caloriesPer100g.toDouble(),
                      );
                      final proTotal = totalOf((d) => d.proteinPer100g);
                      final carbTotal = totalOf((d) => d.carbsPer100g);
                      final fatTotal = totalOf((d) => d.fatsPer100g);
                      // Scale EVERY dish so the plate totals what the user
                      // typed. The old code divided the edit by the dish
                      // count and wrote it into dishes.first alone, leaving
                      // the other dishes untouched — on a 3-item photo the
                      // edited totals never matched the numbers on screen.
                      final calScale = calTotal > 0 ? cal / calTotal : 0.0;
                      final proScale = proTotal > 0 ? pro / proTotal : 0.0;
                      final carbScale = carbTotal > 0 ? carb / carbTotal : 0.0;
                      final fatScale = fatTotal > 0 ? fat / fatTotal : 0.0;
                      _result = NutritionResult(
                        dishes: [
                          for (final d in r.dishes)
                            DishItem(
                              name: d.name,
                              portionDescription: d.portionDescription,
                              caloriesPer100g: calTotal > 0
                                  ? (d.caloriesPer100g * calScale).round()
                                  : (cal / count / ratio).round(),
                              proteinPer100g: proTotal > 0
                                  ? d.proteinPer100g * proScale
                                  : pro / count / ratio,
                              carbsPer100g: carbTotal > 0
                                  ? d.carbsPer100g * carbScale
                                  : carb / count / ratio,
                              fatsPer100g: fatTotal > 0
                                  ? d.fatsPer100g * fatScale
                                  : fat / count / ratio,
                              fiberPer100g: d.fiberPer100g,
                              sugarPer100g: d.sugarPer100g,
                              suitableFor: d.suitableFor,
                            ),
                        ],
                        description: '${r.description} (edited)',
                        confidence: r.confidence,
                        grams: r.grams,
                      );
                    }
                  });
                  HapticFeedback.mediumImpact();
                  Navigator.pop(ctx);
                },
                child: const Text('Apply'),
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
