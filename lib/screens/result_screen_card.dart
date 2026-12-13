part of 'result_screen.dart';

/// Which total a macro tile edits.
enum _MacroField { calories, protein, carbs, fats }

/// One row of the INGREDIENTS list.
class _IngredientLine {
  const _IngredientLine({
    required this.name,
    required this.grams,
    this.unit = 'g',
    required this.approximate,
    required this.score,
    this.calories,
  });

  final String name;

  /// 0 when the weight is genuinely unknown — the row then shows no grams
  /// rather than an invented number.
  final double grams;

  final String unit;

  /// True when [grams] was apportioned from the whole-photo weight because the
  /// dish itself had none (multi-item photos). Rendered with a "≈".
  final bool approximate;

  /// 0–5 health score for this component, or null when there is nothing to
  /// score (no nutrition data for it). The row then shows no dot number.
  final int? score;

  /// Estimated only when this line is a dish with its own per-100g nutrition.
  final int? calories;
}

/// The result card: what the AI saw, how healthy it is, the macros and their
/// per-value editors, the ingredient breakdown and the tastiness verdict.
///
/// This is a `part` of `result_screen.dart`, so it reads the screen's state
/// directly instead of threading a dozen callbacks through a widget — the
/// screen owns the analysis, and every editor here mutates that one result.
extension _ResultCard on _ResultScreenState {
  /// A meal that is already logged is read-only.
  bool get _cardReadOnly => widget.existingMeal != null;

  /// The score shown on the card: the user's override when they set one,
  /// otherwise the computed score — which may be "no score" at all.
  HealthScore get _cardHealth {
    final computed = _computedHealth(_result!);
    final override = _healthOverride;
    return override == null
        ? computed
        : HealthScore(override, computed.reasons);
  }

  HealthScore _computedHealth(NutritionResult r) => HealthScore.of(
    // The name is what lets an unidentified dish go unscored instead of
    // scoring 5/5 for its all-zero macros.
    name: _cardTitle,
    caloriesPer100g: r.caloriesPer100g.toDouble(),
    proteinPer100g: r.proteinPer100g,
    carbsPer100g: r.carbsPer100g,
    fatsPer100g: r.fatsPer100g,
    fiberPer100g: r.fiberPer100g,
    sugarPer100g: r.sugarPer100g,
  );

  /// The dish name shown as the card's title (editable).
  String get _cardTitle {
    final override = _titleOverride;
    if (override != null && override.isNotEmpty) return override;
    final r = _result!;
    return r.dishes.length == 1
        ? r.dishes.first.name
        : '${r.dishes.length} items';
  }

  /// The INGREDIENTS list.
  ///
  /// Preferred source is the AI's own component breakdown. When the server did
  /// not send one, the detected dish *is* the ingredient — that is the honest
  /// fallback: no component names or weights are invented here.
  List<_IngredientLine> get _cardIngredients {
    final r = _result!;
    final lines = <_IngredientLine>[];

    for (final dish in r.dishes) {
      if (dish.ingredients.isNotEmpty) {
        for (final part in dish.ingredients) {
          lines.add(
            _IngredientLine(
              name: part.name,
              grams: part.grams,
              approximate: part.grams <= 0,
              // The model's own score wins; otherwise score the component from
              // the nutrition of the dish it belongs to (the best we know).
              score: part.healthScore ?? _dishScore(dish),
            ),
          );
        }
        continue;
      }

      // No breakdown: a single dish weighs exactly what the photo weighs; on a
      // multi-item photo the total is apportioned by calorie share, which is
      // an estimate and is marked as one.
      final multi = r.dishes.length > 1;
      final share = multi && r.caloriesPer100g > 0
          ? dish.caloriesPer100g / r.caloriesPer100g
          : 1.0;
      final amount =
          dish.volumeMl?.toDouble() ??
          (dish.grams > 0 ? dish.grams : r.grams * share);
      lines.add(
        _IngredientLine(
          name: dish.name,
          grams: amount,
          unit: dish.volumeMl == null ? 'g' : 'ml',
          approximate: dish.grams <= 0 && multi,
          score: _dishScore(dish),
          calories: dish.caloriesPer100g > 0 && amount > 0
              ? (dish.caloriesPer100g * amount / 100).round()
              : null,
        ),
      );
    }
    return lines;
  }

  int? _dishScore(DishItem dish) {
    final score = HealthScore.of(
      name: dish.name,
      caloriesPer100g: dish.caloriesPer100g.toDouble(),
      proteinPer100g: dish.proteinPer100g,
      carbsPer100g: dish.carbsPer100g,
      fatsPer100g: dish.fatsPer100g,
      fiberPer100g: dish.fiberPer100g,
      sugarPer100g: dish.sugarPer100g,
    );
    return score.scored ? score.score : null;
  }

  Tastiness? get _cardTastiness =>
      _tastiness ?? Tastiness.fromId(widget.existingMeal?.tastiness);

  Widget _buildNutritionCard(bool isDark, NutritionResult r) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainer,
        borderRadius: StitchTokens.borderXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _cardReadOnly ? null : _editDishName,
                            child: Text(
                              _cardTitle,
                              style: StitchTokens.headlineMd,
                            ),
                          ),
                        ),
                        if (!_cardReadOnly)
                          SizedBox(
                            width: 40,
                            height: 40,
                            child: IconButton(
                              tooltip: 'Edit meal name',
                              visualDensity: VisualDensity.compact,
                              style: IconButton.styleFrom(
                                minimumSize: const Size(40, 40),
                                maximumSize: const Size(40, 40),
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () {
                                unawaited(Haptics.tap());
                                _editDishName();
                              },
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 17,
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _stripGrams(r.description),
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: !_cardReadOnly,
                label: 'Calories',
                child: InkWell(
                  onTap: _cardReadOnly
                      ? null
                      : () => _editMacroTotal(r, _MacroField.calories),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CalorieReveal(
                        key: _calorieKey,
                        calories: r.calories,
                        protein: r.protein,
                        animate: widget.existingMeal == null,
                        style: StitchTokens.displayLgMobile.copyWith(
                          color: StitchTokens.emberOrange,
                        ),
                      ),
                      Text(
                        'kcal',
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (!_cardReadOnly && !_hasMilkDrinkChoices) ...[
            const SizedBox(height: 16),
            _buildGramAdjuster(isDark),
          ],
          const SizedBox(height: 16),
          _buildMacroGrid(isDark, r),
        ],
      ),
    );
  }

  Widget _buildMacroGrid(bool isDark, NutritionResult result) {
    final nutrients = [
      (
        key: _proteinKey,
        label: 'Protein',
        value: result.protein.round(),
        color: StitchTokens.macroProtein,
        field: _MacroField.protein,
      ),
      (
        key: _carbsKey,
        label: 'Carbs',
        value: result.carbs.round(),
        color: StitchTokens.macroCarbs,
        field: _MacroField.carbs,
      ),
      (
        key: _fatsKey,
        label: 'Fats',
        value: result.fats.round(),
        color: StitchTokens.macroFats,
        field: _MacroField.fats,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = StitchTokens.gutterSm;
        final columns =
            constraints.maxWidth >= 270 &&
            MediaQuery.textScalerOf(context).scale(14) <= 20;
        final tileWidth = columns
            ? (constraints.maxWidth - 2 * spacing) / 3
            : constraints.maxWidth;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final nutrient in nutrients)
              SizedBox(
                width: tileWidth,
                height: 64,
                child: Material(
                  color: StitchTokens.macroTileSurface,
                  borderRadius: StitchTokens.borderLg,
                  child: InkWell(
                    onTap: _cardReadOnly
                        ? null
                        : () {
                            unawaited(Haptics.tap());
                            _editMacroTotal(result, nutrient.field);
                          },
                    borderRadius: StitchTokens.borderLg,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nutrient.label,
                            style: StitchTokens.labelSm.copyWith(
                              color: nutrient.color,
                            ),
                          ),
                          const Spacer(),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: CalorieReveal(
                                    key: nutrient.key,
                                    calories: nutrient.value,
                                    protein: result.protein,
                                    animate: widget.existingMeal == null,
                                    celebrate: false,
                                    haptics: false,
                                    style: StitchTokens.monoLg,
                                  ),
                                ),
                              ),
                              Text('g', style: StitchTokens.monoLg),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildIngredients(bool isDark) {
    final lines = _cardIngredients;
    if (lines.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.existingMeal != null && widget.existingMeal!.items.isEmpty
              ? 'Meal details'
              : 'Detected items',
          style: StitchTokens.titleLg,
        ),
        const SizedBox(height: 8),
        Container(
          decoration: const BoxDecoration(
            color: StitchTokens.cardSurface,
            borderRadius: StitchTokens.borderLg,
          ),
          child: Column(
            children: [
              for (var index = 0; index < lines.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, color: StitchTokens.outlineVariant),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          lines[index].name,
                          style: StitchTokens.titleMd,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (lines[index].grams > 0 ||
                          lines[index].calories != null)
                        Text(
                          _ingredientAmount(lines[index]),
                          style: StitchTokens.monoSm.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String _ingredientAmount(_IngredientLine line) {
    final grams = line.grams > 0
        ? '${line.approximate ? '≈' : ''}${line.grams.round()} ${line.unit}'
        : '';
    final calories = line.calories == null
        ? ''
        : '${grams.isEmpty ? '' : ' · '}${line.calories} kcal';
    return '$grams$calories';
  }

  Widget _buildTastiness(bool isDark) {
    final selected = _cardTastiness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tooltip(
          message: 'What is Tastiness?',
          child: InkWell(
            onTap: _showTastinessInfo,
            child: const Text('How did it taste?', style: StitchTokens.titleLg),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final value in Tastiness.values) ...[
              Expanded(child: _tastinessTile(value, selected == value)),
              if (value != Tastiness.values.last) const SizedBox(width: 8),
            ],
          ],
        ),
      ],
    );
  }

  Widget _tastinessTile(Tastiness value, bool selected) {
    final icon = switch (value) {
      Tastiness.delicious => Icons.sentiment_very_satisfied_rounded,
      Tastiness.okay => Icons.sentiment_satisfied_rounded,
      Tastiness.bland => Icons.sentiment_dissatisfied_rounded,
    };
    return Semantics(
      button: !_cardReadOnly,
      selected: selected,
      child: Material(
        color: StitchTokens.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: StitchTokens.borderLg,
          side: BorderSide(
            color: selected
                ? StitchTokens.emberOrange
                : StitchTokens.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: InkWell(
          onTap: _cardReadOnly ? null : () => _setTastiness(value),
          borderRadius: StitchTokens.borderLg,
          child: SizedBox(
            height: 62,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected
                      ? StitchTokens.onPrimaryContainer
                      : StitchTokens.onSurfaceVariant,
                ),
                const SizedBox(height: 3),
                Text(
                  value.label,
                  style: StitchTokens.labelSm.copyWith(
                    color: selected
                        ? StitchTokens.onPrimaryContainer
                        : StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Rename the dish. Kept session-only: it labels this analysis (and the
  /// meal if logged), it does not retrain anything.
  Future<void> _editDishName() async {
    final controller = TextEditingController(text: _cardTitle);
    ModalRoute<dynamic>? dialogRoute;
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) {
        dialogRoute = ModalRoute.of(ctx);
        return AlertDialog(
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? MacroSnapTheme.cardDark
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Dish name'),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onSubmitted: (value) => Navigator.pop(ctx, value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    await dialogRoute?.completed;
    controller.dispose();
    final title = saved?.trim();
    if (title == null || title.isEmpty || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    _rebuild(() => _titleOverride = title);
  }

  /// Override the computed health score, with the reasons shown so the number
  /// is explained rather than asserted.
  Future<void> _editHealthScore() async {
    final health = _cardHealth;
    var chosen = health.score;
    final saved = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? MacroSnapTheme.cardDark
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Health Score'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                health.reasons.isEmpty
                    ? 'Computed from protein, fibre, sugar, fat and calorie '
                          'density.'
                    : 'Computed from: ${health.reasons.join(', ').toLowerCase()}.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: MacroSnapTheme.textSecondary(context),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  for (var i = 0; i <= HealthScore.max; i++)
                    ChoiceChip(
                      label: Text(
                        '$i',
                        style: TextStyle(
                          color: chosen == i
                              ? Theme.of(ctx).colorScheme.onPrimaryContainer
                              : Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      selected: chosen == i,
                      onSelected: (_) => setDialogState(() => chosen = i),
                      showCheckmark: false,
                      selectedColor: Theme.of(ctx).brightness == Brightness.dark
                          ? MacroSnapTheme.neonOrange
                          : Theme.of(ctx).colorScheme.primaryContainer,
                      backgroundColor: Theme.of(
                        ctx,
                      ).colorScheme.surfaceContainerLow,
                      side: BorderSide.none,
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, chosen),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved == null || !mounted) return;
    unawaited(HapticFeedback.selectionClick());
    _rebuild(() => _healthOverride = saved);
  }

  /// Edit one macro total. The value is entered as the total on the card (what
  /// the user is looking at), then converted back to per-100 g through the
  /// serving weight, so the gram adjuster keeps working afterwards.
  Future<void> _editMacroTotal(NutritionResult r, _MacroField field) async {
    final current = switch (field) {
      _MacroField.calories => '${r.calories}',
      _MacroField.protein => r.protein.toStringAsFixed(1),
      _MacroField.carbs => r.carbs.toStringAsFixed(1),
      _MacroField.fats => r.fats.toStringAsFixed(1),
    };
    final label = switch (field) {
      _MacroField.calories => 'Calories (kcal)',
      _MacroField.protein => 'Protein (g)',
      _MacroField.carbs => 'Carbs (g)',
      _MacroField.fats => 'Fats (g)',
    };
    final controller = TextEditingController(text: current);
    ModalRoute<dynamic>? dialogRoute;
    final saved = await showDialog<double>(
      context: context,
      builder: (ctx) {
        dialogRoute = ModalRoute.of(ctx);
        return AlertDialog(
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? MacroSnapTheme.cardDark
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text('Edit ${label.split(' ').first}'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onSubmitted: (value) =>
                Navigator.pop(ctx, double.tryParse(value.trim())),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, double.tryParse(controller.text.trim())),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    await dialogRoute?.completed;
    controller.dispose();
    if (saved == null || saved < 0 || !mounted) return;
    _applyMacroEdit(field, saved);
  }

  void _showTastinessInfo() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? MacroSnapTheme.cardDark
            : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('What is Tastiness?'),
        content: Text(
          'Your own verdict on the meal. It is saved with the meal you log, '
          'so you can look back at what you actually enjoyed eating.\n\n'
          'It never affects your streak, your badges or your targets.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: MacroSnapTheme.textSecondary(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}
