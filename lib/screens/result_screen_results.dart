part of 'result_screen.dart';

// Split out of result_screen.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _ResultResults on _ResultScreenState {
  Widget _buildResults(bool isDark) {
    final r = _result!;
    final hasMultiDish = r.dishes.length > 1;
    final health = _cardHealth;
    final scoreColor = health.score >= 4
        ? StitchTokens.success
        : health.score >= 3
        ? StitchTokens.macroCarbs
        : StitchTokens.emberOrange;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        children: [
          FadeTransition(
            opacity: _fadeAnim,
            child: Stack(
              children: [
                widget.existingMeal == null
                    ? Hero(
                        tag: 'food_image_${widget.imagePath}',
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.file(
                            File(widget.imagePath),
                            height: 208,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            // The photo lives in the OS temp dir; if Android has
                            // cleared it, show a neutral block instead of throwing
                            // a FileImage error into the widget tree.
                            errorBuilder: (_, _, _) => Container(
                              height: 208,
                              width: double.infinity,
                              color: StitchTokens.surfaceContainerLow,
                              child: Icon(
                                Icons.image_not_supported_outlined,
                                color: MacroSnapTheme.textTertiary(context),
                              ),
                            ),
                          ),
                        ),
                      )
                    : _buildMealPlaceholder(),
                if (health.scored || widget.existingMeal == null)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Row(
                      children: [
                        if (widget.existingMeal == null)
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: StitchTokens.surfaceContainerLowest,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 14,
                                      color: StitchTokens.emberOrange,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'AI confidence ${(r.confidence * 100).round()}%',
                                        style: StitchTokens.labelSm.copyWith(
                                          color: StitchTokens.onSurface,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        if (widget.existingMeal == null && health.scored)
                          const SizedBox(width: 8),
                        if (health.scored)
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: InkWell(
                                onTap: _cardReadOnly
                                    ? null
                                    : () {
                                        unawaited(Haptics.tap());
                                        _editHealthScore();
                                      },
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: StitchTokens.surfaceContainerLowest,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '✦ Score ${health.score}/${HealthScore.max}',
                                    style: StitchTokens.labelSm.copyWith(
                                      color: scoreColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Low confidence warning banner (like Cal AI / MyFitnessPal)
          if (_showLowConfidenceWarning && widget.existingMeal == null)
            _buildLowConfidenceBanner(isDark),

          SlideTransition(
            position: _slideAnim,
            child: Column(
              children: [
                if (_showPerDish && hasMultiDish)
                  ...r.dishes.map(
                    (d) => _buildDishCard(
                      isDark,
                      d,
                      d.volumeMl ?? (d.grams > 0 ? d.grams.round() : r.grams),
                    ),
                  ),
                if (_milkDrinkChoices.isNotEmpty) ...[
                  for (final entry in _milkDrinkChoices.entries) ...[
                    _buildMilkDrinkChoiceCard(entry.key, entry.value),
                    const SizedBox(height: 12),
                  ],
                ],
                _buildNutritionCard(isDark, r),
                if (widget.existingMeal == null && r.dishes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildDetectedItems(r.dishes),
                ],
                const SizedBox(height: 16),
                _buildTastiness(isDark),
                const SizedBox(height: 16),
                _buildIngredients(isDark),
                const SizedBox(height: 12),
                if (hasMultiDish) ...[
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () {
                      unawaited(Haptics.tap());
                      _rebuild(() => _showPerDish = !_showPerDish);
                    },
                    icon: Icon(
                      _showPerDish
                          ? Icons.view_agenda_rounded
                          : Icons.dashboard_rounded,
                    ),
                    label: Text(_showPerDish ? 'Show totals' : 'Show per dish'),
                  ),
                ],
                const SizedBox(height: 16),
                SlideTransition(
                  position:
                      Tween<Offset>(
                        begin: const Offset(0, 0.3),
                        end: Offset.zero,
                      ).animate(
                        CurvedAnimation(
                          parent: _animController,
                          curve: const Interval(
                            0.3,
                            1.0,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                      ),
                  child: StitchSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nutrition Details',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1A1A1A),
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Calories, protein, carbs and fats are already the
                        // four highlighted cards at the top of this screen —
                        // repeating them here read like two different meals.
                        // This list keeps only what the cards do not show.
                        NutrientRow(
                          'Sugar',
                          r.sugar,
                          'g',
                          const Color(0xFFDB2777),
                          isDark,
                        ),
                        NutrientRow(
                          'Fiber',
                          r.fiber,
                          'g',
                          MacroSnapTheme.greenText(context),
                          isDark,
                        ),
                      ],
                    ),
                  ),
                ),
                if (r.description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 0.3),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: _animController,
                            curve: const Interval(
                              0.5,
                              1.0,
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                        ),
                    child: StitchSurface(
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: MacroSnapTheme.neonGreen.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              widget.existingMeal == null
                                  ? Icons.auto_awesome_rounded
                                  : Icons.description_outlined,
                              color: MacroSnapTheme.accentText(
                                context,
                                MacroSnapTheme.neonGreen,
                              ),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.existingMeal == null
                                      ? 'AI Breakdown (${r.dishes.length} item${r.dishes.length > 1 ? 's' : ''})'
                                      : 'Meal Description',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF1A1A1A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.existingMeal == null
                                      ? '${(r.confidence * 100).round()}% confidence · ${_stripGrams(r.description)}'
                                      : _stripGrams(r.description),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: MacroSnapTheme.textTertiary(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectedItems(List<DishItem> dishes) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('Detected items', style: StitchTokens.titleLg),
                ),
                Text(
                  'Tap edit to fix',
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          for (var index = 0; index < dishes.length; index++) ...[
            if (index > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: StitchTokens.outlineVariant,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dishes[index].name,
                          softWrap: true,
                          style: StitchTokens.bodyMd.copyWith(
                            color: StitchTokens.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${dishes[index].volumeMl ?? (dishes[index].grams > 0 ? dishes[index].grams.round() : _result!.grams)} ${dishes[index].volumeMl == null ? 'g' : 'ml'} · ${(dishes[index].caloriesPer100g * (dishes[index].volumeMl ?? (dishes[index].grams > 0 ? dishes[index].grams.round() : _result!.grams)) / 100).round()} kcal',
                          style: StitchTokens.monoSm.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: IconButton.filledTonal(
                      tooltip: 'Edit ${dishes[index].name} and recheck photo',
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(
                        backgroundColor: StitchTokens.surfaceContainerHigh,
                        foregroundColor: StitchTokens.onSurfaceVariant,
                        minimumSize: const Size(40, 40),
                        maximumSize: const Size(40, 40),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: StitchTokens.borderSm,
                        ),
                      ),
                      onPressed: () {
                        unawaited(Haptics.tap());
                        _editItemName(index, dishes[index]);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMilkDrinkChoiceCard(int index, MilkDrinkChoice choice) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Which drink is it?', style: StitchTokens.titleLg),
          const SizedBox(height: 4),
          Text(
            'Hot milk drinks can look alike. Choose the closest match.',
            style: StitchTokens.bodyMd.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < MilkDrinkKind.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _milkDrinkOption(
                    index,
                    choice,
                    MilkDrinkKind.values[i],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.local_cafe_rounded,
                size: 20,
                color: StitchTokens.emberOrange,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      choice.withSugar ? 'With sugar' : 'Without added sugar',
                      style: StitchTokens.titleMd,
                    ),
                    Text(
                      'Added sugar changes the estimate',
                      style: StitchTokens.labelSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: choice.withSugar,
                activeThumbColor: StitchTokens.emberOrange,
                onChanged: (value) => _setMilkDrinkChoice(
                  index,
                  choice.copyWith(withSugar: value),
                ),
              ),
            ],
          ),
          const Divider(height: 18, color: StitchTokens.outlineVariant),
          Row(
            children: [
              Expanded(
                child: Text('Drink amount', style: StitchTokens.titleMd),
              ),
              _drinkVolumeButton(
                label: 'Decrease drink amount',
                icon: Icons.remove_rounded,
                onTap: choice.volumeMl > 10
                    ? () => _setMilkDrinkChoice(
                        index,
                        choice.copyWith(volumeMl: choice.volumeMl - 10),
                      )
                    : null,
              ),
              Semantics(
                button: true,
                label: 'Drink volume: ${choice.volumeMl} millilitres',
                child: InkWell(
                  onTap: () => _editMilkDrinkVolume(index, choice),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '${choice.volumeMl} ml',
                      style: StitchTokens.monoLg,
                    ),
                  ),
                ),
              ),
              _drinkVolumeButton(
                label: 'Increase drink amount',
                icon: Icons.add_rounded,
                onTap: choice.volumeMl < 2000
                    ? () => _setMilkDrinkChoice(
                        index,
                        choice.copyWith(volumeMl: choice.volumeMl + 10),
                      )
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Estimated per 100 ml. Milk, recipes and Boost brands vary. This change uses no extra AI scan.',
            style: StitchTokens.labelSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _milkDrinkOption(
    int index,
    MilkDrinkChoice choice,
    MilkDrinkKind kind,
  ) {
    final selected = choice.kind == kind;
    return Semantics(
      button: true,
      selected: selected,
      label: MilkDrinkEstimate.label(kind),
      child: Material(
        color: StitchTokens.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: StitchTokens.borderMd,
          side: BorderSide(
            color: selected
                ? StitchTokens.emberOrange
                : StitchTokens.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: InkWell(
          onTap: selected
              ? null
              : () => _setMilkDrinkChoice(index, choice.copyWith(kind: kind)),
          borderRadius: StitchTokens.borderMd,
          child: Container(
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: StitchTokens.borderMd,
              border: Border.all(
                color: selected
                    ? StitchTokens.emberOrange
                    : StitchTokens.outlineVariant,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Text(
              MilkDrinkEstimate.label(kind),
              style: StitchTokens.labelLg.copyWith(
                color: selected
                    ? StitchTokens.emberOrange
                    : StitchTokens.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _drinkVolumeButton({
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
  }) => Semantics(
    button: onTap != null,
    label: label,
    child: InkWell(
      onTap: onTap == null
          ? null
          : () {
              unawaited(Haptics.tap());
              onTap();
            },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: StitchTokens.surfaceContainerHigh,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null
              ? StitchTokens.onSurfaceVariant
              : StitchTokens.onSurface,
        ),
      ),
    ),
  );

  Future<void> _editMilkDrinkVolume(int index, MilkDrinkChoice choice) async {
    final entered = await showDialog<int>(
      context: context,
      builder: (ctx) => _GramKeypadDialog(
        initial: choice.volumeMl,
        unitLabel: 'ml',
        minimumValue: 10,
        maximumValue: 2000,
      ),
    );
    if (entered == null || !mounted) return;
    _setMilkDrinkChoice(index, choice.copyWith(volumeMl: entered));
  }

  Widget _buildLogBar(NutritionResult result) {
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: GradientButton(
        label: 'Log meal to today',
        icon: Icons.check_circle_outline_rounded,
        loading: _loggingMeal,
        onPressed: () => _logScannedMeal(result),
      ),
    );
  }

  Future<void> _logScannedMeal(NutritionResult r) async {
    if (_loggingMeal) return;
    _rebuild(() => _loggingMeal = true);
    try {
      unawaited(Haptics.medium());
      final id = const Uuid().v4();
      final loggedAt = DateTime.now();
      // Keep the photo for the next 24 hours so the
      // logged meal card and the history can show what
      // was actually scanned. The file the scanner
      // handed us lives in the OS temp directory and is
      // deleted when this screen goes away, so it is
      // copied before the meal is recorded — and the
      // copy is stamped with the log time, which is
      // what its 24 hours are measured from.
      // Prefer the copy taken when this screen
      // opened (it cannot have been swept from the OS
      // temp dir); fall back to copying the temp file
      // now for a screen that predates the stage.
      final staged = _stagedImagePath;
      final claimed = staged == null
          ? null
          : await MealImageStore.instance.claim(mealId: id, stagedPath: staged);
      final keptImage =
          claimed ??
          await MealImageStore.instance.save(
            mealId: id,
            sourcePath: widget.imagePath,
            at: loggedAt,
          );
      // The stage is either the meal's photo now or it is
      // useless; either way it must not stay behind.
      if (staged != null && claimed == null) {
        unawaited(MealImageStore.instance.remove(staged));
      }
      _stagedImagePath = null;
      if (keptImage == null) {
        logError(
          'ResultScreen.log (meal photo)',
          StateError('could not keep the scan photo for $id'),
          StackTrace.current,
        );
      }
      // The name the user sees (possibly renamed) is
      // the name that gets logged, so the meal list and
      // the card never disagree.
      await MealStore.instance.add(
        MealRecord(
          id: id,
          date: loggedAt,
          name: _cardTitle,
          category: '',
          calories: r.calories,
          protein: r.protein,
          carbs: r.carbs,
          fats: r.fats,
          fiber: r.fiber,
          serving: r.description,
          // The scan's per-item breakdown rides on
          // the record, so reopening this meal later
          // shows item names, gram weights and the
          // per-dish cards exactly as the scan did.
          items: [
            for (final d in r.dishes)
              MealItem(
                name: d.name,
                serving: d.portionDescription,
                grams: d.grams,
                calories: d.caloriesPer100g,
                protein: d.proteinPer100g,
                carbs: d.carbsPer100g,
                fats: d.fatsPer100g,
                fiber: d.fiberPer100g,
                ingredients: [
                  for (final i in d.ingredients)
                    MealIngredient(name: i.name, grams: i.grams),
                ],
              ),
          ],
          servingGrams: r.dishes.any((d) => d.volumeMl != null)
              ? r.dishes
                    .fold<int>(
                      0,
                      (sum, dish) =>
                          sum +
                          (dish.volumeMl ??
                              (dish.grams > 0 ? dish.grams.round() : 0)),
                    )
                    .clamp(5, 3000)
                    .toInt()
              : r.grams,
          tastiness: _cardTastiness?.id,
          imagePath: keptImage,
        ),
      );
      // Ambiguous drinks are added to Recent Foods only after the user has
      // confirmed the type, sugar and volume and then logged the meal.
      for (final dish in r.dishes) {
        final volume = dish.volumeMl;
        if (volume == null) continue;
        await RecentFoodService.instance.add(
          RecentFood(
            id: id,
            name: dish.name,
            calories: (dish.caloriesPer100g * volume / 100).round(),
            protein: dish.proteinPer100g * volume / 100,
            carbs: dish.carbsPer100g * volume / 100,
            fats: dish.fatsPer100g * volume / 100,
            fiber: dish.fiberPer100g * volume / 100,
            serving: dish.portionDescription,
            scannedAt: loggedAt,
          ),
        );
        break;
      }
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        // This action navigates home, so the confirmation
        // goes through the app-level messenger — every
        // save in the app says so, including this one.
        showSavedOnApp(message: 'Meal saved');
      }
    } catch (error, stack) {
      logError('ResultScreen.log', error, stack);
      if (mounted) showSaveFailed(context);
    } finally {
      if (mounted) _rebuild(() => _loggingMeal = false);
    }
  }

  /// Low confidence warning banner — shown when AI couldn't identify food.
  /// Offers retry (same photo) and manual entry options.
  Widget _buildLowConfidenceBanner(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A1A00) : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: MacroSnapTheme.neonOrange.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonOrange.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.help_outline_rounded,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonOrange,
                  ),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Food not identified clearly',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Tips
          Text(
            'The AI couldn\'t identify this food clearly. It won\'t be added to your food log, but this AI attempt uses one of today\'s Pro scans.',
            style: TextStyle(
              fontSize: 13,
              color: MacroSnapTheme.textSecondary(context),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          // Action buttons
          Row(
            children: [
              // Retry button
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _retryScan,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Retry Photo',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MacroSnapTheme.accentText(
                      context,
                      MacroSnapTheme.neonOrange,
                    ),
                    side: BorderSide(
                      color: MacroSnapTheme.neonOrange.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Manual entry button
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _showManualEntryDialog(isDark),
                  icon: const Icon(Icons.edit_rounded, size: 18),
                  label: const Text(
                    'Enter Manually',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: MacroSnapTheme.neonOrange,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Total-serving gram adjuster. Defaults to 100 g; the user can raise or
  /// lower it and every item's nutrients rescale from their per-100g values.
  ///
  /// The grams value itself is tappable: tapping it opens a numeric keypad so
  /// the user can type an exact weight (e.g. 120 g) and commit it with Enter.
  /// Every macro then recomputes from the new total, the same way the +/- and
  /// the Edit sheet do.
  Widget _buildGramAdjuster(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainerHigh,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Serving weight',
              style: StitchTokens.labelLg.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ),
          _gramStepButton(
            label: 'Decrease serving size',
            icon: Icons.remove_rounded,
            onTap: () => _setGrams(_grams > 5 ? _grams - 5 : 5),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Serving size in grams: $_grams',
            child: InkWell(
              onTap: () => _editTotalGrams(isDark),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text('$_grams g', style: StitchTokens.monoLg),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _gramStepButton(
            label: 'Increase serving size',
            icon: Icons.add_rounded,
            onTap: () => _setGrams(_grams < 1000 ? _grams + 5 : 1000),
          ),
        ],
      ),
    );
  }

  Widget _gramStepButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: () {
          unawaited(Haptics.medium());
          onTap();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: StitchTokens.surfaceContainerLow,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 18, color: StitchTokens.onSurface),
        ),
      ),
    );
  }

  /// Opens the numeric keypad so the user can type the total serving weight.
  /// On Enter, the new total is committed and every macro is recomputed from
  /// its per-100 g value, including the dish cards and the ingredients list.
  Future<void> _editTotalGrams(bool isDark) async {
    final entered = await showDialog<int>(
      context: context,
      builder: (ctx) => _GramKeypadDialog(initial: _grams),
    );
    if (entered == null || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    _setGrams(entered);
  }
}

/// A small numeric keypad so the user can type a serving weight in grams.
/// This is the tap-to-edit path for the Total Serving card: the user taps the
/// grams value, gets a visible keypad, types a number, and commits it with the
/// Enter button ("Save").
class _GramKeypadDialog extends StatefulWidget {
  final int initial;
  final String unitLabel;
  final int minimumValue;
  final int maximumValue;

  const _GramKeypadDialog({
    required this.initial,
    this.unitLabel = 'g',
    this.minimumValue = 1,
    this.maximumValue = 10000,
  });

  @override
  State<_GramKeypadDialog> createState() => _GramKeypadDialogState();
}

class _GramKeypadDialogState extends State<_GramKeypadDialog> {
  late final TextEditingController _ctrl;

  /// True until the first keypress. The field starts showing the current
  /// weight, and the first digit typed REPLACES it — otherwise typing "120"
  /// into a field holding "100" silently produced 100120, which is why the
  /// keypad looked like it was not working.
  bool _freshInput = true;

  /// Shown under the number when Save is refused, instead of the old silent
  /// "reset to 0 and do nothing" (which read as a broken Save button).
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial.toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _append(String digit) {
    // Everything happens inside one setState: the preview above the keypad
    // renders [_ctrl.text], and a bare controller write does not rebuild this
    // dialog, so digits used to land in a buffer nobody could see.
    setState(() {
      _error = null;
      if (_freshInput) {
        _ctrl.text = '';
        _freshInput = false;
      }
      final raw = _ctrl.text;
      if (digit == '.') {
        if (raw.contains('.')) return;
        _ctrl.text = raw.isEmpty ? '0.' : '$raw.';
      } else {
        // "0" is a placeholder, not a digit: 0 then 5 is 5, not 05.
        final base = raw == '0' ? '' : raw;
        // 10,000 needs five digits; longer input is rejected here rather than
        // silently dropped on Save.
        if (base.replaceAll('.', '').length >= 5) return;
        _ctrl.text = '$base$digit';
      }
      _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    });
  }

  void _backspace() {
    // This used to call trimRight(), which strips whitespace — so it removed
    // nothing at all and the ⌫ key did nothing.
    setState(() {
      _error = null;
      _freshInput = false;
      if (_ctrl.text.isEmpty) return;
      _ctrl.text = _ctrl.text.substring(0, _ctrl.text.length - 1);
      _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    });
  }

  /// Empties the field. The preview shows "0" for an empty entry.
  void _clear() {
    setState(() {
      _error = null;
      _freshInput = false;
      _ctrl.text = '';
      _ctrl.selection = const TextSelection.collapsed(offset: 0);
    });
  }

  static const _inputMaxLength = 6;

  int? _commit() {
    // A pasted or manually entered value longer than the cap is reduced to
    // the first _inputMaxLength characters so the parser and the 40-sp preview
    // never see an absurdly long string.
    if (_ctrl.text.length > _inputMaxLength) {
      _ctrl.text = _ctrl.text.substring(0, _inputMaxLength);
    }
    final text = _ctrl.text.trim();
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed == null) {
      final doubleParsed = double.tryParse(text);
      if (doubleParsed == null) return null;
      if (doubleParsed < widget.minimumValue ||
          doubleParsed > widget.maximumValue) {
        return null;
      }
      return doubleParsed.round();
    }
    if (parsed < widget.minimumValue || parsed > widget.maximumValue) {
      return null;
    }
    return parsed;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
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
          Text(
            widget.unitLabel == 'ml'
                ? 'Edit drink amount'
                : 'Edit serving size',
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Big read-only preview of what the user is typing.
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: isDark
                  ? MacroSnapTheme.neonGreen.withValues(alpha: 0.06)
                  : MacroSnapTheme.neonGreen.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: MacroSnapTheme.neonGreen.withValues(alpha: 0.25),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _ctrl.text.isEmpty ? '0' : _ctrl.text,
                style: TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  letterSpacing: -1.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.unitLabel == 'ml' ? 'millilitres' : 'grams',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: MacroSnapTheme.accentText(
                  context,
                  MacroSnapTheme.neonPink,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          // Numeric keypad.
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final digit in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                _KeypadButton(
                  label: digit,
                  onTap: () {
                    _append(digit);
                    HapticFeedback.selectionClick();
                  },
                ),
              _KeypadButton(
                label: '.',
                onTap: () {
                  _append('.');
                  HapticFeedback.selectionClick();
                },
              ),
              _KeypadButton(
                label: '0',
                onTap: () {
                  _append('0');
                  HapticFeedback.selectionClick();
                },
              ),
              _KeypadButton(
                label: '⌫',
                onTap: () {
                  _backspace();
                  HapticFeedback.selectionClick();
                },
              ),
              _KeypadButton(
                label: 'Clear',
                onTap: () {
                  _clear();
                  HapticFeedback.selectionClick();
                },
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = _commit();
            if (value == null) {
              // Say why nothing happened instead of clearing the field and
              // closing over nothing (what the Save button used to do).
              setState(
                () => _error =
                    'Enter an amount between ${widget.minimumValue} and ${widget.maximumValue} ${widget.unitLabel}.',
              );
              HapticFeedback.selectionClick();
              return;
            }
            HapticFeedback.mediumImpact();
            Navigator.pop(context, value);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _KeypadButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isAction = label == 'Clear' || label == '⌫';
    return SizedBox(
      width: 64,
      height: 54,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: isAction
              ? MacroSnapTheme.textTertiary(context).withValues(alpha: 0.10)
              : MacroSnapTheme.neonGreen,
          foregroundColor: isAction
              ? MacroSnapTheme.textTertiary(context)
              : Colors.black,
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 0),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}

/// Marks a tappable widget for a11y while keeping one clear visual tap target.
class SemanticTapTarget extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;

  const SemanticTapTarget({
    super.key,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Edit total serving weight in grams',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: child,
      ),
    );
  }
}
