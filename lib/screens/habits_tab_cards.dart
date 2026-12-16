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
      decoration: MacroSnapTheme.habitlyHeroCard(context),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(AppText.uiTODAYSPROGRESS48284b,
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
                            LocalizedPhrase(AppPhrase.uiPhrase12dde4ad71ab, [streak.toString()],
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
        content: LocalizedPhrase(AppPhrase.uiPhrase1cea6ca47555, [chosen.toString()]),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _waterCard() {
    final glasses = store.waterToday;
    final goal = store.waterGoal.clamp(1, 20);
    void selectGlasses(int count) {
      unawaited(Haptics.medium());
      store.setWaterToday(count);
    }

    Widget adjustButton({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
      required Color color,
    }) => IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: StitchTokens.outline,
        minimumSize: const Size(28, 28),
        maximumSize: const Size(28, 28),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: 16),
    );

    final title = InkWell(
      borderRadius: StitchTokens.borderMd,
      onTap: () => _editWaterGoal(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: StitchTokens.borderMd,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.water_drop,
              color: StitchTokens.secondary,
              size: 24,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: LocalizedText(AppText.uiWaterIntake,
              style: StitchTokens.titleMd.copyWith(
                color: StitchTokens.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
    final controls = Container(
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: StitchTokens.surfaceContainerHigh,
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          adjustButton(
            icon: Icons.remove,
            tooltip: appLabel(context, AppText.uiLabel69eb49bbc19a),
            color: StitchTokens.onSurfaceVariant,
            onPressed: glasses == 0 ? null : () => selectGlasses(glasses - 1),
          ),
          Flexible(
            child: InkWell(
              borderRadius: StitchTokens.borderSm,
              onTap: () => _editWaterGoal(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: LocalizedPhrase(AppPhrase.uiPhrase3de2977c8ba3, [glasses.toString(), goal.toString()],
                  style: StitchTokens.monoSm.copyWith(
                    color: StitchTokens.secondary,
                  ),
                ),
              ),
            ),
          ),
          adjustButton(
            icon: Icons.add,
            tooltip: appLabel(context, AppText.uiLabel4afc383e3544),
            color: StitchTokens.secondary,
            onPressed: () => selectGlasses(glasses + 1),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 285 ||
                  MediaQuery.textScalerOf(context).scale(15) > 19) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 8), controls],
                );
              }
              return Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 8),
                  controls,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 4.0;
              final columns = constraints.maxWidth < 220 ? 4 : 8;
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (var i = 1; i <= goal; i++)
                    Semantics(
                      button: true,
                      selected: i <= glasses,
                      label: '$i ${i == 1 ? 'glass' : 'glasses'} of water',
                      child: SizedBox(
                        width: width,
                        height: 36,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: StitchTokens.borderMd,
                            onTap: () =>
                                selectGlasses(glasses == i ? i - 1 : i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              decoration: BoxDecoration(
                                color: i <= glasses
                                    ? StitchTokens.surfaceContainerHigh
                                    : StitchTokens.surfaceContainer,
                                borderRadius: StitchTokens.borderMd,
                                border: Border.all(
                                  color: i <= glasses
                                      ? StitchTokens.secondary
                                      : StitchTokens.outlineVariant,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                i <= glasses
                                    ? Icons.water_drop
                                    : Icons.water_drop_outlined,
                                size: 20,
                                color: i <= glasses
                                    ? StitchTokens.secondary
                                    : StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _consistencyMapCard() {
    final active = store.habits.where((h) => !h.paused).toList();
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.cardSurface,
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
              LocalizedText(AppText.uiHabitLimit33125a,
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
                ? appLabel(context, AppText.uiLabel37fc85c6fcdb)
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
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.surfaceContainer,
        borderRadius: StitchTokens.borderXl,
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
                LocalizedText(AppText.uiNoDailyHabitsYet, style: StitchTokens.titleMd),
                const SizedBox(height: StitchTokens.gutterXs),
                LocalizedText(AppText.uiAddHydrationOrProteinGoals,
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
            child: LocalizedText(AppText.create, style: StitchTokens.labelLg),
          ),
        ],
      ),
    );
  }
}
