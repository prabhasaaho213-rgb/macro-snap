import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../core/haptics.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../services/friends_league_service.dart';
import '../services/gemini_service.dart';
import '../services/invite_analytics.dart';
import '../services/league_invite.dart';
import '../services/leaderboard_remote.dart';
import '../widgets/snap_avatar.dart';
import '../services/subscription_service.dart';
import 'subscription_screen.dart';

/// A private weekly board for people you invite — a Pro feature.
///
/// The numbers are not this screen's own: the backend scores the week once with
/// the same table the public board uses and writes a row into every league the
/// account belongs to. This page only creates/joins leagues, shows the invite
/// code and renders the rows.
class FriendsLeagueScreen extends StatefulWidget {
  const FriendsLeagueScreen({super.key, this.initialCode});

  /// The code an invite link carried (`.../join/ABC123`). Applied once, after
  /// the boards load, so an invite is one tap instead of typing a code.
  final String? initialCode;

  @override
  State<FriendsLeagueScreen> createState() => _FriendsLeagueScreenState();
}

class _FriendsLeagueScreenState extends State<FriendsLeagueScreen> {
  bool _loading = true;
  bool _pro = false;
  bool _busy = false;
  String? _error;
  List<FriendsLeague> _leagues = const [];
  String? _selectedId;

  /// A link's code is applied exactly once, even though [_load] runs again
  /// after joining, upgrading and returning from another screen.
  bool _inviteHandled = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  FriendsLeague? get _selected {
    for (final league in _leagues) {
      if (league.id == _selectedId) return league;
    }
    return _leagues.isEmpty ? null : _leagues.first;
  }

  /// Loads the Pro state, pushes this week's score, then reads the boards.
  ///
  /// The score push runs before the read so the rows this screen paints are the
  /// ones the server just wrote, not last visit's.
  Future<void> _load({bool sync = true}) async {
    var pro = await SubscriptionService.instance.unlocksPro();
    if (!mounted) return;
    if (!pro && widget.initialCode != null && !_inviteHandled) {
      // Try the join even though this account looks free: the server may grant
      // an invite trial (INVITE_TRIAL_DAYS). Without one it answers
      // pro_required and nothing is joined, so the code stays parked.
      pro = await _tryInviteJoin();
      if (!mounted) return;
    }
    if (!pro) {
      setState(() {
        _pro = false;
        _loading = false;
      });
      // The code is NOT consumed here: after upgrading, this screen reloads
      // and the invite is applied then.
      if (widget.initialCode != null) {
        _toast(
          'Joining a league needs MacroSnap Pro — your invite is saved for '
          'after you upgrade.',
        );
      }
      return;
    }
    setState(() {
      _pro = true;
      _error = null;
      if (_leagues.isEmpty) _loading = true;
    });
    try {
      if (sync) await FriendsLeagueService.instance.syncScore();
      final leagues = await FriendsLeagueService.instance.list();
      if (!mounted) return;
      setState(() {
        _leagues = leagues;
        _selectedId = leagues.any((l) => l.id == _selectedId)
            ? _selectedId
            : (leagues.isEmpty ? null : leagues.first.id);
        _loading = false;
      });
      await _maybeApplyInvite();
    } on FriendsLeagueException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your leagues. Check your connection.';
        _loading = false;
      });
    }
  }

  /// Attempts the invite join for an account the app believes is free.
  ///
  /// Returns true when the server accepted it (an invite trial was granted).
  /// The parked code is cleared only on success, so a refusal leaves it for
  /// after an upgrade.
  Future<bool> _tryInviteJoin() async {
    final code = widget.initialCode;
    if (code == null || _inviteHandled) return false;
    _inviteHandled = true;
    await InviteAnalytics.log(InviteAnalytics.joinAttempt, code: code);
    try {
      final displayName = await LeaderboardRemote.publicName();
      await FriendsLeagueService.instance.join(
        code: code,
        displayName: displayName,
      );
      await LeagueInvite.clear();
      await InviteAnalytics.log(InviteAnalytics.joinOk, code: code);
      // The join may have come with a Pro window; read it before deciding
      // whether the paywall still applies.
      await SubscriptionService.instance.verifyServerSubscription();
      if (!mounted) return false;
      _toast('You joined the league');
      return true;
    } on FriendsLeagueException catch (e) {
      await InviteAnalytics.log(InviteAnalytics.joinFail, code: code);
      if (mounted) _toast(e.message);
      return false;
    } catch (_) {
      await InviteAnalytics.log(InviteAnalytics.joinFail, code: code);
      return false;
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _perform(
    Future<FriendsLeague> Function() action,
    String done,
  ) async {
    setState(() => _busy = true);
    try {
      final league = await action();
      if (!mounted) return;
      setState(() => _selectedId = league.id);
      await _load(sync: false);
      _toast(done);
    } on FriendsLeagueException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Could not reach friends leagues. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Joins the league an invite link named, once.
  ///
  /// Runs after the boards are loaded so an invite to a league this account is
  /// already in just selects it instead of calling join and getting an error.
  Future<void> _maybeApplyInvite() async {
    final code = widget.initialCode;
    if (code == null || _inviteHandled) return;
    _inviteHandled = true;
    await InviteAnalytics.log(InviteAnalytics.screenOpen, code: code);

    final existing = _leagues.where((l) => l.code == code).toList();
    if (existing.isNotEmpty) {
      // Already in it: nothing left for the invite to do.
      await LeagueInvite.clear();
      if (mounted) setState(() => _selectedId = existing.first.id);
      _toast('You are already in ${existing.first.name}');
      return;
    }

    // Ask what the code points at first: an expired invite or a full league
    // deserves its own answer instead of a generic failure after the join.
    try {
      final preview = await FriendsLeagueService.instance.previewInvite(code);
      if (preview.full) {
        _toast('That league is full.');
        return;
      }
    } on FriendsLeagueException catch (e) {
      _toast(e.message);
      return;
    } catch (_) {
      // Offline preflight — let the join itself decide.
    }

    final displayName = await LeaderboardRemote.publicName();
    if (!mounted) return;
    await InviteAnalytics.log(InviteAnalytics.joinAttempt, code: code);
    await _perform(() async {
      final league = await FriendsLeagueService.instance.join(
        code: code,
        displayName: displayName,
      );
      await LeagueInvite.clear();
      await InviteAnalytics.log(InviteAnalytics.joinOk, code: code);
      return league;
    }, 'You joined the league');
  }

  Future<String?> _askForText({
    required String title,
    required String hint,
    required String action,
    int maxLength = 30,
    bool code = false,
  }) async {
    final controller = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ModalRoute<dynamic>? dialogRoute;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        dialogRoute = ModalRoute.of(dialogContext);
        return AlertDialog(
          backgroundColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLength: maxLength,
            textCapitalization: code
                ? TextCapitalization.characters
                : TextCapitalization.sentences,
            inputFormatters: code
                ? [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]'))]
                : null,
            decoration: InputDecoration(hintText: hint),
            onSubmitted: (value) =>
                Navigator.of(dialogContext).pop(value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: Text(action),
            ),
          ],
        );
      },
    );
    await dialogRoute?.completed;
    controller.dispose();
    return result == null || result.isEmpty ? null : result;
  }

  Future<void> _create() async {
    unawaited(Haptics.light());
    final name = await _askForText(
      title: 'Name your league',
      hint: 'Gym buddies',
      action: 'Create',
    );
    if (name == null || !mounted) return;
    final displayName = await LeaderboardRemote.publicName();
    if (!mounted) return;
    await _perform(
      () => FriendsLeagueService.instance.create(
        name: name,
        displayName: displayName,
      ),
      'League created — share the code',
    );
  }

  Future<void> _join() async {
    unawaited(Haptics.light());
    final code = await _askForText(
      title: 'Join a league',
      hint: 'ABC123',
      action: 'Join',
      maxLength: 6,
      code: true,
    );
    if (code == null || !mounted) return;
    final displayName = await LeaderboardRemote.publicName();
    if (!mounted) return;
    await _perform(
      () => FriendsLeagueService.instance.join(
        code: code.toUpperCase(),
        displayName: displayName,
      ),
      'You joined the league',
    );
  }

  Future<void> _joinOpenSquad() async {
    unawaited(Haptics.light());
    final displayName = await LeaderboardRemote.publicName();
    if (!mounted) return;
    await _perform(
      () =>
          FriendsLeagueService.instance.joinOpenSquad(displayName: displayName),
      'You joined your district squad',
    );
  }

  Future<void> _leave(FriendsLeague league) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave this league?'),
        content: Text(
          'You will come off "${league.name}" and its board. The last member '
          'to leave deletes the league for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await FriendsLeagueService.instance.leave(league.id);
      if (!mounted) return;
      setState(() => _selectedId = null);
      await _load(sync: false);
      _toast('You left ${league.name}');
    } on FriendsLeagueException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('Could not leave the league. Check your connection.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyCode(FriendsLeague league) async {
    // The link, not the bare code: it carries the league, the Pro note and a
    // working install path, which six characters on a clipboard do not.
    await Clipboard.setData(
      ClipboardData(
        text:
            'Join my MacroSnap friends league "${league.name}".\n\n'
            'You need MacroSnap Pro to join a league.\n\n'
            'Tap to join: ${GeminiService.serverUrl}/join/${league.code}\n'
            'Or enter this code in the app: ${league.code}',
      ),
    );
    _toast('Invite link copied');
  }

  Future<void> _shareCode(FriendsLeague league) async {
    unawaited(Haptics.light());
    // A real link, not just a code: it opens the league in the app when it is
    // installed, and the backend route sends everyone else to the Play Store.
    // The code stays visible for anyone who prefers to type it.
    await Share.share(
      'Join my MacroSnap friends league "${league.name}".\n\n'
      // The requirement goes first and on its own line: an invitee who is not
      // Pro would otherwise tap the link, install, and only then find the
      // league locked.
      'You need MacroSnap Pro to join a league.\n\n'
      'Tap to join: ${GeminiService.serverUrl}/join/${league.code}\n'
      'Or enter this code in the app: ${league.code}\n\n'
      'Not installed? The link opens the Play Store.',
    );
  }

  /// A QR of the join link, for an invite across a table or from an iPhone.
  Future<void> _showQr(FriendsLeague league) async {
    unawaited(Haptics.light());
    final url = '${GeminiService.serverUrl}/join/${league.code}';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: StitchTokens.surfaceContainer,
        title: const Text('Scan to join'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(
              data: url,
              size: 210,
              backgroundColor: Colors.white,
              eyeStyle: const QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: Colors.black,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              league.code,
              style: const TextStyle(
                letterSpacing: 4,
                fontWeight: FontWeight.w900,
                color: StitchTokens.onSurface,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _openSubscription() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubscriptionScreen()),
    );
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark
          ? MacroSnapTheme.surfaceDark
          : MacroSnapTheme.surfaceLight,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 20,
            color: isDark ? Colors.white : const Color(0xFF1A1A1A),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Friends league',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_pro && _leagues.isNotEmpty)
            IconButton(
              tooltip: 'Create or join a league',
              icon: const Icon(Icons.group_add_outlined),
              onPressed: _busy ? null : _showLeagueActions,
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onPressed: _busy ? null : () => unawaited(_load()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: MacroSnapTheme.neonOrange,
        backgroundColor: isDark
            ? MacroSnapTheme.cardDark
            : MacroSnapTheme.surfaceLight,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          children: _buildBody(context, isDark),
        ),
      ),
    );
  }

  List<Widget> _buildBody(BuildContext context, bool isDark) {
    if (_loading) {
      return const [
        SizedBox(
          height: 260,
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: MacroSnapTheme.neonOrange,
              ),
            ),
          ),
        ),
      ];
    }

    if (!_pro) return [_buildProCard(context)];

    if (_error != null && _leagues.isEmpty) {
      return [
        _buildErrorCard(context),
        const SizedBox(height: 14),
        _buildActions(context),
      ];
    }

    if (_leagues.isEmpty) {
      return [
        _buildEmptyCard(context, isDark),
        const SizedBox(height: 14),
        _buildActions(context),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy ? null : _joinOpenSquad,
          icon: const Icon(Icons.public_rounded),
          label: const Text('Join open district squad'),
        ),
      ];
    }

    final league = _selected!;
    return [
      if (_leagues.length > 1) ...[
        _buildLeagueChips(context),
        const SizedBox(height: 14),
      ],
      if (league.code.isNotEmpty) ...[
        _buildInviteCard(context, league),
        const SizedBox(height: 14),
      ],
      _buildBoardCard(league),
      const SizedBox(height: 8),
      Center(
        child: TextButton.icon(
          onPressed: _busy ? null : () => _leave(league),
          icon: const Icon(Icons.logout_rounded, size: 16),
          label: Text('Leave ${league.name}'),
          style: TextButton.styleFrom(
            foregroundColor: MacroSnapTheme.textTertiary(context),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      const SizedBox(height: 4),
      _buildActions(context),
    ];
  }

  Widget _buildProCard(BuildContext context) {
    return StitchSurface.hero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: StitchTokens.primaryContainer.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'PRO',
              style: TextStyle(
                fontSize: 9.5,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w900,
                color: MacroSnapTheme.accentText(
                  context,
                  StitchTokens.primaryContainer,
                  onHero: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Friends league is a Pro feature',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create a private weekly board and invite the people you actually '
            'compete with. Only members see the names and points on it.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: MacroSnapTheme.heroMutedText(context),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _openSubscription,
              style: FilledButton.styleFrom(
                backgroundColor: StitchTokens.primaryContainer,
                foregroundColor: StitchTokens.onPrimaryContainer,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              child: const Text(
                'See Pro plans',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MacroSnapTheme.neonPink.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        _error!,
        style: TextStyle(
          fontSize: 12,
          height: 1.45,
          color: MacroSnapTheme.accentText(context, MacroSnapTheme.neonPink),
        ),
      ),
    );
  }

  Widget _buildEmptyCard(BuildContext context, bool isDark) {
    return StitchSurface.hero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: StitchTokens.primaryContainer.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.groups_rounded,
              size: 22,
              color: MacroSnapTheme.accentText(
                context,
                StitchTokens.emberOrange,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No active leagues',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create a private weekly league, join with an invite code, or '
            'match into an open district squad. Only names and points are shared.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.5,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLeagueActions() async {
    final action = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(
              'Friends League',
              style: Theme.of(sheetContext).textTheme.headlineSmall,
            ),
            ListTile(
              leading: const Icon(Icons.key_rounded),
              title: const Text('Join with code'),
              onTap: () => Navigator.pop(sheetContext, 0),
            ),
            ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: const Text('Create league'),
              onTap: () => Navigator.pop(sheetContext, 1),
            ),
            ListTile(
              leading: const Icon(Icons.public_rounded),
              title: const Text('Join open district squad'),
              onTap: () => Navigator.pop(sheetContext, 2),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 2) {
      await _joinOpenSquad();
      return;
    }
    if (action == 1) {
      await _create();
    } else {
      await _join();
    }
  }

  Widget _buildActions(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Create'),
            style: FilledButton.styleFrom(
              backgroundColor: StitchTokens.primaryContainer,
              foregroundColor: StitchTokens.onPrimaryContainer,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _join,
            icon: const Icon(Icons.key_rounded, size: 18),
            label: const Text('Join'),
            style: OutlinedButton.styleFrom(
              foregroundColor: MacroSnapTheme.textSecondary(context),
              padding: const EdgeInsets.symmetric(vertical: 13),
              side: BorderSide(color: MacroSnapTheme.borderSubtle(context)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLeagueChips(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final league in _leagues)
          ChoiceChip(
            label: Text(league.name),
            selected: league.id == (_selected?.id ?? ''),
            onSelected: _busy
                ? null
                : (_) {
                    unawaited(Haptics.light());
                    setState(() => _selectedId = league.id);
                  },
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: league.id == (_selected?.id ?? '')
                  ? StitchTokens.onPrimaryContainer
                  : StitchTokens.onSurfaceVariant,
            ),
            selectedColor: StitchTokens.primaryContainer,
            backgroundColor: StitchTokens.surfaceContainer,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
      ],
    );
  }

  Widget _buildInviteCard(BuildContext context, FriendsLeague league) {
    return StitchSurface.hero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.groups_rounded,
                size: 22,
                color: MacroSnapTheme.accentText(
                  context,
                  StitchTokens.emberOrange,
                  onHero: true,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  league.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              if (league.isOwner)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: StitchTokens.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    'OWNER',
                    style: TextStyle(
                      fontSize: 8.5,
                      letterSpacing: 0.6,
                      fontWeight: FontWeight.w900,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${league.memberCount} '
            '${league.memberCount == 1 ? 'member' : 'members'} · this week',
            style: TextStyle(
              fontSize: 11.5,
              color: MacroSnapTheme.heroMutedText(context),
            ),
          ),
          // The inviter's half of the loop: a name, so sending an invite has a
          // visible result instead of a silent one.
          if (league.invitedNames.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '${league.invitedNames.take(2).join(' and ')} joined with '
              'your invite',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: MacroSnapTheme.heroMutedText(context),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerLow,
              borderRadius: StitchTokens.borderLg,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Invite code',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        league.code,
                        style: TextStyle(
                          fontFamily: StitchTokens.fontMono,
                          fontSize: 18,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: StitchTokens.emberOrange,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copy code',
                  onPressed: () => _copyCode(league),
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 19,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                IconButton(
                  tooltip: 'Show invite QR',
                  onPressed: () => _showQr(league),
                  icon: Icon(
                    Icons.qr_code_2_rounded,
                    size: 19,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                IconButton(
                  tooltip: 'Share invite',
                  onPressed: () => _shareCode(league),
                  icon: Icon(
                    Icons.ios_share_rounded,
                    size: 19,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoardCard(FriendsLeague league) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('This week', style: StitchTokens.titleLg),
            const Spacer(),
            Text(
              'Resets Monday',
              style: StitchTokens.labelSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        if (league.rows.isEmpty)
          const StitchSurface.interactive(
            child: Text('No points yet. Log meals or habits to start ranking.'),
          )
        else
          for (var i = 0; i < league.rows.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: StitchTokens.gutterSm),
              child: _FriendRow(position: i + 1, row: league.rows[i]),
            ),
        const SizedBox(height: StitchTokens.gutterSm),
        Text(
          'Points use the same meal, habit, water, weigh-in and step rules as the public board.',
          style: StitchTokens.labelSm.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// One line of the private board: rank, name, and this week's points.
class _FriendRow extends StatelessWidget {
  final int position;
  final FriendsLeagueRow row;

  const _FriendRow({required this.position, required this.row});

  @override
  Widget build(BuildContext context) {
    return StitchSurface.interactive(
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$position',
              textAlign: TextAlign.center,
              style: StitchTokens.monoSm.copyWith(
                color: row.isMe
                    ? StitchTokens.emberOrange
                    : position == 1
                    ? StitchTokens.macroCarbs
                    : StitchTokens.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          // The member's chosen picture, so a friend looks the same on this
          // board as on their own Profile. No avatar yet → their initial.
          SnapAvatar(
            avatar: row.avatar.isEmpty ? null : row.avatar,
            size: 40,
            fallbackInitial: row.name,
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.isMe ? '${row.name} (You)' : row.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchTokens.titleMd.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
                if (row.mealStreakDays > 0)
                  Text(
                    '${row.mealStreakDays}-day meal streak',
                    style: StitchTokens.bodyMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: StitchTokens.gutterSm),
          Text(
            '${row.points} pts',
            style: StitchTokens.monoSm.copyWith(
              color: row.isMe
                  ? StitchTokens.emberOrange
                  : StitchTokens.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
