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
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 6),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: MacroSnapTheme.habitlyHeroCard(context),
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
                        style: TextStyle(
                          color: isDark
                              ? MacroSnapTheme.darkMutedText
                              : MacroSnapTheme.heroMutedText(context),
                          fontSize: 12,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Calorie goal',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1A1A1A),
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
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonGreen,
                    onHero: true,
                  ),
                  backgroundColor: isDark
                      ? Colors.white24
                      : const Color(0xFFE8DEFF),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            // Animated fill — glides up as meals are logged instead of
            // snapping to the value.
            AnimatedProgressBar(
              value: progress,
              color: MacroSnapTheme.accentText(
                context,
                MacroSnapTheme.neonGreen,
                onHero: true,
              ),
              height: 10,
              backgroundColor: isDark
                  ? Colors.white10
                  : const Color(0xFFE8DEFF),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Both sides are flexible: at 2x system text on a 320dp phone
                // the pair is wider than the card, and a fixed-width trailing
                // label overflowed the row by 18 px.
                Expanded(
                  child: Text(
                    '${consumed.toInt()} of ${targetCal.toInt()} kcal',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark
                          ? MacroSnapTheme.darkMutedText
                          : MacroSnapTheme.heroMutedText(context),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // The flame is an achievement, not decoration: it appears
                // only once today's calorie goal is met, and it counts the
                // CALORIE-GOAL streak — consecutive banked days the goal was
                // met, computed like a habit's daily streak — not the habit
                // streak, which sits next to a different goal. Until then
                // the card states what is still to go.
                Flexible(
                  child: goalMet
                      ? StreakFlame(streak: _calorieStreak, fontSize: 15)
                      : Text(
                          '${(targetCal - consumed).round()} left',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: isDark
                                ? MacroSnapTheme.darkMutedText
                                : MacroSnapTheme.heroMutedText(context),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─── MACRO BARS (Habitly style) ─────────────────────────────
  Widget _buildMacroBars(BuildContext context, bool isDark) {
    final p = MealStore.instance.todayProtein;
    final c = MealStore.instance.todayCarbs;
    final f = MealStore.instance.todayFats;
    final profile = DietPlanService.instance.profile;
    final targetP = profile?.targetProtein ?? 150;
    final targetC = profile?.targetCarbs ?? 300;
    final targetF = profile?.targetFats ?? 67;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 6),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: MacroSnapTheme.habitlyCard(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // A Row with a fixed-width title could not fit at 2x text: the
            // 14-character title alone is wider than the card, so this row
            // overflowed by 112 px. A Wrap keeps the right-aligned summary
            // beside the title when there is room and drops it to its own
            // line when there is not — no clipping, no lost percentage.
            // A Row with a fixed-width title could not fit at 2x text: the
            // 14-character title alone is wider than the card, so this row
            // overflowed by 112 px. A Wrap keeps the right-aligned summary
            // beside the title when there is room and drops it to its own
            // line when there is not — no clipping, no lost percentage.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 2,
                children: [
                  Text(
                    'Macronutrients',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    ),
                  ),
                  if (p + c + f > 0)
                    Text(
                      '${(p / max(p + c + f, 1) * 100).round()}% P · ${(c / max(p + c + f, 1) * 100).round()}% C · ${(f / max(p + c + f, 1) * 100).round()}% F',
                      maxLines: 2,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            MacroBar(
              'Protein',
              p,
              targetP,
              MacroSnapTheme.neonPink,
              isDark,
              'g',
            ),
            const SizedBox(height: 14),
            MacroBar(
              'Carbs',
              c,
              targetC,
              MacroSnapTheme.neonOrange,
              isDark,
              'g',
            ),
            const SizedBox(height: 14),
            MacroBar('Fats', f, targetF, MacroSnapTheme.neonCyan, isDark, 'g'),
          ],
        ),
      ),
    );
  }
}
