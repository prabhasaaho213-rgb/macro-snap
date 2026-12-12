part of 'habits_tab.dart';

// Split out of habits_tab.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HabitsCards on _HabitsTabState {
  // ─── HERO CARD ─────────────────────────────────────────────
  Widget _heroCard(double progress, int completed, int total) {
    final remaining = total - completed;
    final streak = store.totalStreakPower;
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterXl),
      decoration: MacroSnapTheme.habitlyHeroCard(context, showBorder: false),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TODAY’S PROGRESS',
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '$completed of $total',
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 5,
                  runSpacing: 2,
                  children: [
                    Text(
                      remaining == 0
                          ? 'You kept your'
                          : streak > 0
                          ? '${remaining == 1 ? 'One' : remaining} more to keep your'
                          : '$remaining more to complete today',
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                    if (streak > 0)
                      Semantics(
                        label: '$streak day overall streak',
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              color: StitchTokens.emberOrange,
                              size: 17,
                            ),
                            Text(
                              '$streak-day streak',
                              style: StitchTokens.bodyMd.copyWith(
                                color: StitchTokens.onSurface,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _progressRing(progress),
        ],
      ),
    );
  }

  Widget _progressRing(double progress) {
    // Keep the animated count and ring proportions from the live experience;
    // use Stitch's green success and surface track colors.
    return AnimatedProgressRing(
      value: progress,
      size: 80,
      color: StitchTokens.success,
      backgroundColor: StitchTokens.surfaceContainerHighest,
      labelStyle: StitchTokens.monoSm.copyWith(
        fontWeight: FontWeight.w700,
        color: StitchTokens.onSurface,
      ),
    );
  }

  // ─── WATER TRACKER ─────────────────────────────────────────

  /// Asks for a new daily glass goal. Bounded to 1–20 so the row of glasses
  /// stays a row and `waterToday / waterGoal` can never divide by zero.
  Future<void> _editWaterGoal(BuildContext context) async {
    unawaited(Haptics.light());
    final chosen = await showWaterGoalPicker(context, initial: store.waterGoal);
    if (chosen == null || !context.mounted) return;
    store.setWaterGoal(chosen);
    unawaited(Haptics.medium());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Water goal set to $chosen glasses'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _waterCard() {
    final glasses = store.waterToday;
    final goal = store.waterGoal;
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        color: StitchTokens.surfaceContainerLow,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: StitchTokens.borderMd,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.water_drop_rounded,
              color: StitchTokens.secondary,
              size: 24,
            ),
          ),
          const SizedBox(width: StitchTokens.gutterSm),
          Expanded(
            child: Semantics(
              button: true,
              label: 'Water intake. $glasses of $goal glasses. Change goal.',
              child: InkWell(
                borderRadius: StitchTokens.borderMd,
                onTap: () => _editWaterGoal(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    'Water intake',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StitchTokens.titleMd.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: StitchTokens.gutterSm),
          Container(
            padding: const EdgeInsets.all(StitchTokens.gutterXs),
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Decrease water by 1 glass',
                  onPressed: glasses == 0
                      ? null
                      : () {
                          unawaited(Haptics.medium());
                          store.removeWater();
                        },
                  style: IconButton.styleFrom(
                    foregroundColor: StitchTokens.onSurfaceVariant,
                    disabledForegroundColor: StitchTokens.outline,
                    minimumSize: const Size(28, 28),
                    maximumSize: const Size(28, 28),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.remove_rounded, size: 16),
                ),
                Semantics(
                  button: true,
                  label: '$glasses of $goal glasses. Change water goal.',
                  child: InkWell(
                    borderRadius: StitchTokens.borderSm,
                    onTap: () => _editWaterGoal(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '$glasses/$goal glasses',
                        maxLines: 1,
                        softWrap: false,
                        style: StitchTokens.monoSm.copyWith(
                          color: StitchTokens.secondary,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Add 1 glass of water',
                  onPressed: () {
                    unawaited(Haptics.medium());
                    store.addWater();
                  },
                  style: IconButton.styleFrom(
                    foregroundColor: StitchTokens.secondary,
                    minimumSize: const Size(28, 28),
                    maximumSize: const Size(28, 28),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    shape: const CircleBorder(),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── SWIPE BACKGROUND ──────────────────────────────────────

  // ─── CONSISTENCY MAP CARD ─────────────────────────────────
  Widget _consistencyMapCard() {
    final active = store.habits.where((h) => !h.paused).toList();
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        color: StitchTokens.surfaceContainerLow,
        borderRadius: StitchTokens.borderLg,
      ),
      child: ConsistencyMap(
        habits: active,
        onCellTap: (date, count, names) => _showDayDetail(date, count, names),
      ),
    );
  }

  // ─── HABIT LIMIT CARD ─────────────────────────────────────
  Widget _habitLimitCard(bool isDark) {
    final used = store.habits.length;
    final limit = HabitStore.freeHabitLimit;
    final pct = (used / limit).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: MacroSnapTheme.habitlyCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: MacroSnapTheme.accentText(
                  context,
                  used >= limit
                      ? MacroSnapTheme.neonOrange
                      : MacroSnapTheme.successGreen,
                ),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Habit Limit',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                ),
              ),
              const Spacer(),
              Text(
                '$used / $limit',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: MacroSnapTheme.accentText(
                    context,
                    used >= limit
                        ? MacroSnapTheme.neonOrange
                        : MacroSnapTheme.greenText(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedProgressBar(
            value: pct,
            height: 6,
            backgroundColor: isDark
                ? StitchTokens.surfaceContainerHigh
                : const Color(0xFFE8DEFF),
            color: used >= limit
                ? MacroSnapTheme.neonOrange
                : MacroSnapTheme.successGreen,
          ),
          const SizedBox(height: 10),
          Text(
            used >= limit
                ? 'Upgrade to Pro for unlimited habits'
                : '${limit - used} habit${limit - used == 1 ? '' : 's'} remaining on Free',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: MacroSnapTheme.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }

  // ─── EMPTY STATE ───────────────────────────────────────────
  Widget _emptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        color: StitchTokens.surfaceContainer,
        borderRadius: StitchTokens.borderXl,
        border: Border.all(color: StitchTokens.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: StitchTokens.borderLg,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.check_circle_rounded,
              color: StitchTokens.success,
              size: 20,
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No daily habits yet', style: StitchTokens.titleMd),
                const SizedBox(height: StitchTokens.gutterXs),
                Text(
                  'Add hydration or protein goals',
                  style: StitchTokens.bodyMd.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: StitchTokens.gutterSm),
          FilledButton(
            onPressed: () => _onCreateTap(context),
            style: FilledButton.styleFrom(
              backgroundColor: StitchTokens.emberOrange,
              foregroundColor: StitchTokens.onPrimaryContainer,
              padding: const EdgeInsets.symmetric(
                horizontal: StitchTokens.gutterMd,
                vertical: StitchTokens.gutterSm,
              ),
              shape: const StadiumBorder(),
            ),
            child: Text('Create', style: StitchTokens.labelLg),
          ),
        ],
      ),
    );
  }
}
