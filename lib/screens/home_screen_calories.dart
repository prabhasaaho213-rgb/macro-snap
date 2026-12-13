part of 'home_screen.dart';

// Split out of home_screen.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HomeCalories on _HomeScreenState {
  /// Crossing today's calorie goal banks the day for the calorie-goal
  /// streak and fires the confetti. The celebration is deduped per day in
  /// prefs — deleting meals below the goal and re-crossing it the same day
  /// must not replay the confetti — while the streak banking stays
  /// idempotent (days are banked dates, like habit completions).
  Future<void> _celebrateGoalMet() async {
    // The calorie-goal bonus for the leaderboard rides on this one event, so
    // "met the goal" means the same thing in both places.
    unawaited(LeaderboardService.instance.noteCalorieGoalMet());
    final newStreak = await MealStreakService.noteGoalHitToday();
    if (mounted && newStreak != _calorieStreak) {
      _rebuild(() => _calorieStreak = newStreak);
    }
    final now = DateTime.now();
    final day = dateKey(now);
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('goal_celebrated_day') == day) return;
    await prefs.setString('goal_celebrated_day', day);
    if (!mounted) return;
    unawaited(ConfettiCelebration.show(context));
  }

  // ─── HERO CALORIE CARD (Habitly Hero style) ────────────────
  Widget _buildCalorieRing(BuildContext context, bool isDark) {
    final profile = DietPlanService.instance.profile;
    final targetCal = profile?.targetCalories ?? 2000;
    final consumed = MealStore.instance.todayCalories;
    final progress = (consumed / targetCal).clamp(0.0, 1.0);
    final protein = MealStore.instance.todayProtein;
    final carbs = MealStore.instance.todayCarbs;
    final fats = MealStore.instance.todayFats;
    final proteinTarget = profile?.targetProtein ?? 150;
    final carbsTarget = profile?.targetCarbs ?? 250;
    final fatsTarget = profile?.targetFats ?? 67;
    String formatCount(int value) => value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

    // 🎉 Detect: calorie goal just met → confetti celebration!
    //
    // Only a meal logged on this device counts. A cloud restore raises the
    // same store change and can push the day over the goal with history the
    // user logged days ago on another install, which made a fresh sign-in
    // fire the goal confetti on its own.
    final goalMet = consumed >= targetCal && targetCal > 0;
    if (goalMet && !_previousGoalMet) {
      _previousGoalMet = true;
      if (_allowGoalCelebration) {
        _allowGoalCelebration = false;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_celebrateGoalMet());
        });
      }
    } else if (!goalMet) {
      _previousGoalMet = false;
      // A log that did not reach the goal is spent: it must not license a
      // celebration for a later store change (a cloud merge) that happens to
      // cross the threshold.
      _allowGoalCelebration = false;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: StitchTokens.surfaceContainer,
          borderRadius: StitchTokens.borderXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TODAY',
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: formatCount(consumed.toInt()),
                              style: StitchTokens.displayLgMobile.copyWith(
                                color: StitchTokens.onSurface,
                                fontFeatures: StitchTokens.tabular,
                              ),
                            ),
                            TextSpan(
                              text: ' kcal',
                              style: StitchTokens.titleMd.copyWith(
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${formatCount((targetCal - consumed).round())} left of ${formatCount(targetCal.toInt())} kcal goal',
                        style: StitchTokens.bodyMd.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Progress ring (Habitly style) — animated fill: the ring
                // and the % label count up from 0 on load and glide between
                // values (adding a meal grows it smoothly, never a jump).
                //
                // The arc is the brand accent, not neonPink: the old dark
                // rose (0xFFB0281F) sat almost invisibly on the violet hero
                // gradient, and the white10 track was so faint that at 0% the
                // ring looked like an unrendered circle. white24 keeps the
                // track readable so the ring always reads as a ring.
                AnimatedProgressRing(
                  value: progress,
                  color: StitchTokens.emberOrange,
                  backgroundColor: StitchTokens.surfaceContainerHighest,
                  labelStyle: StitchTokens.numberSm.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: StitchTokens.gutterLg),
            Container(height: 1, color: StitchTokens.outlineVariant),
            const SizedBox(height: StitchTokens.gutterLg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _homeMacro(
                    context,
                    'Protein',
                    protein,
                    proteinTarget,
                    StitchTokens.macroProtein,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _homeMacro(
                    context,
                    'Carbs',
                    carbs,
                    carbsTarget,
                    StitchTokens.macroCarbs,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _homeMacro(
                    context,
                    'Fats',
                    fats,
                    fatsTarget,
                    StitchTokens.macroFats,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _homeMacro(
    BuildContext context,
    String label,
    double value,
    double target,
    Color color,
  ) {
    final fraction = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterMd),
      decoration: const BoxDecoration(
        color: StitchTokens.macroTileSurface,
        borderRadius: StitchTokens.borderMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '${value.round()}g',
                style: StitchTokens.monoSm.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 6,
              backgroundColor: StitchTokens.surfaceContainerHighest,
              color: color,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '/ ${target.round()}g',
            style: StitchTokens.labelSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
