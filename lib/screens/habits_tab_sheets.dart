part of 'habits_tab.dart';

// Split out of habits_tab.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HabitsSheets on _HabitsTabState {
  // ─── HABIT ACTIONS (Edit, Reset Streak, or Delete) ─────────
  void _showHabitActions(BuildContext context, Habit h, bool isDark) {
    final streak = h.currentStreak();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 36),
        decoration: BoxDecoration(
          color: isDark ? MacroSnapTheme.cardDark : Colors.white,
          border: const Border.fromBorderSide(StitchTokens.popupBorder),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.borderSubtle(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Habit info header
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: MacroSnapTheme.emojiContainer(h.color),
                  child: Center(
                    child: Text(h.emoji, style: MacroSnapTheme.emojiStyle()),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        h.name,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1A1A1A),
                        ),
                      ),
                      const SizedBox(height: 3),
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
                            '$streak · ${h.frequency}',
                            style: TextStyle(
                              fontSize: 13,
                              color: MacroSnapTheme.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Edit Habit
            _actionTile(
              icon: Icons.edit_rounded,
              iconColor: MacroSnapTheme.neonCyan,
              title: appLabel(context, AppText.uiLabelc97808d81c0c),
              subtitle: appLabel(context, AppText.uiLabel4a54dd5f70d7),
              isDark: isDark,
              onTap: () {
                Navigator.pop(ctx);
                _showCreateHabitSheet(context, existing: h);
              },
            ),
            const SizedBox(height: 8),

            // Reset Streak
            _actionTile(
              icon: Icons.refresh_rounded,
              iconColor: MacroSnapTheme.neonOrange,
              title: appLabel(context, AppText.uiLabeld64c471b2263),
              subtitle: appLabel(context, AppText.uiLabele525602ff3d3),
              isDark: isDark,
              onTap: () async {
                Navigator.pop(ctx);
                if (!await _confirmHabitAction(
                  title: appLabel(context, AppText.uiLabel28ea1ed45a93),
                  body:
                      'Every completed and skipped day for "${h.name}" is '
                      'cleared. The habit itself stays.',
                  confirmLabel: 'Reset',
                  destructive: false,
                )) {
                  return;
                }
                // The confirm awaits a dialog; guard the very context used
                // below (this method takes one, so `mounted` alone is not it).
                if (!context.mounted) return;
                h.clearHistory();
                // Completion-state change only — the reminder schedule is
                // unchanged, so skip the zonedSchedule cancel+recreate churn
                // (consistent with the mission-card swipe/tap paths).
                unawaited(store.update(h, syncReminder: false));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: LocalizedPhrase(AppPhrase.uiPhrase9d2b3f47428e, [h.name.toString()]),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),

            // Delete
            _actionTile(
              icon: Icons.delete_rounded,
              iconColor: MacroSnapTheme.neonPink,
              title: appLabel(context, AppText.uiLabel708c43b1a13b),
              subtitle: appLabel(context, AppText.uiLabeldade0ca42c20),
              isDark: isDark,
              onTap: () async {
                Navigator.pop(ctx);
                if (!await _confirmHabitAction(
                  title: appLabel(context, AppText.uiLabel318062f3d18b),
                  body:
                      '"${h.name}" and its ${h.currentStreak()}-day history '
                      'are removed permanently.',
                  confirmLabel: 'Delete',
                  destructive: true,
                )) {
                  return;
                }
                await store.remove(h);
              },
            ),
          ],
        ),
      ),
    );
  }

  // ─── DAY DETAIL BOTTOM SHEET ────────────────────────────
  /// Confirmation for the two irreversible habit actions.
  ///
  /// Both used to fire straight from one tap in the action sheet, so a
  /// mis-tap on "Delete Habit" removed months of history with no undo.
  Future<bool> _confirmHabitAction({
    required String title,
    required String body,
    required String confirmLabel,
    required bool destructive,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          side: StitchTokens.popupBorder,
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const LocalizedText(AppText.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: MacroSnapTheme.neonPink,
                    foregroundColor: Colors.white,
                  )
                : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _showDayDetail(DateTime date, int count, List<String> habitNames) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final dayDate = DateTime(date.year, date.month, date.day);
    final todayDate = DateTime(now.year, now.month, now.day);

    String title;
    if (dayDate == todayDate) {
      title = 'Today';
    } else if (dayDate == todayDate.subtract(const Duration(days: 1))) {
      title = 'Yesterday';
    } else {
      title = _monthDay(date);
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 36),
        decoration: BoxDecoration(
          color: isDark ? MacroSnapTheme.cardDark : Colors.white,
          border: const Border.fromBorderSide(StitchTokens.popupBorder),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.borderSubtle(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.calendar_today_rounded,
                    color: MacroSnapTheme.accentText(
                      context,
                      MacroSnapTheme.neonGreen,
                    ),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF1A1A1A),
                        ),
                      ),
                      LocalizedPhrase(AppPhrase.uiPhrase42355b98ccb3, [count.toString(), store.habits.length.toString()],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: MacroSnapTheme.textTertiary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (habitNames.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Column(
                    children: [
                      Text('😴', style: const TextStyle(fontSize: 36)),
                      const SizedBox(height: 8),
                      LocalizedText(AppText.uiNothingLoggedThisDay,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: MacroSnapTheme.textTertiary(context),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...habitNames.map(
                (name) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: MacroSnapTheme.neonGreen.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          color: MacroSnapTheme.accentText(
                            context,
                            MacroSnapTheme.neonGreen,
                          ),
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? Colors.white
                                : const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ─── PRO UPSELL ────────────────────────────────────────────
  void _showProUpsell(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
        shape: RoundedRectangleBorder(
          side: StitchTokens.popupBorder,
          borderRadius: BorderRadius.circular(16),
        ),
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonGreen,
                  ),
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LocalizedText(AppText.uiHabitLimitReached,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const ProBadge(),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Free users get ${HabitStore.freeHabitLimit} habits.\nGo Pro for unlimited habits and up to 10 meal or barcode scans a day.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: MacroSnapTheme.textSecondary(context),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              GradientButton(
                label:
                    'GO PRO · ${CurrencyService.instance.monthlyLabel}/mo or ${CurrencyService.instance.yearlyLabel}/yr',
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SubscriptionScreen(),
                    ),
                  );
                },
                height: 48,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: LocalizedText(AppText.maybeLater,
                  style: TextStyle(
                    fontSize: 14,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── CREATE / EDIT HABIT SHEET ─────────────────────────────
  /// Opens the habit form. Pass [existing] to edit an existing habit.
  Future<void> _showCreateHabitSheet(
    BuildContext context, {
    Habit? existing,
  }) async {
    await Navigator.push(
      context,
      habitFlowRoute(HabitEditorScreen(existing: existing)),
    );
  }
}
