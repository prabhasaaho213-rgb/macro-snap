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
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 36),
        decoration: BoxDecoration(
          color: isDark ? MacroSnapTheme.cardDark : Colors.white,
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
              title: 'Edit Habit',
              subtitle: 'Change name, icon, schedule or reminder',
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
              title: 'Reset Streak',
              subtitle: 'Clear all progress, keep the habit',
              isDark: isDark,
              onTap: () async {
                Navigator.pop(ctx);
                if (!await _confirmHabitAction(
                  title: 'Reset streak?',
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
                h.completedDates.clear();
                h.skippedDates.clear();
                // Completion-state change only — the reminder schedule is
                // unchanged, so skip the zonedSchedule cancel+recreate churn
                // (consistent with the mission-card swipe/tap paths).
                unawaited(store.update(h, syncReminder: false));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Streak reset for ${h.name}'),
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
              title: 'Delete Habit',
              subtitle: 'Remove this habit permanently',
              isDark: isDark,
              onTap: () async {
                Navigator.pop(ctx);
                if (!await _confirmHabitAction(
                  title: 'Delete habit?',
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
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
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 36),
        decoration: BoxDecoration(
          color: isDark ? MacroSnapTheme.cardDark : Colors.white,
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
                      Text(
                        '$count/${store.habits.length} habits completed',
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
                      Text(
                        'Nothing logged this day',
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                  Text(
                    'Habit limit reached',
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
                'Free users get ${HabitStore.freeHabitLimit} habits.\nGo Pro for unlimited habits, AI scans & more.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: MacroSnapTheme.textSecondary(context),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              GradientButton(
                // Short label so the CTA reads fully on narrow screens.
                // The ₹1 intro is once per account — only promised when real.
                label: SubscriptionService.instance.introEligible
                    ? 'GO PRO · ${CurrencyService.instance.introLabel} first month, then ${CurrencyService.instance.monthlyLabel}/mo'
                    : 'GO PRO · ${CurrencyService.instance.monthlyLabel}/mo',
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
                child: Text(
                  'Maybe later',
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
    final isEdit = existing != null;
    var draftName = existing?.name ?? '';
    var emoji = existing?.emoji ?? '✨';
    var frequency = existing?.frequency ?? 'Daily';
    var color = existing?.colorValue ?? Habit.defaultColorValue;
    var weeklyDay = existing?.weeklyDay ?? DateTime.now().weekday;
    var reminderEnabled = existing?.reminderEnabled ?? false;
    var reminderHour = existing?.reminderHour ?? 20;
    var reminderMinute = existing?.reminderMinute ?? 0;
    String? nameError;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      // The create-mission sheet is a `surface` sheet, not an elevated one:
      // the design system stacks a container-high field and container-low chips
      // on the page colour, so the sheet itself must stay on the page step.
      backgroundColor: StitchTokens.surface,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: StitchTokens.pageMargin,
            right: StitchTokens.pageMargin,
            top: StitchTokens.gutterXl,
            bottom: MediaQuery.of(context).viewInsets.bottom + StitchTokens.gutterXl,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isEdit ? 'Edit mission' : 'Create a mission',
                        style: StitchTokens.headlineMd,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextFormField(
                  initialValue: draftName,
                  autofocus: !isEdit,
                  // A habit name is painted on a card and in a notification;
                  // an unbounded one either overflows or gets truncated
                  // without warning.
                  maxLength: 40,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  onChanged: (value) {
                    draftName = value;
                    if (nameError != null) {
                      setModalState(() => nameError = null);
                    }
                  },
                  decoration: InputDecoration(
                    hintText: 'What do you want to build?',
                    errorText: nameError,
                    filled: true,
                    fillColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text(
                      'Choose an icon',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    // Live preview of the currently selected emoji
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        emoji,
                        style: MacroSnapTheme.emojiStyle(fontSize: 20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...[
                      '✨',
                      '💧',
                      '📚',
                      '🏃',
                      '🧘',
                      '🎸',
                      '🍎',
                      '💻',
                      '🎯',
                      '😴',
                      '🧠',
                      '☕',
                    ].map(
                      (e) => ChoiceChip(
                        // Flat style — no drop shadow under the glyph, which
                        // previously rendered as a ghost reflection on the chip.
                        label: Text(e, style: const TextStyle(fontSize: 20)),
                        selected: emoji == e,
                        onSelected: (_) => setModalState(() => emoji = e),
                        showCheckmark: false,
                        selectedColor: MacroSnapTheme.neonOrange,
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerLow,
                        side: BorderSide.none,
                      ),
                    ),
                    // Paste an emoji copied from anywhere (messages, web, etc.)
                    ActionChip(
                      avatar: Icon(
                        Icons.content_paste_rounded,
                        size: 16,
                        color: MacroSnapTheme.accentText(
                          context,
                          MacroSnapTheme.neonCyan,
                        ),
                      ),
                      label: const Text(
                        'Paste',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      backgroundColor: MacroSnapTheme.neonCyan.withValues(
                        alpha: 0.1,
                      ),
                      side: BorderSide(
                        color: MacroSnapTheme.neonCyan.withValues(alpha: 0.4),
                      ),
                      onPressed: () => _pasteEmojiFromClipboard(
                        context,
                        setModalState,
                        (v) => emoji = v,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Frequency',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: ['Daily', 'Weekdays', 'Weekly']
                      .map(
                        (e) => ChoiceChip(
                          label: Text(
                            e,
                            style: TextStyle(
                              color: frequency == e
                                  ? const Color(0xFF5C1C00)
                                  : Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          selected: frequency == e,
                          onSelected: (_) => setModalState(() => frequency = e),
                          showCheckmark: false,
                          selectedColor: MacroSnapTheme.neonOrange,
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerLow,
                          side: BorderSide.none,
                        ),
                      )
                      .toList(),
                ),
                if (frequency == 'Weekly') ...{
                  const SizedBox(height: 14),
                  const Text(
                    'Weekly day',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: List.generate(7, (index) {
                      final wd = index + 1;
                      return ChoiceChip(
                        label: Text(
                          weekdayLabel(wd),
                          style: TextStyle(
                            color: weeklyDay == wd
                                ? const Color(0xFF5C1C00)
                                : Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        selected: weeklyDay == wd,
                        onSelected: (_) => setModalState(() => weeklyDay = wd),
                        showCheckmark: false,
                        selectedColor: MacroSnapTheme.neonOrange,
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerLow,
                        side: BorderSide.none,
                      );
                    }),
                  ),
                },
                const SizedBox(height: 18),
                const Text(
                  'Color',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children:
                      [
                            Habit.defaultColorValue,
                            0xFFFF007F,
                            0xFF6C3BFF,
                            0xFFFF9500,
                            0xFF34C759,
                            0xFF00B8D4,
                          ]
                          .map(
                            (value) => Semantics(
                              button: true,
                              selected: color == value,
                              label: 'Habit colour',
                              child: GestureDetector(
                                onTap: () => setModalState(() => color = value),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: Color(value),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: color == value
                                          ? Theme.of(
                                              context,
                                            ).colorScheme.onSurface
                                          : Colors.transparent,
                                      width: 3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 18),

                // ─── Reminder toggle + time picker ───────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: MacroSnapTheme.neonGreen.withValues(alpha: 0.15),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: MacroSnapTheme.neonGreen.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.notifications_active_rounded,
                          color: MacroSnapTheme.accentText(
                            context,
                            MacroSnapTheme.neonGreen,
                          ),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Daily reminder',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              reminderEnabled
                                  ? 'Every day at ${_formatTime(reminderHour, reminderMinute)}'
                                  : 'Get a nudge to complete this habit',
                              style: TextStyle(
                                fontSize: 12,
                                color: MacroSnapTheme.textTertiary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: reminderEnabled,
                        activeTrackColor: MacroSnapTheme.neonGreen,
                        onChanged: (v) =>
                            setModalState(() => reminderEnabled = v),
                      ),
                    ],
                  ),
                ),
                if (reminderEnabled) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () async {
                        final picked = await showReminderTimePicker(
                          context: context,
                          initial: TimeOfDay(
                            hour: reminderHour,
                            minute: reminderMinute,
                          ),
                        );
                        if (picked != null) {
                          setModalState(() {
                            reminderHour = picked.hour;
                            reminderMinute = picked.minute;
                          });
                        }
                      },
                      icon: const Icon(Icons.access_time_rounded, size: 18),
                      label: Text(
                        'Remind me at ${_formatTime(reminderHour, reminderMinute)}',
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: MacroSnapTheme.neonGreen,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () async {
                      final name = draftName.trim();
                      if (name.isEmpty) {
                        setModalState(
                          () => nameError = 'Give your mission a name',
                        );
                        return;
                      }
                      if (isEdit) {
                        existing
                          ..name = name
                          ..emoji = emoji
                          ..colorValue = color
                          ..frequency = frequency
                          ..weeklyDay = weeklyDay
                          ..reminderEnabled = reminderEnabled
                          ..reminderHour = reminderHour
                          ..reminderMinute = reminderMinute;
                        await store.update(existing);
                      } else {
                        final habit = Habit(
                          id: DateTime.now().microsecondsSinceEpoch.toString(),
                          name: name,
                          emoji: emoji,
                          colorValue: color,
                          frequency: frequency,
                          weeklyDay: weeklyDay,
                          reminderEnabled: reminderEnabled,
                          reminderHour: reminderHour,
                          reminderMinute: reminderMinute,
                        );
                        await store.add(habit);
                        if (context.mounted) Navigator.pop(context);
                        // The sheet is gone, so this goes through the app-level
                        // messenger. Creating or editing a mission is a save,
                        // and every save in the app now says so.
                        showSavedOnApp(
                          message: isEdit ? 'Changes saved' : 'Habit saved',
                        );
                        return;
                      }
                      if (context.mounted) Navigator.pop(context);
                      showSavedOnApp(message: 'Changes saved');
                    },
                    child: Text(
                      isEdit ? 'SAVE CHANGES' : 'CREATE MISSION',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
