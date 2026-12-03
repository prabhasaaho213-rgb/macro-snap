part of 'health_dashboard_screen.dart';

extension _HealthDashboardCards on _HealthDashboardScreenState {
  /// The hero card: today's steps in a big counting number, with a ring that
  /// fills toward the daily target and a soft pulsing glow. The target itself
  /// is editable from here — it is the number the ring is measured against, so
  /// it belongs next to the ring, not buried in Settings.
  Widget _buildStepsHero(
    BuildContext context,
    bool isDark, {
    required int steps,
    required double progress,
  }) {
    final goal = _stepGoal;
    final goalReached = steps >= goal;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: MacroSnapTheme.habitlyHeroCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.directions_walk_rounded,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'STEPS TODAY',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                StepLimit.reached(steps)
                    ? 'Free limit'
                    : goalReached
                    ? 'Goal reached 🎉'
                    : '${(progress * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Soft halo behind the ring so it lifts off the gradient.
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.16),
                      blurRadius: 26,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: AnimatedProgressRing(
                  value: progress,
                  size: 108,
                  strokeWidth: 9,
                  color: Theme.of(context).colorScheme.onSurface,
                  backgroundColor: MacroSnapTheme.borderSubtle(context),
                  labelStyle: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: AnimatedValue(
                        target: steps.toDouble(),
                        duration: const Duration(milliseconds: 700),
                        builder: (context, v) => Text(
                          _thousands(v.round()),
                          style: TextStyle(
                            fontSize: 44,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.5,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      goalReached
                          ? 'You hit your ${_thousands(goal)} step goal'
                          : '${_thousands((goal - steps).clamp(0, goal))} steps to go',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: MacroSnapTheme.heroMutedText(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    // The target, inline and editable.
                    GestureDetector(
                      onTap: _pickGoal,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.flag_rounded,
                              size: 13,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Goal ${_thousands(goal)}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.edit_rounded,
                              size: 12,
                              color: MacroSnapTheme.heroMutedText(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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

    return GlassCard(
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

  /// One white-on-dark stat tile (Burned / Eaten).
  Widget _buildMetricTile(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required Color color,
    required String label,
    required double? value,
    required String unit,
    required String subtitle,
  }) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 17),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: MacroSnapTheme.textSecondary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: value == null
                    ? Text(
                        '—',
                        style: TextStyle(
                          fontSize: 26,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1A1A1A),
                        ),
                      )
                    : AnimatedValue(
                        target: value,
                        duration: const Duration(milliseconds: 700),
                        builder: (context, v) => Text(
                          _thousands(v.round()),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 26,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.8,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
              ),
              const SizedBox(width: 3),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  unit,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
        ],
      ),
    );
  }

  /// Burn vs intake, the one comparison a food logger and a step counter can
  /// only make together.
  Widget _buildBalanceCard(
    BuildContext context,
    bool isDark,
    int steps,
    double? burned,
    int eaten, {
    required bool estimated,
  }) {
    final burn = burned ?? 0;
    final net = eaten - burn;
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Today at a glance',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: titleColour,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _miniStat(
                  context,
                  label: 'Eaten',
                  value: '${_thousands(eaten)} kcal',
                  colour: MacroSnapTheme.neonPurple,
                ),
              ),
              _divider(context, isDark),
              Expanded(
                child: _miniStat(
                  context,
                  label: 'Burned',
                  value: burned == null
                      ? '—'
                      : '${_thousands(burn.round())} kcal',
                  colour: MacroSnapTheme.neonOrange,
                ),
              ),
              _divider(context, isDark),
              Expanded(
                child: _miniStat(
                  context,
                  label: net >= 0 ? 'Net in' : 'Deficit',
                  value: '${_thousands(net.abs().round())} kcal',
                  colour: net >= 0
                      ? MacroSnapTheme.neonGreen
                      : MacroSnapTheme.successGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            burned == null
                ? 'Walk a little and the burn appears here automatically.'
                : (estimated
                      ? 'Net = what you ate minus the burn estimated from your '
                            'steps. Connect Health Connect to use your '
                            'watch\'s figures instead.'
                      : 'Net = what you ate minus what you burned so far today.'),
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

  Widget _divider(BuildContext context, bool isDark) {
    return Container(
      width: 1,
      height: 32,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: MacroSnapTheme.borderSubtle(context),
    );
  }

  Widget _miniStat(
    BuildContext context, {
    required String label,
    required String value,
    required Color colour,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: MacroSnapTheme.textTertiary(context),
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: MacroSnapTheme.accentText(context, colour),
            ),
          ),
        ),
      ],
    );
  }

  /// "12,345" — step counts get long and a bare 10480 reads worse than 10,480.

  Widget _buildIconCard(
    BuildContext context,
    bool isDark, {
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
    required String title,
    required String body,
  }) {
    return GlassCard(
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
      decoration: MacroSnapTheme.habitlyCard(context),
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
