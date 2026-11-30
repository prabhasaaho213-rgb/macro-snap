part of 'leaderboard_screen.dart';

extension _LeaderboardSummary on _LeaderboardScreenState {
  /// This week's total, today's total and the active-day streak.
  Widget _buildHero(BuildContext context, bool isDark) {
    final week = _service.weekPoints;
    final today = _service.todayPoints;
    final streak = _service.activeStreak;
    final possible = LeaderboardService.dailyMax * 7;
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
                      Icons.emoji_events_rounded,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'THIS WEEK',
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
              if (streak > 0)
                Text(
                  '$streak-day streak 🔥',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AnimatedValue(
                target: week.toDouble(),
                duration: const Duration(milliseconds: 700),
                builder: (context, v) => Text(
                  '${v.round()}',
                  style: TextStyle(
                    fontSize: 52,
                    height: 0.95,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -2,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  'pts',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: MacroSnapTheme.heroMutedText(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'of $possible possible this week',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MacroSnapTheme.heroMutedText(context),
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: possible == 0 ? 0 : (week / possible).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.today_rounded,
                size: 15,
                color: MacroSnapTheme.heroMutedText(context),
              ),
              const SizedBox(width: 6),
              Text(
                '$today points today',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Monday..Sunday strip: which days paid, and how much.
  Widget _buildWeekStrip(BuildContext context, bool isDark) {
    final week = _service.currentWeek;
    final today = DateTime.now();
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This week',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (:date, :points) in week)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 56,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: points.isEmpty
                              ? MacroSnapTheme.borderSubtle(
                                  context,
                                ).withValues(alpha: 0.35)
                              : MacroSnapTheme.neonGreen.withValues(
                                  alpha: 0.16,
                                ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _sameDay(date, today)
                                ? MacroSnapTheme.neonGreen
                                : Colors.transparent,
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${points.total}',
                              style: TextStyle(
                                fontSize: 15,
                                height: 1,
                                fontWeight: FontWeight.w900,
                                color: points.isEmpty
                                    ? MacroSnapTheme.textTertiary(context)
                                    : (isDark
                                          ? Colors.white
                                          : const Color(0xFF1A1A1A)),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'pts',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w600,
                                color: MacroSnapTheme.textTertiary(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _weekdayLetter(date.weekday),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: MacroSnapTheme.accentText(
                            context,
                            _sameDay(date, today)
                                ? MacroSnapTheme.neonGreen
                                : MacroSnapTheme.textTertiary(context),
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

  /// Where today's points came from, against each bucket's daily ceiling.
  Widget _buildBreakdown(BuildContext context, bool isDark) {
    final points = _service.dayPoints(DateTime.now());
    final rows =
        <
          ({
            IconData icon,
            Color colour,
            String label,
            String hint,
            int value,
            int cap,
          })
        >[
          (
            icon: Icons.directions_walk_rounded,
            colour: MacroSnapTheme.neonCyan,
            label: 'Movement',
            hint: 'Every 5,000 steps',
            value: points.movement,
            cap: LeaderboardService.movementDailyCap,
          ),
          (
            icon: Icons.restaurant_rounded,
            colour: MacroSnapTheme.neonPurple,
            label: 'Nutrition',
            hint: 'Meals logged + calorie goal',
            value: points.nutrition,
            cap: LeaderboardService.nutritionDailyCap,
          ),
          (
            icon: Icons.checklist_rounded,
            colour: MacroSnapTheme.neonGreen,
            label: 'Habits',
            hint: 'Completed habits',
            value: points.habits,
            cap: LeaderboardService.habitDailyCap,
          ),
          (
            icon: Icons.water_drop_rounded,
            colour: MacroSnapTheme.neonCyan,
            label: 'Hydration',
            hint: 'Water logged + daily goal',
            value: points.hydration,
            cap: LeaderboardService.hydrationDailyCap,
          ),
          (
            icon: Icons.monitor_weight_rounded,
            colour: MacroSnapTheme.neonOrange,
            label: 'Body',
            hint: 'A weigh-in',
            value: points.body,
            cap: LeaderboardService.weighInPoints,
          ),
        ];

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                "Today's points",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                ),
              ),
              const Spacer(),
              Text(
                '${points.total} / ${LeaderboardService.dailyMax}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: MacroSnapTheme.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final row in rows) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: row.colour.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(row.icon, size: 17, color: row.colour),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              row.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF1A1A1A),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                row.hint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: MacroSnapTheme.textTertiary(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: row.cap == 0
                                ? 0
                                : (row.value / row.cap).clamp(0.0, 1.0),
                            minHeight: 5,
                            backgroundColor: MacroSnapTheme.borderSubtle(
                              context,
                            ).withValues(alpha: 0.5),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              row.colour,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${row.value}/${row.cap}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: row.value >= row.cap
                          ? row.colour
                          : MacroSnapTheme.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// The private, invite-only board.
  ///
  /// Pro-gated at the tap rather than hidden: this card is the only place a
  /// user learns the feature exists, so a locked card that opens the plans is
  /// more useful than a card that is not there.
  Widget _buildFriendsCard(BuildContext context, bool isDark) {
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    return GlassCard(
      padding: EdgeInsets.zero,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openFriendsLeague,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonPurple.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.groups_rounded,
                  size: 19,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonPurple,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Friends league',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: titleColour,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: MacroSnapTheme.neonOrange.withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'PRO',
                            style: TextStyle(
                              fontSize: 8.5,
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w900,
                              color: MacroSnapTheme.accentText(
                                context,
                                MacroSnapTheme.neonOrange,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'A private weekly board for the people you invite',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 13,
                color: MacroSnapTheme.textTertiary(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openFriendsLeague() async {
    unawaited(Haptics.light());
    if (!await SubscriptionService.instance.unlocksPro()) {
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const FriendsLeagueScreen()),
    );
  }

  /// The weekly board: District / State / India, live from Firestore.
  ///
  /// Every number is read back from `leaderboard/{week}/scopes/{scope}/entries`
  /// through a listener, so a score posted on someone else's phone shows up
  /// here on its own — no pull-to-refresh, no polling timer, and no "refresh
  /// every second" cost (a listener is pushed to, it does not re-read).
  ///
  /// Reading a board only needs a signed-in account; joining is the separate
  /// step that puts *you* on it. That order matters: a new user can look at
  /// their district before deciding to share their own score.

  /// What pays, how much, and how often — the same table the scoring code uses.
  Widget _buildRules(BuildContext context, bool isDark) {
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final rules = <({String label, String points, String limit})>[
      (label: 'Walk 5,000 steps', points: '+10', limit: 'per 5k, up to 30k'),
      (label: 'Log a meal', points: '+10', limit: 'up to 3 meals'),
      (label: 'Meet your calorie goal', points: '+10', limit: 'once a day'),
      (label: 'Complete a habit', points: '+5', limit: 'up to 3 habits'),
      (label: 'Record a weigh-in', points: '+5', limit: 'once a day'),
      (label: 'Reach your water goal', points: '+5', limit: 'once a day'),
      (label: 'Log a glass of water', points: '+1', limit: 'up to 5'),
    ];
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How points work',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: titleColour,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Points are for doing the habits, not for eating less or losing '
            'weight. Editing or deleting a logged action never pays twice.',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
          const SizedBox(height: 8),
          for (final rule in rules)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rule.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? MacroSnapTheme.darkMutedText
                            : const Color(0xFF3A3A3A),
                      ),
                    ),
                  ),
                  Text(
                    rule.points,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: MacroSnapTheme.accentText(
                        context,
                        MacroSnapTheme.neonGreen,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 92,
                    child: Text(
                      rule.limit,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _weekdayLetter(int weekday) =>
      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][weekday - 1];

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
