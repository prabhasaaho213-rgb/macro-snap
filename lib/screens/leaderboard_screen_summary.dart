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
    final joined = _service.optIn && _service.hasLocation;
    final place = _locationLabel();
    String formatPoints(int value) => value.toString().replaceAllMapped(
      RegExp(r'\B(?=(?:\d{3})+$)'),
      (_) => ',',
    );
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedValue(
                      target: points.toDouble(),
                      builder: (_, value) => Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${formatPoints(value.round())} ',
                              style: StitchTokens.displayLgMobile.copyWith(
                                color: StitchTokens.emberOrange,
                              ),
                            ),
                            TextSpan(
                              text: appLabel(context, AppText.uiLabel8c32e612bdc2),
                              style: StitchTokens.titleMd.copyWith(
                                color: StitchTokens.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      joined
                          ? 'Ranked ${_myRankLabel()} in $place'
                          : streak > 0
                          ? '$streak-day streak'
                          : 'Public rankings use weekly points.',
                      softWrap: true,
                      style: joined
                          ? StitchTokens.bodyMd.copyWith(
                              color: StitchTokens.onSurfaceVariant,
                            )
                          : StitchTokens.labelSm.copyWith(
                              color: streak > 0
                                  ? StitchTokens.success
                                  : StitchTokens.onSurfaceVariant,
                            ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: StitchTokens.surfaceContainerHigh,
                  borderRadius: StitchTokens.borderLg,
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: StitchTokens.macroCarbs,
                  size: 26,
                ),
              ),
            ],
          ),
          if (points == 0) ...[
            const SizedBox(height: StitchTokens.gutterXs),
            const LocalizedText(AppText.uiLogMealsOrHabitsToStartEarning482964,
              style: StitchTokens.bodyMd,
            ),
          ],
        ],
      ),
    );
  }

  /// Monday..Sunday strip: which days paid, and how much.
  Widget _buildWeekStrip(BuildContext context) {
    final week = _service.currentWeek;
    final today = DateTime.now();
    return StitchSurface(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: LocalizedText(AppText.uiDayWisePointsa30077,
                  style: StitchTokens.titleLg.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
              ),
              LocalizedText(AppText.uiMonSun1c67f5,
                style: StitchTokens.monoSm.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: StitchTokens.gutterMd),
          Row(
            children: [
              for (final (:date, :points) in week)
                Expanded(
                  child: Column(
                    children: [
                      Builder(
                        builder: (context) {
                          final isToday = _sameDay(date, today);
                          final barHeight = points.total <= 0
                              ? 2.0
                              : (points.total /
                                        LeaderboardService.dailyMax *
                                        48)
                                    .clamp(8.0, 48.0);
                          final barColor = isToday
                              ? StitchTokens.emberOrange
                              : points.total >= LeaderboardService.dailyMax
                              ? StitchTokens.success
                              : StitchTokens.secondary;
                          return Container(
                            height: 56,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.all(
                              StitchTokens.gutterXs,
                            ),
                            decoration: BoxDecoration(
                              color: StitchTokens.surfaceContainer,
                              borderRadius: StitchTokens.borderMd,
                              border: isToday
                                  ? Border.all(color: StitchTokens.emberOrange)
                                  : null,
                            ),
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              height: barHeight,
                              decoration: BoxDecoration(
                                color: barColor,
                                borderRadius: StitchTokens.borderSm,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${points.total}',
                        style: StitchTokens.monoSm.copyWith(
                          color: _sameDay(date, today)
                              ? StitchTokens.emberOrange
                              : StitchTokens.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      Text(
                        _weekdayLetter(date.weekday),
                        style: StitchTokens.labelSm.copyWith(
                          color: _sameDay(date, today)
                              ? StitchTokens.emberOrange
                              : StitchTokens.onSurfaceVariant,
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
            colour: StitchTokens.secondary,
            label: appLabel(context, AppText.uiLabel49ba63e89af6),
            hint: 'Every 5,000 steps',
            value: points.movement,
            cap: LeaderboardService.movementDailyCap,
          ),
          (
            icon: Icons.restaurant_rounded,
            colour: StitchTokens.macroProtein,
            label: appLabel(context, AppText.nutrition),
            hint: 'Meals logged + calorie goal',
            value: points.nutrition,
            cap: LeaderboardService.nutritionDailyCap,
          ),
          (
            icon: Icons.checklist_rounded,
            colour: StitchTokens.emberOrange,
            label: appLabel(context, AppText.habits),
            hint: 'Completed habits',
            value: points.habits,
            cap: LeaderboardService.habitDailyCap,
          ),
          (
            icon: Icons.water_drop_rounded,
            colour: StitchTokens.secondary,
            label: appLabel(context, AppText.uiLabel1d9605ff4a17),
            hint: 'Water logged + daily goal',
            value: points.hydration,
            cap: LeaderboardService.hydrationDailyCap,
          ),
          (
            icon: Icons.monitor_weight_rounded,
            colour: StitchTokens.emberOrange,
            label: appLabel(context, AppText.uiLabel6ccaa6415b5e),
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
              LocalizedText(AppText.uiTodaySPoints6323e3,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: StitchTokens.onSurface,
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
                                    ? StitchTokens.onSurface
                                    : StitchTokens.onSurface,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                row.hint,
                                softWrap: true,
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
    const titleColour = StitchTokens.onSurface;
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
                  color: StitchTokens.secondary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.groups_rounded,
                  size: 19,
                  color: MacroSnapTheme.accentText(
                    context,
                    StitchTokens.secondary,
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
                        LocalizedText(AppText.friendsLeague,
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
                            color: StitchTokens.emberOrange.withValues(
                              alpha: 0.16,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: LocalizedText(AppText.uiPRO7821a0,
                            style: TextStyle(
                              fontSize: 8.5,
                              letterSpacing: 0.6,
                              fontWeight: FontWeight.w900,
                              color: MacroSnapTheme.accentText(
                                context,
                                StitchTokens.emberOrange,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    LocalizedText(AppText.uiAPrivateWeeklyBoardForThePeopleaa4da5,
                      softWrap: true,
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
    const titleColour = StitchTokens.onSurface;
    final rules = <({String label, String points, String limit})>[
      (label: appLabel(context, AppText.uiLabelb5fa534ee9f0), points: '+10', limit: 'per 5k, up to 30k'),
      (label: appLabel(context, AppText.uiLabel286a326e6191), points: '+10', limit: 'up to 3 meals'),
      (label: appLabel(context, AppText.uiLabela79fea5a62ad), points: '+10', limit: 'once a day'),
      (label: appLabel(context, AppText.uiLabelf233a7cd6b00), points: '+5', limit: 'up to 3 habits'),
      (label: appLabel(context, AppText.uiLabel5bef02a2aee3), points: '+5', limit: 'once a day'),
      (label: appLabel(context, AppText.uiLabel0171e180a043), points: '+5', limit: 'once a day'),
      (label: appLabel(context, AppText.uiLabel5b0a10d3ce82), points: '+1', limit: 'up to 5'),
    ];
    return StitchSurface(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LocalizedText(AppText.uiHowPointsWork22c0f1,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: titleColour,
            ),
          ),
          const SizedBox(height: 4),
          LocalizedText(AppText.uiPointsAreForDoingTheHabitsNotc3c420,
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
                            : StitchTokens.onSurfaceVariant,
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
                        StitchTokens.emberOrange,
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
