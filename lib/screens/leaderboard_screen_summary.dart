part of 'leaderboard_screen.dart';

extension _LeaderboardSummary on _LeaderboardScreenState {
  Widget _buildHero() {
    final now = DateTime.now();
    final monthPoints = _pointsPeriod == _PointsPeriod.month
        ? List.generate(
            now.day,
            (index) => DateTime(now.year, now.month, index + 1),
          ).fold(0, (sum, day) => sum + _service.dayPoints(day).total)
        : 0;
    final points = switch (_pointsPeriod) {
      _PointsPeriod.today => _service.todayPoints,
      _PointsPeriod.week => _service.weekPoints,
      _PointsPeriod.month => monthPoints,
    };
    final streak = _service.activeStreak;
    return StitchSurface.hero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: StitchTokens.gutterXs,
            children: [
              for (final period in _PointsPeriod.values)
                ChoiceChip(
                  label: Text(period.label),
                  selected: _pointsPeriod == period,
                  onSelected: (_) => _selectPointsPeriod(period),
                  showCheckmark: false,
                  selectedColor: StitchTokens.surfaceContainerHigh,
                  backgroundColor: StitchTokens.surfaceContainerLow,
                  side: BorderSide.none,
                  labelStyle: StitchTokens.labelSm.copyWith(
                    color: _pointsPeriod == period
                        ? StitchTokens.onSurface
                        : StitchTokens.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: StitchTokens.gutterMd),
          AnimatedValue(
            target: points.toDouble(),
            builder: (_, value) => Text(
              '${value.round()} pts',
              style: StitchTokens.displayLgMobile.copyWith(
                color: StitchTokens.emberOrange,
              ),
            ),
          ),
          if (points == 0)
            const Text(
              'Log meals or habits to start earning points.',
              style: StitchTokens.bodyMd,
            ),
          if (streak > 0)
            Text(
              '$streak-day streak',
              style: StitchTokens.labelSm.copyWith(color: StitchTokens.success),
            ),
          const SizedBox(height: StitchTokens.gutterXs),
          const Text(
            'Public rankings use weekly points.',
            style: StitchTokens.labelSm,
          ),
        ],
      ),
    );
  }

  /// Monday..Sunday strip: which days paid, and how much.
  Widget _buildWeekStrip(BuildContext context, bool isDark) {
    final week = _service.currentWeek;
    final today = DateTime.now();
    return StitchSurface(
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

    return StitchSurface(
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
    return StitchSurface(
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
    return StitchSurface(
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
