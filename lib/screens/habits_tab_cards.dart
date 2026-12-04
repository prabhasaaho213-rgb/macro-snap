part of 'habits_tab.dart';

// Split out of habits_tab.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HabitsCards on _HabitsTabState {
  Widget _createButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: FilledButton.icon(
        onPressed: () => _onCreateTap(context),
        icon: Icon(
          store.habitLimitReached && !_unlimitedHabits
              ? Icons.lock_rounded
              : Icons.add_rounded,
        ),
        label: Text(
          store.habitLimitReached && !_unlimitedHabits
              ? 'GO PRO FOR UNLIMITED'
              : 'CREATE HABIT',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: store.habitLimitReached && !_unlimitedHabits
              ? MacroSnapTheme.neonPurple
              : MacroSnapTheme.neonGreen,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  // ─── HERO CARD ─────────────────────────────────────────────
  Widget _heroCard(double progress, int completed, int total, bool isDark) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: MacroSnapTheme.habitlyHeroCard(context),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Today’s progress', style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                  '$completed of $total',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    StreakFlame(streak: store.totalStreakPower, fontSize: 15),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('Streak power: ${store.totalStreakPower}'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _progressRing(progress, isDark),
        ],
      ),
    );
  }

  Widget _progressRing(double progress, bool isDark) {
    // Animated fill: ring + % count up on load and glide between values.
    // Track is white24 (not white10) to match the Home calorie ring — the
    // test suite treats the two hero rings as sharing one track color, and
    // white10 left an unreadable ring at 0% progress. The fill is the brand
    // accent (neonGreen), matching the Home calorie ring — neonPink is the
    // danger colour now, so it made this ring read as a warning.
    return AnimatedProgressRing(
      value: progress,
      size: 80,
      color: MacroSnapTheme.accentText(
        context,
        MacroSnapTheme.neonGreen,
        onHero: true,
      ),
      backgroundColor: isDark ? Colors.white24 : const Color(0xFFE8DEFF),
      labelStyle: TextStyle(
        fontWeight: FontWeight.w900,
        color: isDark ? Colors.white : const Color(0xFF1A1A1A),
        fontSize: 16,
      ),
    );
  }

  // ─── WATER TRACKER ─────────────────────────────────────────

  /// Asks for a new daily glass goal. Bounded to 1–20 so the row of glasses
  /// stays a row and `waterToday / waterGoal` can never divide by zero.
  Future<void> _editWaterGoal(BuildContext context, bool isDark) async {
    unawaited(HapticFeedback.lightImpact());
    var draft = store.waterGoal.clamp(1, 20);
    final chosen = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (_, setSheetState) => SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text(
                'Water goal',
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final glasses in [6, 8, 10, 12])
                    ChoiceChip(
                      label: Text(
                        '$glasses glasses · ${(glasses * 0.25).toStringAsFixed(1)} L / day',
                      ),
                      selected: draft == glasses,
                      onSelected: (_) => setSheetState(() => draft = glasses),
                    ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Decrease water goal',
                    icon: const Icon(Icons.remove_rounded),
                    onPressed: draft > 1
                        ? () => setSheetState(() => draft--)
                        : null,
                  ),
                  Flexible(
                    child: Text('$draft glass${draft == 1 ? '' : 'es'}'),
                  ),
                  IconButton(
                    tooltip: 'Increase water goal',
                    icon: const Icon(Icons.add_rounded),
                    onPressed: draft < 20
                        ? () => setSheetState(() => draft++)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => Navigator.pop(sheetContext, draft),
                child: const Text('Save goal'),
              ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    store.setWaterGoal(chosen);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Water goal set to $chosen glasses'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _waterCard(double progress, bool isDark) {
    final glasses = store.waterToday;
    final goal = store.waterGoal;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: MacroSnapTheme.habitlyCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text('💧', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Text(
                    'Water Intake',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tappable: the goal was fixed at 8 glasses because
                  // `setWaterGoal` had no caller anywhere in the app.
                  Semantics(
                    button: true,
                    label: 'Daily water goal, $goal glasses. Change it',
                    child: GestureDetector(
                      onTap: () => _editWaterGoal(context, isDark),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$glasses / $goal',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: MacroSnapTheme.accentText(
                                context,
                                MacroSnapTheme.neonCyan,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.edit_rounded,
                            size: 14,
                            color: MacroSnapTheme.accentText(
                              context,
                              MacroSnapTheme.neonCyan,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Water glass icons
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: List.generate(goal, (i) {
              final filled = i < glasses;
              // One unlabelled icon per glass: without this the whole row is
              // "button" eleven times to TalkBack and the user cannot tell a
              // filled glass from an empty one.
              return Semantics(
                button: true,
                label:
                    'Glass ${i + 1} of $goal, ${filled ? 'filled' : 'empty'}',
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (filled) {
                      store.removeWater();
                    } else {
                      store.addWater();
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: filled
                          ? MacroSnapTheme.neonCyan.withValues(alpha: 0.2)
                          : (isDark
                                ? const Color(0xFF303030)
                                : const Color(0xFFE8DEFF)),
                      borderRadius: BorderRadius.circular(10),
                      border: filled
                          ? Border.all(
                              color: MacroSnapTheme.neonCyan.withValues(
                                alpha: 0.4,
                              ),
                            )
                          : null,
                    ),
                    child: Icon(
                      filled
                          ? Icons.water_drop_rounded
                          : Icons.water_drop_outlined,
                      color: MacroSnapTheme.accentText(
                        context,
                        filled
                            ? MacroSnapTheme.neonCyan
                            : (MacroSnapTheme.textQuaternary(context)),
                      ),
                      size: 18,
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),

          // Progress bar (animated fill)
          AnimatedProgressBar(
            value: progress,
            color: MacroSnapTheme.neonCyan,
            height: 6,
            backgroundColor: isDark
                ? const Color(0xFF303030)
                : const Color(0xFFE8DEFF),
          ),
        ],
      ),
    );
  }

  // ─── SWIPE BACKGROUND ──────────────────────────────────────

  // ─── CONSISTENCY MAP CARD ─────────────────────────────────
  Widget _consistencyMapCard(bool isDark) {
    final active = store.habits.where((h) => !h.paused).toList();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: MacroSnapTheme.habitlyCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.grid_view_rounded,
                      color: MacroSnapTheme.accentText(
                        context,
                        MacroSnapTheme.neonGreen,
                      ),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Consistency',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 8),
              Text(
                '${active.length} habits',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: MacroSnapTheme.textTertiary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (active.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Create habits to see your consistency map',
                  style: TextStyle(
                    fontSize: 13,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
              ),
            )
          else
            ConsistencyMap(
              habits: active,
              onCellTap: (date, count, names) =>
                  _showDayDetail(date, count, names),
            ),
        ],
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
                ? const Color(0xFF303030)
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
  Widget _emptyState(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: MacroSnapTheme.habitlyCard(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 42,
            color: MacroSnapTheme.greenText(context),
          ),
          const SizedBox(height: 12),
          Text(
            'No daily habits yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Add hydration or protein goals to start your streak.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: MacroSnapTheme.textSecondary(context),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => _onCreateTap(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create'),
          ),
        ],
      ),
    );
  }
}
