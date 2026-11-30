part of 'home_screen.dart';

// Split out of home_screen.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HomeMeals on _HomeScreenState {
  // ─── QUICK ACTIONS (Habitly style) ──────────────────────────
  Widget _buildQuickActions(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: MacroSnapTheme.habitlyCard(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quick Actions',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
            const SizedBox(height: 16),
            // The tiles share the width that is actually available instead of
            // each declaring 72dp. On a 360dp phone the card's inner width is
            // about 272dp, so four 72dp tiles plus gaps (312dp) wrapped into
            // three plus a lonely "Rank" on its own line — which read as a
            // broken row. Sharing the width keeps all four on one line from
            // 320dp up; the Wrap still wraps rather than overflowing if the
            // system font is scaled far enough to need it.
            LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 8.0;
                const tileCount = 4;
                final tileWidth =
                    ((constraints.maxWidth - spacing * (tileCount - 1)) /
                            tileCount)
                        .clamp(48.0, _quickActionWidth)
                        .toDouble();
                // One centred group with equal gaps on both sides. The old
                // spaceAround Wrap spread the leftover width unevenly once the
                // tiles hit their maximum, leaving the group visibly left of
                // centre instead of balanced under the title.
                return Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _quickAction(
                        Icons.camera_alt_rounded,
                        'Snap',
                        MacroSnapTheme.neonGreen,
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
                        MacroSnapTheme.neonCyan,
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
                        Icons.auto_awesome_rounded,
                        'Diet',
                        MacroSnapTheme.neonPurple,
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
                        MacroSnapTheme.neonOrange,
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
          ],
        ),
      ),
    );
  }

  /// The widest a Quick Actions tile grows. The row divides the width it
  /// actually has by the number of tiles and clamps to this, so four tiles stay
  /// on one line on every phone and wider screens keep the original 72dp look.
  static const double _quickActionWidth = 72;

  Widget _quickAction(
    IconData icon,
    String label,
    Color color,
    bool isDark,
    VoidCallback onTap, {
    double width = _quickActionWidth,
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
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: MacroSnapTheme.textPrimaryMuted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── TODAY'S MISSION (Meals as Habitly-style missions) ──────
  Widget _buildRecentMeals(BuildContext context, bool isDark) {
    final meals = MealStore.instance.todayMeals;
    if (meals.isEmpty) return _buildNoMealsYet(isDark);

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Today's Meals",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: MacroSnapTheme.neonPill(
                      MacroSnapTheme.neonGreen,
                    ),
                    child: Text(
                      '${meals.fold(0, (s, m) => s + m.calories)} kcal',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: MacroSnapTheme.greenText(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...meals.take(5).map((m) => _buildMissionMealCard(m, isDark)),
        ],
      ),
    );
  }

  /// What Home shows before anything is logged today. Returning an empty box
  /// here used to leave a new user with no obvious next step at 8 a.m.; this
  /// card names the one action that matters and opens the scanner.
  Widget _buildNoMealsYet(bool isDark) {
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: MacroSnapTheme.habitlyCard(context),
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: MacroSnapTheme.emojiContainer(
                MacroSnapTheme.neonGreen,
              ),
              child: Center(
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonGreen,
                  ),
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
                color: titleColour,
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
                color: MacroSnapTheme.textSecondary(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Habitly-style mission card with emoji + check button.
  /// Tapping the card opens the same meal-info view shown right after a scan
  /// (read-only detail of the logged nutrition); the bolt button deletes.
  Widget _buildMissionMealCard(MealRecord m, bool isDark) {
    final color = _mealIcon(m);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          habitFlowRoute(ResultScreen(imagePath: '', existingMeal: m)),
        ),
        // Long-press edits in place. The bolt button offers the same action,
        // but a press-and-hold on the meal itself is where people reach for it.
        onLongPress: () => _editMeal(m),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: MacroSnapTheme.habitlyCard(context),
          child: Row(
            children: [
              // The photo this meal was scanned from, for the day it is kept;
              // the meal-type icon for everything else (manual entries, older
              // meals, and any photo past its 24 hours).
              MealPhoto(meal: m, size: 52, fallback: _mealIconTile(m, color)),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.local_fire_department_rounded,
                          color: MacroSnapTheme.accentText(
                            context,
                            MacroSnapTheme.neonPink,
                          ),
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${m.calories} kcal',
                          style: TextStyle(
                            color: MacroSnapTheme.textSecondary(context),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (m.serving.isNotEmpty)
                          Flexible(
                            child: Text(
                              ' · ${m.serving}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: MacroSnapTheme.textTertiary(context),
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              // Check button (Habitly style)
              GestureDetector(
                onTap: () async {
                  // Both things you can do to a logged meal live behind this
                  // button: correct it, or remove it. Edit exists because a
                  // wrong AI estimate used to be uncorrectable — the only fix
                  // was delete-and-rescan, which spends a scan.
                  final choice = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: isDark
                          ? MacroSnapTheme.cardDark
                          : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      title: Text(
                        m.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      content: Text(
                        '${m.calories} kcal'
                        '${m.serving.isEmpty ? '' : ' · ${m.serving}'}',
                        style: TextStyle(
                          color: MacroSnapTheme.textSecondary(context),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, 'edit'),
                          child: const Text('Edit'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, 'delete'),
                          style: FilledButton.styleFrom(
                            backgroundColor: MacroSnapTheme.neonPink,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text(
                            'Delete',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (choice == 'edit') {
                    await _editMeal(m);
                    return;
                  }
                  if (choice == 'delete') {
                    // Keep the record so the delete can be taken back: a
                    // mis-tapped meal used to be gone for good.
                    final removed = m;
                    // Not awaited: the card must leave immediately, and a slow
                    // disk write should never hold the UI (or the snackbar).
                    unawaited(
                      MealStore.instance.remove(m.id).catchError((
                        Object e,
                        StackTrace st,
                      ) {
                        // The card leaves optimistically, so a failed
                        // write only showed up later as the meal
                        // reappearing with no explanation.
                        logError('MealList.remove(${m.id})', e, st);
                      }),
                    );
                    _refresh();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Removed ${removed.name}'),
                        behavior: SnackBarBehavior.floating,
                        action: SnackBarAction(
                          label: 'Undo',
                          onPressed: () =>
                              unawaited(MealStore.instance.add(removed)),
                        ),
                      ),
                    );
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.bolt_rounded,
                    color: MacroSnapTheme.accentText(
                      context,
                      MacroSnapTheme.neonGreen,
                    ),
                    size: 27,
                  ),
                ),
              ),
            ],
          ),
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
  Widget _mealIconTile(MealRecord m, Color color) {
    return Container(
      width: 52,
      height: 52,
      decoration: MacroSnapTheme.emojiContainer(color),
      child: Center(child: Icon(_mealIconData(m), color: color, size: 25)),
    );
  }

  Color _mealIcon(MealRecord m) {
    final h = m.date.hour;
    if (h >= 5 && h < 11) return MacroSnapTheme.macroCalories;
    if (h >= 11 && h < 15) return MacroSnapTheme.neonGreen;
    if (h >= 17 && h < 22) return MacroSnapTheme.macroFats;
    return MacroSnapTheme.macroProtein;
  }

  IconData _mealIconData(MealRecord m) {
    final h = m.date.hour;
    if (h >= 5 && h < 11) return Icons.wb_sunny_rounded;
    if (h >= 11 && h < 15) return Icons.restaurant_rounded;
    if (h >= 17 && h < 22) return Icons.nights_stay_rounded;
    return Icons.cookie_rounded;
  }
}
