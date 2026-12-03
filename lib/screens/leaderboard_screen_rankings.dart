part of 'leaderboard_screen.dart';

extension _LeaderboardRankings on _LeaderboardScreenState {
  Widget _buildRankings(BuildContext context) {
    final remote = LeaderboardRemote.instance;
    final canJoin = remote.canJoin;
    final joined = _service.optIn && _service.hasLocation;
    final needsLocation =
        _scope != LeaderboardScope.india && !_service.hasLocation;
    // The card sits on the dark violet hero gradient, so its text is white
    // rather than the theme's on-surface colour.
    const titleColour = Colors.white;
    final subtle = Colors.white.withValues(alpha: 0.75);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: MacroSnapTheme.habitlyHeroCard(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fitness leaderboard',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: titleColour,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          'MacroSnap community',
                          style: TextStyle(fontSize: 12.5, color: subtle),
                        ),
                        const SizedBox(width: 6),
                        if (joined)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: MacroSnapTheme.neonGreen.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _LiveDot(),
                                SizedBox(width: 4),
                                Text(
                                  'LIVE',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    letterSpacing: 0.6,
                                    fontWeight: FontWeight.w900,
                                    color: MacroSnapTheme.accentText(
                                      context,
                                      MacroSnapTheme.neonGreen,
                                      onHero: true,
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
              ),
              Icon(
                Icons.emoji_events_rounded,
                color: MacroSnapTheme.accentText(
                  context,
                  MacroSnapTheme.neonOrange,
                  onHero: true,
                ),
                size: 26,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Scope tabs ────────────────────────────────────────────
          _buildScopeTabs(context, enabled: canJoin, subtle: subtle),

          if (!canJoin) ...[
            const SizedBox(height: 14),
            Text(
              'Sign in with Google to see the board and join it. Until then '
              'your points stay private on this phone.',
              style: TextStyle(fontSize: 12, height: 1.45, color: subtle),
            ),
          ] else if (needsLocation) ...[
            const SizedBox(height: 14),
            Text(
              _scope == LeaderboardScope.state
                  ? 'Choose your region to see its weekly rankings.'
                  : 'Choose your location to see your local board.',
              style: TextStyle(fontSize: 12, height: 1.45, color: subtle),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _openJoinSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: MacroSnapTheme.neonOrange,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: const Text(
                  'Choose my area',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 14),
            // Where this board is, and what it measures.
            Text(
              '${_scopePlace(context)} · Weekly ranking',
              style: TextStyle(fontSize: 11.5, color: subtle),
            ),
            const SizedBox(height: 10),

            if (_loadingBoard)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: MacroSnapTheme.neonOrange,
                    ),
                  ),
                ),
              )
            else if (_board.error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonPink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _board.notDeployed
                      ? '${_board.error}\nDeploy them with: firebase deploy '
                            '--only firestore:rules'
                      : _board.error!,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: MacroSnapTheme.accentText(
                      context,
                      MacroSnapTheme.neonPink,
                      onHero: true,
                    ),
                  ),
                ),
              )
            else if (_board.rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  joined
                      ? 'Nobody has scored on this board this week yet. Your '
                            'entry goes up as soon as it loads.'
                      : 'Nobody has scored on this board this week yet — join '
                            'and this is the easiest #1 you will ever take.',
                  style: TextStyle(fontSize: 12, height: 1.45, color: subtle),
                ),
              )
            else ...[
              // Five names is what "where do I stand?" needs. The rest of the
              // board is one tap away instead of pushing the week total,
              // breakdown and rules off the page.
              for (
                var i = 0;
                i < _board.rows.length && i < LeaderboardRemote.cardRows;
                i++
              )
                _buildRankRow(context, position: i + 1, row: _board.rows[i]),
              if (_board.rows.length > LeaderboardRemote.cardRows)
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: _openFullBoard,
                    iconAlignment: IconAlignment.end,
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                    label: const Text(
                      'View more',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],

            Divider(height: 22, color: MacroSnapTheme.borderSubtle(context)),

            if (!joined) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _openJoinSheet,
                  style: FilledButton.styleFrom(
                    backgroundColor: MacroSnapTheme.neonOrange,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  child: Text(
                    _service.weekPoints > 0
                        ? 'Join with my ${_service.weekPoints} pts'
                        : 'Join with my district',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Only your name and weekly points are shared — never your '
                'meals, health data or contact details.',
                style: TextStyle(fontSize: 10.5, height: 1.4, color: subtle),
              ),
            ] else ...[
              // ── Your row ──────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your rank: ${_myRankLabel()}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: titleColour,
                      ),
                    ),
                  ),
                  Text(
                    '${_service.weekPoints} pts',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: titleColour,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Scores are reported by the app and are not verified by '
                      'a server yet.',
                      style: TextStyle(fontSize: 10.5, color: subtle),
                    ),
                  ),
                  TextButton(
                    onPressed: _openJoinSheet,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Change',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: MacroSnapTheme.accentText(
                          context,
                          MacroSnapTheme.neonOrange,
                          onHero: true,
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _leave,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 0),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Leave',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: subtle,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Three equal tabs with a single sliding highlight. Taps are ignored when
  /// nobody is signed in, because there is no account to read a board with.
  ///
  /// The highlight is one background that moves between positions. Giving each
  /// tab its own AnimatedContainer meant that for the 180 ms of a switch two
  /// half-transparent pills were on screen at once — a double highlight that
  /// read as one screen blending into another.
  Widget _buildScopeTabs(
    BuildContext context, {
    required bool enabled,
    required Color subtle,
  }) {
    final index = LeaderboardScope.values.indexOf(_scope);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MacroSnapTheme.borderSubtle(context).withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment(-1 + index.toDouble(), 0),
              child: FractionallySizedBox(
                widthFactor: 1 / LeaderboardScope.values.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final scope in LeaderboardScope.values)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: enabled && scope != _scope
                        ? () => _selectScope(scope)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Center(
                        child: Text(
                          switch (scope) {
                            LeaderboardScope.district => 'District',
                            LeaderboardScope.state => 'Region',
                            LeaderboardScope.india => 'Country',
                          },
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: scope == _scope
                                ? const Color(0xFF1A1A1A)
                                : (enabled
                                      ? subtle
                                      : subtle.withValues(alpha: 0.5)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRankRow(
    BuildContext context, {
    required int position,
    required LeaderboardRow row,
  }) {
    final colour = row.isMe ? MacroSnapTheme.neonGreen : Colors.white;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SnapAvatar(
            avatar: row.avatar.isEmpty ? null : row.avatar,
            size: 26,
            fallbackInitial: row.name,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$position. ${row.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: MacroSnapTheme.accentText(context, colour, onHero: true),
              ),
            ),
          ),
          if (row.isMe)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: MacroSnapTheme.neonGreen.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'You',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonGreen,
                    onHero: true,
                  ),
                ),
              ),
            ),
          Text(
            '${row.points} pts',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: MacroSnapTheme.accentText(context, colour, onHero: true),
            ),
          ),
        ],
      ),
    );
  }

  /// "Pune · Maharashtra" style label for the current board.
  String _scopePlace(BuildContext context) {
    final key = _service.district ?? '';
    final district =
        LeaderboardLocations.districtName(_service.stateKey, key) ??
        _titleCase(key);
    final state = LeaderboardRemote.stateName(_service.stateKey ?? '');
    return switch (_scope) {
      LeaderboardScope.district => district.isEmpty ? state : district,
      LeaderboardScope.state => state,
      LeaderboardScope.india => LeaderboardLocations.countryName(
        LeaderboardLocations.countryCode(_service.stateKey),
      ),
    };
  }

  String _myRankLabel() {
    final rank = _board.myRank;
    if (rank == null) return '—';
    if (rank < 0) return '${LeaderboardRemote.boardLimit}+';
    return '#$rank';
  }

  /// Opens the whole board (top [LeaderboardRemote.boardLimit]) for the scope
  /// on screen. The card keeps showing five rows, so this is the only way to
  /// see everyone — and it carries the same area and tab the user is on.
  void _openFullBoard() {
    unawaited(Haptics.light());
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LeaderboardRanksScreen(
          scope: _scope,
          stateKey: _service.stateKey,
          district: _service.district,
        ),
      ),
    );
  }

  String _titleCase(String value) => value
      .split(RegExp(r'[\s-]+'))
      .where((word) => word.isNotEmpty)
      .map((word) => word[0].toUpperCase() + word.substring(1))
      .join(' ');
}

/// The pulsing dot next to LIVE — the board really is push-updated, and the
/// dot is the one bit of motion that says so.
class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.3, end: 1).animate(_controller),
      child: Container(
        width: 5,
        height: 5,
        decoration: const BoxDecoration(
          color: MacroSnapTheme.neonGreen,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
