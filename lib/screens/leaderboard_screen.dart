import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../data/india_districts.dart' show matchesSearch;
import '../data/leaderboard_locations.dart';
import '../data/leaderboard_repository.dart';
import '../services/crash_reporting.dart';
import '../services/leaderboard_remote.dart';
import '../services/leaderboard_service.dart' show LeaderboardService;
import '../services/subscription_service.dart';
import '../widgets/animations.dart';
import '../widgets/snap_avatar.dart';
import 'friends_league_screen.dart';
import 'leaderboard_ranks_screen.dart';
import 'subscription_screen.dart';

part 'leaderboard_screen_join.dart';
part 'leaderboard_screen_rankings.dart';
part 'leaderboard_screen_summary.dart';

/// Fitness points — what the user earned this week, where those points came
/// from, and the leaderboard scopes they will rank in.
///
/// Opened only from Home's Quick Actions: this is a "how am I doing" page, not
/// a fifth tab, and it should not compete with Home, Scan, Habits or Health.
///
/// Points are computed by [LeaderboardService] from the app's own stores, so
/// the numbers here are never a separate copy that can drift from the meal log,
/// the habits, the water log, a weigh-in or the step count.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({
    super.key,
    this.repository = const RemoteLeaderboardRepository(),
    this.state = const LocalLeaderboardState(),
  });

  final LeaderboardRepository repository;
  final LeaderboardState state;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

enum _PointsPeriod {
  today('Today'),
  week('This week'),
  month('This month');

  const _PointsPeriod(this.label);
  final String label;
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  LeaderboardState get _service => widget.state;
  LeaderboardRepository get _repository => widget.repository;

  /// Which board is on screen. District is the default because it is the one
  /// a user can plausibly top; the other two are a tap away.
  LeaderboardScope _scope = LeaderboardScope.district;
  LeaderboardBoard _board = LeaderboardBoard.empty;
  // True until the first listener answer: without this the card painted its
  // "nobody has scored yet" empty state on the first frames and then swapped
  // to the real rows.
  _PointsPeriod _pointsPeriod = _PointsPeriod.week;

  void _selectPointsPeriod(_PointsPeriod period) {
    setState(() => _pointsPeriod = period);
  }

  bool _loadingBoard = true;
  bool _publishing = false;

  /// A score change that landed while a write was in flight, so the newer total
  /// is not dropped.
  bool _pendingPublish = false;

  /// Bumped on every (re)subscribe so a snapshot from the board that was on
  /// screen before a tab switch cannot paint itself under the new tab.
  int _listenToken = 0;

  /// The live board listener and the debounce for republishing our own score.
  StreamSubscription<LeaderboardBoard>? _boardSub;
  Timer? _publishTimer;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChanged);
    unawaited(_loadLocations());
    unawaited(_refresh());
  }

  Future<void> _loadLocations() async {
    try {
      await LeaderboardLocations.load();
      if (mounted) setState(() {});
    } catch (error, stack) {
      logError('LeaderboardScreen.loadLocations', error, stack);
    }
  }

  @override
  void dispose() {
    _boardSub?.cancel();
    _publishTimer?.cancel();
    _service.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    _schedulePublish();
  }

  /// Pushes a score change out shortly after it happens, so the board other
  /// people are watching moves while this page is open instead of waiting for
  /// the next visit. Debounced: three water glasses in a row are one write.
  void _schedulePublish() {
    if (!_service.optIn || !_service.hasLocation) return;
    _publishTimer?.cancel();
    _publishTimer = Timer(
      const Duration(milliseconds: 900),
      () => unawaited(_publish()),
    );
  }

  Future<void> _refresh() async {
    await _service.load();
    // Re-reads today from the stores: opening the page after a meal logged on
    // another tab must show that meal's points, not the ones from last open.
    await _service.sync();

    // The RANKING NAMES come from the board listener, so subscribe to it before
    // the network work below. It used to run last, after restore + publish —
    // two round-trips — and the list sat blank (or on its skeleton) for the
    // length of them on every open, which is the "names take a few seconds"
    // the page showed.
    //
    // A fresh install does not know its area until the restore answers, so that
    // case waits for it; everyone else is listening while it is in flight.
    final wasState = _service.stateKey;
    final wasDistrict = _service.district;
    var listening = _service.hasLocation ? _listen() : null;
    await _repository.restoreFromServer();
    // The restore is the account's copy of the area and can correct what is on
    // the device; if it did, the board subscribed above is the wrong one.
    final moved =
        wasState != _service.stateKey || wasDistrict != _service.district;
    if (listening == null || moved) listening = _listen();
    // The write is the slow part and changes only this user's row — the board
    // is already on screen while it happens.
    await _publish();
    await listening;
  }

  /// Sends this week's activity to the server, which scores it and writes the
  /// public boards.
  ///
  /// Called on open, on pull-to-refresh, after joining and after a score
  /// change (debounced). The phone sends facts only — the server decides the
  /// points — so what this page shows and what the board holds cannot drift.
  Future<void> _publish() async {
    if (!_service.optIn || !_service.hasLocation) return;
    if (_publishing) {
      // Do not drop a change that arrived mid-write: run again when this one
      // finishes, so joining at 0 and then earning is never lost.
      _pendingPublish = true;
      return;
    }
    _publishing = true;
    try {
      do {
        _pendingPublish = false;
        await _repository.syncWithServer();
      } while (_pendingPublish);
    } finally {
      _publishing = false;
    }
  }

  /// (Re)subscribes the visible board. Called on open, on a scope change and
  /// after joining or moving.
  ///
  /// Browsing needs only a signed-in account: India is readable straight away,
  /// and the district/state boards once an area is set. Joining is what puts
  /// this user's own score on them.
  Future<void> _listen() async {
    final token = ++_listenToken;
    await _boardSub?.cancel();
    _boardSub = null;
    if (token != _listenToken) return;
    final remote = _repository;
    final canBrowse =
        remote.canJoin &&
        (_scope == LeaderboardScope.india || _service.hasLocation);
    if (!canBrowse) {
      if (!mounted || token != _listenToken) return;
      setState(() {
        _board = LeaderboardBoard.empty;
        _loadingBoard = false;
      });
      return;
    }
    if (!mounted || token != _listenToken) return;
    final week = LeaderboardRemote.weekId();
    final stateKey = _service.stateKey;
    final districtKey = LeaderboardRemote.slug(_service.district ?? '');
    // Paint the last board this device saw while Firestore answers, so the
    // names are on screen immediately (and something is readable offline).
    if (_board.rows.isEmpty) {
      final cached = await remote.cachedBoard(
        week: week,
        scope: _scope,
        stateKey: stateKey,
        districtKey: districtKey,
      );
      if (!mounted || token != _listenToken) return;
      if (cached != null) setState(() => _board = cached);
    }
    setState(() => _loadingBoard = _board.rows.isEmpty);
    _boardSub = remote
        .watch(
          week: week,
          scope: _scope,
          stateKey: stateKey,
          districtKey: districtKey,
        )
        .listen((board) {
          if (!mounted || token != _listenToken) return;
          setState(() {
            _board = board;
            _loadingBoard = false;
          });
          unawaited(
            remote.cacheBoard(
              week: week,
              scope: _scope,
              stateKey: stateKey,
              districtKey: districtKey,
              board: board,
            ),
          );
        });
  }

  Future<void> _openJoinSheet() async {
    unawaited(Haptics.light());
    await _loadLocations();
    if (!mounted) return;
    final result = await showModalBottomSheet<_LeaderboardLocation>(
      context: context,
      isScrollControlled: true,
      // An opaque sheet over a dimmed page. A transparent route made the page
      // underneath repaint through the sheet while it opened, closed or made
      // room for the keyboard — the two screens blended for a moment.
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(),
      barrierColor: Colors.black54,
      useSafeArea: true,
      builder: (_) => _JoinSheet(
        initialStateKey: _service.stateKey,
        initialDistrict: _service.district,
      ),
    );
    if (result == null) return;
    final moved =
        result.stateKey != _service.stateKey ||
        LeaderboardRemote.slug(result.district) !=
            LeaderboardRemote.slug(_service.district ?? '');
    if (moved && mounted) {
      _listenToken++;
      setState(() {
        _board = LeaderboardBoard.empty;
        _loadingBoard = true;
      });
    }
    await _service.setProfile(
      optIn: true,
      stateKey: result.stateKey,
      district: result.district,
    );
    // Joining writes the board on the SERVER. If that cannot be reached, say
    // so: the join is saved on this device and the next sync retries, but the
    // user must not be left believing they are already ranked.
    final synced = await _repository.syncWithServer();
    if (!mounted) return;
    if (synced == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LocalizedText(AppText.uiJoinedOnThisDeviceYourScoreWill67d11e,
          ),
        ),
      );
    }
    await _listen();
  }

  Future<void> _leave() async {
    // The server owns the public row, so it is asked FIRST. If it cannot be
    // reached the local flag stays "joined": believing you left while the
    // board still shows your name is worse than an honest failure.
    final left = await _repository.leaveOnServer();
    if (!mounted) return;
    if (!left) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: LocalizedText(AppText.uiCouldNotLeaveTheLeaderboardCheckYourf48d31,
          ),
        ),
      );
      return;
    }
    await _service.setProfile(optIn: false);
    await _listen();
  }

  void _selectScope(LeaderboardScope scope) {
    if (scope == _scope) return;
    unawaited(Haptics.light());
    setState(() {
      _scope = scope;
      // Drop the previous board's rows and rank at once: showing the district's
      // numbers under the India tab for a frame is the "two screens" look a
      // switch used to have.
      _board = LeaderboardBoard.empty;
      _loadingBoard = true;
    });
    unawaited(_listen());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      appBar: AppBar(
        centerTitle: true,
        leadingWidth: 60,
        leading: IconButton(
          tooltip: appLabel(context, AppText.back),
          style: IconButton.styleFrom(
            minimumSize: const Size(40, 40),
            maximumSize: const Size(40, 40),
            padding: EdgeInsets.zero,
            backgroundColor: StitchTokens.surfaceContainer,
            foregroundColor: StitchTokens.onSurfaceVariant,
            shape: const RoundedRectangleBorder(
              borderRadius: StitchTokens.borderMd,
            ),
          ),
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: StitchTokens.pageMargin),
            child: TextButton.icon(
              onPressed: _openFriendsLeague,
              icon: const Icon(Icons.groups_rounded, size: 16),
              label: const LocalizedText(AppText.uiLeague7f06ea),
              style: TextButton.styleFrom(
                foregroundColor: StitchTokens.primary,
                backgroundColor: StitchTokens.surfaceContainer,
                padding: const EdgeInsets.symmetric(
                  horizontal: StitchTokens.gutterMd,
                  vertical: StitchTokens.gutterSm,
                ),
                textStyle: StitchTokens.labelSm,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
        title: const LocalizedText(AppText.leaderboard, style: StitchTokens.headlineMd),
        backgroundColor: StitchTokens.surface,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        color: StitchTokens.emberOrange,
        backgroundColor: StitchTokens.surfaceContainerHigh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          children: [
            AnimatedEntrance(delayMs: 20, child: _buildHero()),
            const SizedBox(height: 14),
            AnimatedEntrance(delayMs: 45, child: _buildRankings(context)),
            const SizedBox(height: 14),
            AnimatedEntrance(delayMs: 120, child: _buildWeekStrip(context)),
            const SizedBox(height: 14),
            AnimatedEntrance(
              delayMs: 170,
              child: _buildBreakdown(context, isDark),
            ),
            const SizedBox(height: 14),
            AnimatedEntrance(delayMs: 210, child: _buildRules(context, isDark)),
            const SizedBox(height: 14),
            AnimatedEntrance(
              delayMs: 240,
              child: _buildFriendsCard(context, isDark),
            ),
          ],
        ),
      ),
    );
  }
}
