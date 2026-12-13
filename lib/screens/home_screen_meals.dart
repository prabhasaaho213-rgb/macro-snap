part of 'home_screen.dart';

// Split out of home_screen.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HomeMeals on _HomeScreenState {
  // ─── STITCH QUICK ACTIONS ──────────────────────────────────
  Widget _buildQuickActions(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Stitch's four-column grid fills the 20dp page margins evenly.
          const spacing = 8.0;
          const tileCount = 4;
          final tileWidth =
              ((constraints.maxWidth - spacing * (tileCount - 1)) / tileCount)
                  .toDouble();
          return Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _quickAction(
                  Icons.camera_alt_rounded,
                  'Snap',
                  StitchTokens.emberOrange,
                  isDark,
                  () {
                    // Switch to the Scan TAB instead of pushing a second
                    // ScanScreen on top of the shell. Two live ScanScreens
                    // meant two CameraControllers fighting for the same
                    // hardware — the whole app came back black when the
                    // pushed copy was closed. The tab already exists and
                    // resumes its paused preview instantly.
                    _refresh();
                    openShellTab(1);
                  },
                  width: tileWidth,
                ),
                const SizedBox(width: spacing),
                // Analysis replaced the Barcode tile: one tap now opens a
                // summary of EVERY activity (food, habits, water, steps,
                // weight) instead of a single-item lookup. Barcode
                // scanning itself is untouched — it still lives on the
                // Scan tab and in manual entry.
                _quickAction(
                  Icons.insights_rounded,
                  'Analysis',
                  StitchTokens.secondary,
                  isDark,
                  () {
                    Navigator.push(
                      context,
                      habitFlowRoute(const ActivityAnalysisScreen()),
                    );
                  },
                  width: tileWidth,
                ),
                const SizedBox(width: spacing),
                _quickAction(
                  Icons.restaurant_menu_rounded,
                  'Diet',
                  StitchTokens.primary,
                  isDark,
                  () async {
                    await DietPlanService.instance.load();
                    if (context.mounted) {
                      Navigator.push(
                        context,
                        habitFlowRoute(const DietPlanScreen()),
                      );
                    }
                  },
                  width: tileWidth,
                ),
                const SizedBox(width: spacing),
                // The leaderboard lives here and nowhere else: it is a
                // "how am I doing" page you reach from Home, not a fifth
                // tab competing with Home, Scan, Habits and Health.
                _quickAction(
                  Icons.emoji_events_rounded,
                  'Rank',
                  StitchTokens.macroCarbs,
                  isDark,
                  () {
                    Navigator.push(
                      context,
                      habitFlowRoute(const LeaderboardScreen()),
                    );
                  },
                  width: tileWidth,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _quickAction(
    IconData icon,
    String label,
    Color color,
    bool isDark,
    VoidCallback onTap, {
    required double width,
  }) {
    // An explicit width, not intrinsic: sizing the tile to its label made every
    // action a different width ("Snap" narrow) with the icon floating in a
    // skinny pill and the label spilling past the tile edges — which is what
    // made the row look broken. The caller passes one width for all of them, so
    // every tile is identical and the label ellipsises instead of overflowing.
    return ScaleOnPress(
      // Tap feedback for every quick action (Snap, Analysis, Diet, Rank).
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      scaleAmount: 0.93,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: const BoxDecoration(
          color: StitchTokens.cardSurface,
          borderRadius: StitchTokens.borderMd,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: StitchTokens.labelSm.copyWith(
                color: label == 'Snap'
                    ? StitchTokens.onSurface
                    : StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TODAY'S MISSION (Meals as Habitly-style missions) ──────
  Widget _buildRecentMeals(BuildContext context) {
    final meals = MealStore.instance.todayMeals;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowSpacing: 4,
            children: [
              Text("Today's meals", style: StitchTokens.titleLg),
              Text(
                '${meals.length} logged',
                style: StitchTokens.labelSm.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (meals.isEmpty)
            _buildNoMealsYet()
          else
            ...meals.take(5).map(_buildMissionMealCard),
        ],
      ),
    );
  }

  /// What Home shows before anything is logged today. Returning an empty box
  /// here used to leave a new user with no obvious next step at 8 a.m.; this
  /// card names the one action that matters and opens the scanner.
  Widget _buildNoMealsYet() {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: StitchTokens.cardSurface,
          borderRadius: StitchTokens.borderLg,
        ),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: StitchTokens.emberOrange.withValues(alpha: 0.14),
                borderRadius: StitchTokens.borderMd,
              ),
              child: Center(
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: StitchTokens.emberOrange,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Nothing logged yet today',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: StitchTokens.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Point the camera at your plate — calories and macros land here '
              'in a few seconds.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Meal row matched to the Stitch Home export: saved photo (or meal icon),
  /// name, macro summary, and calories. Tap opens nutrition details;
  /// long-press edits the meal.
  Widget _buildMissionMealCard(MealRecord m) {
    final color = _mealIcon(m);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onLongPress: () => _showMealActions(m),
        child: Material(
          color: StitchTokens.cardSurface,
          borderRadius: StitchTokens.borderLg,
          child: InkWell(
            borderRadius: StitchTokens.borderLg,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.push(
                context,
                habitFlowRoute(ResultScreen(imagePath: '', existingMeal: m)),
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  MealPhoto(
                    meal: m,
                    size: 40,
                    radius: 12,
                    fallback: _mealIconTile(m, color, size: 40),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          style: StitchTokens.titleMd.copyWith(
                            color: StitchTokens.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${m.protein.round()}g P · ${m.carbs.round()}g C · ${m.fats.round()}g F',
                          style: StitchTokens.labelSm.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${m.calories}',
                        style: StitchTokens.monoLg.copyWith(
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Keeps edit and undoable delete available without adding a visible control
  /// that is absent from the Stitch meal-row design.
  Future<void> _showMealActions(MealRecord meal) async {
    unawaited(HapticFeedback.lightImpact());
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: StitchTokens.surfaceContainer,
        shape: const RoundedRectangleBorder(
          borderRadius: StitchTokens.borderXl,
        ),
        title: Text(meal.name, style: StitchTokens.titleLg),
        content: Text(
          '${meal.calories} kcal'
          ' · ${meal.protein.round()}g protein',
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'edit'),
            child: const Text('Edit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'delete'),
            style: FilledButton.styleFrom(
              backgroundColor: StitchTokens.emberOrange,
              foregroundColor: StitchTokens.onPrimaryContainer,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      await _editMeal(meal);
    } else if (action == 'delete') {
      _removeMealWithUndo(meal);
    }
  }

  void _removeMealWithUndo(MealRecord meal) {
    unawaited(
      MealStore.instance.remove(meal.id).catchError((
        Object error,
        StackTrace st,
      ) {
        logError('MealList.remove(${meal.id})', error, st);
      }),
    );
    _refresh();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Removed ${meal.name}'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => unawaited(MealStore.instance.add(meal)),
        ),
      ),
    );
  }

  /// Opens the edit sheet and stores the corrected record.
  ///
  /// The store repaints the card and re-uploads the meal, queuing the write if
  /// the network is down, so a correction can never be lost.
  Future<void> _editMeal(MealRecord meal) async {
    final edited = await showEditMealSheet(context, meal);
    if (edited == null || !mounted) return;
    await MealStore.instance.update(edited);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Updated ${edited.name}'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// The 52 dp meal-type tile, drawn when there is no live photo.
  Widget _mealIconTile(MealRecord m, Color color, {double size = 40}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: StitchTokens.borderMd,
      ),
      child: Center(
        child: Icon(_mealIconData(m), color: color, size: size * 0.5),
      ),
    );
  }

  Color _mealIcon(MealRecord m) {
    final h = m.date.hour;
    if (h >= 5 && h < 11) return StitchTokens.macroCarbs;
    if (h >= 11 && h < 15) return StitchTokens.emberOrange;
    if (h >= 17 && h < 22) return StitchTokens.macroFats;
    return StitchTokens.macroProtein;
  }

  IconData _mealIconData(MealRecord m) {
    final h = m.date.hour;
    if (h >= 5 && h < 11) return Icons.wb_sunny_rounded;
    if (h >= 11 && h < 15) return Icons.restaurant_rounded;
    if (h >= 17 && h < 22) return Icons.nights_stay_rounded;
    return Icons.cookie_rounded;
  }
}
