part of 'health_dashboard_screen.dart';

extension _HealthDashboardCards on _HealthDashboardScreenState {
  Widget _buildStepsHero(
    BuildContext context,
    bool isDark, {
    required int steps,
    required double progress,
  }) {
    final theme = Theme.of(context);
    final goal = _stepGoal;
    final remaining = (goal - steps).clamp(0, goal);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? MacroSnapTheme.cardDark : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Steps today', style: theme.textTheme.labelMedium),
                const SizedBox(height: 4),
                AnimatedValue(
                  target: steps.toDouble(),
                  duration: const Duration(milliseconds: 700),
                  builder: (context, value) => Text(
                    _thousands(value.round()),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _pickGoal,
                  style: TextButton.styleFrom(
                    foregroundColor: MacroSnapTheme.textSecondary(context),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  child: Text(
                    remaining == 0
                        ? '${_thousands(goal)} step goal reached'
                        : '${_thousands(remaining)} left of ${_thousands(goal)} goal',
                  ),
                ),
                if (StepLimit.reached(steps))
                  Text('Free limit', style: theme.textTheme.labelMedium),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AnimatedProgressRing(
            value: progress,
            size: 80,
            color: MacroSnapTheme.accentText(context, StitchTokens.secondary),
            backgroundColor: MacroSnapTheme.borderSubtle(context),
            labelStyle: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  /// The step streak: consecutive days the daily target was reached.
  Widget _buildStreakCard(BuildContext context, bool isDark) {
    final service = StepGoalService.instance;
    final streak = service.streak;
    final best = service.bestStreak;
    final reachedToday = service.reachedToday;
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);

    return StitchSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: MacroSnapTheme.neonOrange.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.local_fire_department_rounded,
              color: MacroSnapTheme.accentText(
                context,
                MacroSnapTheme.neonOrange,
              ),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$streak',
                      style: TextStyle(
                        fontSize: 22,
                        height: 1,
                        fontWeight: FontWeight.w900,
                        color: titleColour,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        streak == 1 ? 'day streak' : 'day streak',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: MacroSnapTheme.textSecondary(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  reachedToday
                      ? 'Today is counted — nice work.'
                      : 'Hit ${_thousands(_stepGoal)} steps today to '
                            '${streak == 0 ? 'start' : 'keep'} the streak.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
              ],
            ),
          ),
          if (best > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: MacroSnapTheme.neonOrange.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Best $best',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonOrange,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBalanceCard(
    BuildContext context, {
    required double? burned,
    required int eaten,
    required int mealCount,
    required bool estimated,
  }) {
    final mealLabel = mealCount == 1 ? 'meal' : 'meals';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _energyTile(
            context,
            label: 'Calories eaten',
            value: '${_thousands(eaten)} kcal',
            detail: 'From $mealCount logged $mealLabel',
            color: StitchTokens.emberOrange,
          ),
        ),
        const SizedBox(width: StitchTokens.gutterMd),
        Expanded(
          child: _energyTile(
            context,
            label: 'Active burn',
            value: burned == null ? '—' : '${_thousands(burned.round())} kcal',
            detail: estimated ? 'Phone step estimate' : 'Health Connect',
            color: StitchTokens.secondary,
          ),
        ),
      ],
    );
  }

  Widget _energyTile(
    BuildContext context, {
    required String label,
    required String value,
    required String detail,
    required Color color,
  }) {
    final muted = MacroSnapTheme.textSecondary(context);
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? StitchTokens.surfaceContainerLow
            : Theme.of(context).colorScheme.surface,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: StitchTokens.labelSm.copyWith(color: muted)),
          const SizedBox(height: StitchTokens.gutterXs),
          Text(
            value,
            style: StitchTokens.numberLg.copyWith(
              color: MacroSnapTheme.accentText(context, color),
            ),
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          Text(detail, style: StitchTokens.bodyMd.copyWith(color: muted)),
        ],
      ),
    );
  }

  Widget _buildIconCard(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
    required String title,
    required String body,
  }) {
    return StitchSurface(
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, color: iconColor, size: 26),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: MacroSnapTheme.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoteCard(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(color: StitchTokens.surfaceContainer, borderRadius: StitchTokens.borderLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: MacroSnapTheme.borderSubtle(
                context,
              ).withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 16),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: TextStyle(
              fontSize: 11,
              height: 1.4,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
        ],
      ),
    );
  }
}
