part of 'result_screen.dart';

/// Which total a macro tile edits.
enum _MacroField { calories, protein, carbs, fats }

/// One row of the INGREDIENTS list.
class _IngredientLine {
  const _IngredientLine({
    required this.name,
    required this.grams,
    required this.approximate,
    required this.score,
    this.calories,
  });

  final String name;

  /// 0 when the weight is genuinely unknown — the row then shows no grams
  /// rather than an invented number.
  final double grams;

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
      final grams = dish.grams > 0 ? dish.grams : r.grams * share;
      lines.add(
        _IngredientLine(
          name: dish.name,
          grams: grams,
          approximate: dish.grams <= 0 && multi,
          score: _dishScore(dish),
          calories: dish.caloriesPer100g > 0 && grams > 0
              ? (dish.caloriesPer100g * grams / 100).round()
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
    final health = _cardHealth;
    return StitchSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _cardTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    letterSpacing: -0.4,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
              ),
              if (!_cardReadOnly)
                EditPencil(
                  onTap: _editDishName,
                  semanticLabel: 'Edit dish name',
                ),
            ],
          ),
          const SizedBox(height: 6),
          HealthScorePill(
            score: health.scored ? health.score : null,
            max: HealthScore.max,
            label: health.label,
            onEdit: _cardReadOnly ? null : _editHealthScore,
          ),
          const SizedBox(height: 16),
          CalorieReveal(
            key: _calorieKey,
            calories: r.calories,
            protein: r.protein,
            animate: widget.existingMeal == null,
            style: StitchTokens.displayLgMobile.copyWith(
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          if (_cardReadOnly)
            const Text('kcal', style: StitchTokens.labelLg)
          else
            TextButton(
              onPressed: () => _editMacroTotal(r, _MacroField.calories),
              child: const Text('kcal'),
            ),
          if (!_cardReadOnly) _buildGramAdjuster(isDark),
          const SizedBox(height: StitchTokens.gutterMd),
          _buildMacroGrid(isDark, r),
          const SizedBox(height: StitchTokens.gutterLg),
          _buildIngredients(isDark),
          const SizedBox(height: StitchTokens.gutterLg),
          _buildTastiness(isDark),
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
        icon: Icons.fitness_center_rounded,
        field: _MacroField.protein,
      ),
      (
        key: _carbsKey,
        label: 'Carbs',
        value: result.carbs.round(),
        color: StitchTokens.macroCarbs,
        icon: Icons.grain_rounded,
        field: _MacroField.carbs,
      ),
      (
        key: _fatsKey,
        label: 'Fats',
        value: result.fats.round(),
        color: StitchTokens.macroFats,
        icon: Icons.water_drop_rounded,
        field: _MacroField.fats,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final useColumns =
            constraints.maxWidth >= 240 &&
            MediaQuery.textScalerOf(context).scale(14) <= 20;
        const spacing = StitchTokens.gutterSm;
        final tileWidth = useColumns
            ? (constraints.maxWidth - 2 * spacing) / 3
            : constraints.maxWidth;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final nutrient in nutrients)
              SizedBox(
                width: tileWidth,
                child: NutritionTile(
                  label: nutrient.label,
                  value: '${nutrient.value}',
                  unit: 'g',
                  color: nutrient.color,
                  icon: nutrient.icon,
                  onEdit: _cardReadOnly
                      ? null
                      : () => _editMacroTotal(result, nutrient.field),
                  valueWidget: CalorieReveal(
                    key: nutrient.key,
                    calories: nutrient.value,
                    protein: result.protein,
                    animate: widget.existingMeal == null,
                    celebrate: false,
                    haptics: false,
                    style: StitchTokens.numberSm.copyWith(
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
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
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.9,
            color: MacroSnapTheme.textTertiary(context),
          ),
        ),
        const SizedBox(height: 8),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    // Wrap instead of cutting: a long ingredient name takes a
                    // second line rather than vanishing past '…'.
                    line.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    ),
                  ),
                ),
                if (line.grams > 0) ...[
                  Text(
                    '${line.approximate ? '≈' : ''}${line.grams.round()}g'
                    '${line.calories == null ? '' : ' · ${line.calories} kcal'}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: MacroSnapTheme.textSecondary(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                _buildIngredientScore(line.score),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildIngredientScore(int? score) {
    // No data for this component: an explicit dash, not an invented number.
    if (score == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: MacroSnapTheme.textTertiary(context),
                width: 1.2,
              ),
            ),
            child: Text(
              '—',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: MacroSnapTheme.textTertiary(context),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      );
    }
    final color = score >= 5
        ? MacroSnapTheme.successGreen
        : score >= 4
        ? MacroSnapTheme.neonGreen
        : score >= 3
        ? MacroSnapTheme.neonYellow
        : MacroSnapTheme.neonRed;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 1.4),
          ),
          child: Text(
            '$score',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: MacroSnapTheme.accentText(context, color),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ],
    );
  }

  Widget _buildTastiness(bool isDark) {
    final selected = _cardTastiness;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'How did it taste?',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: _showTastinessInfo,
              tooltip: 'What is Tastiness?',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 32),
              icon: Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: MacroSnapTheme.textTertiary(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in Tastiness.values)
              _buildTastinessPill(value, selected == value),
          ],
        ),
      ],
    );
  }

  Widget _buildTastinessPill(Tastiness value, bool selected) {
    const accent = StitchTokens.primary;
    final icon = switch (value) {
      Tastiness.delicious => Icons.sentiment_very_satisfied_rounded,
      Tastiness.okay => Icons.sentiment_satisfied_rounded,
      Tastiness.bland => Icons.sentiment_dissatisfied_rounded,
    };
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: selected ? accent.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? accent : MacroSnapTheme.borderSubtle(context),
          width: selected ? 1.4 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: selected ? accent : MacroSnapTheme.textSecondary(context),
          ),
          const SizedBox(width: 6),
          Text(
            value.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? accent : MacroSnapTheme.textSecondary(context),
            ),
          ),
        ],
      ),
    );
    if (_cardReadOnly) return pill;
    return Semantics(
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _setTastiness(value),
        child: pill,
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
                      selectedColor: Theme.of(ctx).colorScheme.primaryContainer,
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
