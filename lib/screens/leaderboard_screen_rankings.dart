part of 'leaderboard_screen.dart';

extension _LeaderboardRankings on _LeaderboardScreenState {
  Widget _buildRankings(BuildContext context) {
    final remote = LeaderboardRemote.instance;
    final canJoin = remote.canJoin;
    final joined = _service.optIn && _service.hasLocation;
    final needsLocation =
        _scope != LeaderboardScope.india && !_service.hasLocation;
    const subtle = StitchTokens.onSurfaceVariant;

    return Container(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildScopeTabs(context, enabled: canJoin, subtle: subtle),

          if (canJoin && !needsLocation) ...[
            const SizedBox(height: StitchTokens.gutterSm),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: StitchTokens.gutterXs,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _locationLabel(),
                      softWrap: true,
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _openJoinSheet,
                    icon: const Icon(Icons.edit_location_alt_rounded, size: 14),
                    label: const Text('Change area'),
                    style: TextButton.styleFrom(
                      foregroundColor: StitchTokens.primary,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: StitchTokens.labelSm,
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (!canJoin) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(StitchTokens.gutterLg),
              decoration: const BoxDecoration(
                color: StitchTokens.cardSurface,
                borderRadius: StitchTokens.borderLg,
              ),
              child: Text(
                'Sign in with Google to see the board and join it. Until then '
                'your points stay private on this phone.',
                style: StitchTokens.bodyMd.copyWith(color: subtle),
              ),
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
                  backgroundColor: StitchTokens.emberOrange,
                  foregroundColor: StitchTokens.onPrimaryContainer,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: const Text(
                  'Choose my area',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: StitchTokens.gutterMd),

            if (_loadingBoard)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: StitchTokens.emberOrange,
                    ),
                  ),
                ),
              )
            else if (_board.error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: StitchTokens.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _board.notDeployed
                      ? 'Rankings are temporarily unavailable. Try again later.'
                      : _board.error!,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: MacroSnapTheme.accentText(
                      context,
                      StitchTokens.error,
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

            if (canJoin)
              Divider(height: 22, color: MacroSnapTheme.borderSubtle(context)),

            if (!joined && canJoin) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _openJoinSheet,
                  style: FilledButton.styleFrom(
                    backgroundColor: StitchTokens.emberOrange,
                    foregroundColor: StitchTokens.onPrimaryContainer,
                    shape: const StadiumBorder(),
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
            ] else if (joined) ...[
              // ── Your row ──────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your rank: ${_myRankLabel()}',
                      style: StitchTokens.titleMd.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                  ),
                  Text(
                    '${_service.weekPoints} pts',
                    style: StitchTokens.monoSm.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Scores are calculated on the server from your logged '
                      'meals, habits and steps.',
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
                          StitchTokens.emberOrange,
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
        color: StitchTokens.surfaceContainerLow,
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
                    color: StitchTokens.surfaceContainerHigh,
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
                            LeaderboardScope.state => 'State',
                            LeaderboardScope.india => 'Country',
                          },
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: scope == _scope
                                ? StitchTokens.onSurface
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
    final rankColor = position == 1
        ? StitchTokens.macroCarbs
        : StitchTokens.onSurfaceVariant;
    final textColor = row.isMe
        ? StitchTokens.emberOrange
        : StitchTokens.onSurface;
    final formattedPoints = row.points.toString().replaceAllMapped(
      RegExp(r'\B(?=(?:\d{3})+$)'),
      (_) => ',',
    );
    return Container(
      margin: const EdgeInsets.only(bottom: StitchTokens.gutterSm),
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: StitchTokens.borderLg,
        border: row.isMe ? Border.all(color: StitchTokens.emberOrange) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '#$position',
              style: StitchTokens.monoSm.copyWith(color: rankColor),
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          SnapAvatar(
            avatar: row.avatar.isEmpty ? null : row.avatar,
            size: 36,
            fallbackInitial: row.name,
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Text(
              row.isMe ? '${row.name} (You)' : row.name,
              softWrap: true,
              style: StitchTokens.titleMd.copyWith(color: textColor),
            ),
          ),
          const SizedBox(width: StitchTokens.gutterSm),
          Text(
            '$formattedPoints pts',
            style: StitchTokens.monoSm.copyWith(color: textColor),
          ),
        ],
      ),
    );
  }

  String _locationLabel() {
    final state = LeaderboardRemote.stateName(_service.stateKey ?? '');
    final country = LeaderboardLocations.countryName(
      LeaderboardLocations.countryCode(_service.stateKey),
    );
    final districtKey = _service.district ?? '';
    final district =
        LeaderboardLocations.districtName(_service.stateKey, districtKey) ??
        _titleCase(districtKey);
    return switch (_scope) {
      LeaderboardScope.district => [
        district,
        state,
        country,
      ].where((part) => part.isNotEmpty).join(' · '),
      LeaderboardScope.state => [
        state,
        country,
      ].where((part) => part.isNotEmpty).join(' · '),
      LeaderboardScope.india => country,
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
