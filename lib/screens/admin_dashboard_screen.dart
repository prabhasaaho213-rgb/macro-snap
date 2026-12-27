import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../services/admin_dashboard_service.dart';
import '../widgets/animations.dart';
import '../widgets/admin_gemini_usage_card.dart';
import 'settings_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with WidgetsBindingObserver {
  late Future<AdminDashboardSnapshot> _snapshot = _fetch();
  Future<AdminDashboardSnapshot>? _inFlight;
  AdminDashboardSnapshot? _lastSnapshot;
  DashboardPeriod _period = DashboardPeriod.lifetime;
  Timer? _poll;
  bool _visible = false;
  bool _foreground = true;
  bool _alertsBlocked = false;
  int _usageRevision = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (_visible == visible) return;
    _visible = visible;
    _syncPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    _syncPolling();
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _syncPolling() {
    _poll?.cancel();
    _poll = null;
    if (!_visible || !_foreground) return;
    unawaited(_refresh());
    unawaited(_checkNotificationSettings());
    // The backend caches dashboard snapshots for up to one minute.
    _poll = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_refresh()),
    );
  }

  Future<void> _checkNotificationSettings() async {
    final enabled = await AdminDashboardService.notificationsEnabled();
    if (mounted && enabled != null) setState(() => _alertsBlocked = !enabled);
  }

  Future<AdminDashboardSnapshot> _fetch() =>
      _inFlight ??= _loadSnapshot().whenComplete(() {
        _inFlight = null;
      });

  Future<AdminDashboardSnapshot> _loadSnapshot() async {
    try {
      final data = await AdminDashboardService.fetch();
      _lastSnapshot = data;
      return data;
    } on AdminDashboardAccessDenied {
      // A real denial must never leave private metrics visible as stale data.
      _lastSnapshot = null;
      rethrow;
    }
  }

  Future<void> _refresh() async {
    final request = _fetch();
    setState(() {
      _snapshot = request;
      _usageRevision++;
    });
    try {
      await request;
    } catch (_) {
      // The builder displays the error state.
    }
  }

  Future<void> _openAlerts() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _AdminAlertsSheet(),
    );
  }

  Future<void> _openModeration() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _AdminModerationSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      appBar: AppBar(
        backgroundColor: StitchTokens.surface,
        automaticallyImplyLeading: false,
        titleSpacing: StitchTokens.pageMargin,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            LocalizedText(
              AppText.uiOWNERCONSOLEa80af8,
              style: StitchTokens.labelSm,
            ),
            LocalizedText(AppText.dashboard, style: StitchTokens.headlineLg),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: appLabel(context, AppText.uiLabeld612730f16f6),
            style: IconButton.styleFrom(
              foregroundColor: StitchTokens.onSurfaceVariant,
              backgroundColor: StitchTokens.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: StitchTokens.borderMd,
              ),
            ),
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            onPressed: () =>
                Navigator.push(context, habitFlowRoute(const SettingsScreen())),
            tooltip: appLabel(context, AppText.settings),
            style: IconButton.styleFrom(
              foregroundColor: StitchTokens.onSurfaceVariant,
              backgroundColor: StitchTokens.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: StitchTokens.borderMd,
              ),
            ),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<AdminDashboardSnapshot>(
          future: _snapshot,
          builder: (context, state) {
            final data = state.data ?? _lastSnapshot;
            if (data == null &&
                state.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (data == null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LocalizedText(
                        AppText.uiDashboardUnavailable,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _refresh,
                        child: const LocalizedText(AppText.tryAgain),
                      ),
                    ],
                  ),
                ),
              );
            }
            return _overview(context, data);
          },
        ),
      ),
    );
  }

  Widget _overview(BuildContext context, AdminDashboardSnapshot data) {
    final date = data.asOf.toLocal();
    final localizations = MaterialLocalizations.of(context);
    final updated = localizations.formatShortDate(date);
    final time = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(date));
    final period = data.periods[_period];
    final revenue = period?.grossRevenuePaise ?? data.grossRevenuePaise;
    final payments = period?.recordedPayments ?? data.recordedPayments;
    final rupees = (revenue / 100).toStringAsFixed(2);
    final playTotal = data.playConsoleTotals[_period];
    final playDate = DateTime.tryParse(data.playConsoleAsOf ?? '');
    final metrics = [
      (
        icon: Icons.people_alt_outlined,
        title: appLabel(context, AppText.uiLabela002e72ab6bc),
        value: playTotal,
        detail: playTotal == null
            ? 'Play Console data unavailable for this period'
            : playDate == null
            ? 'Google Play user-install report'
            : 'Play Console report through ${localizations.formatShortDate(playDate)}',
      ),
      (
        icon: Icons.insights_outlined,
        title: appLabel(context, AppText.uiLabeld8fc11b03820),
        value: data.activeUsers,
        detail:
            'Signed-in Play users active in the last ${data.activeDays} days',
      ),
      (
        icon: Icons.person_outline_rounded,
        title: appLabel(context, AppText.uiLabel053ff3c74e20),
        value: data.freeUsers,
        detail: 'Free tier',
      ),
      (
        icon: Icons.workspace_premium_outlined,
        title: appLabel(context, AppText.uiLabel16047f055af4),
        value: data.proUsers,
        detail: 'Active Pro access',
      ),
    ];
    final subscriptions = [
      if (data.activeProUsers case final int count)
        (
          title: appLabel(context, AppText.uiLabel163f3464fb46),
          subtitle: appLabel(context, AppText.uiLabel1124d8709e05),
          value: count,
        ),
      if (data.activeSubscribers case final int count)
        (
          title: appLabel(context, AppText.uiLabel4cb867898cb2),
          subtitle: appLabel(context, AppText.uiLabel635dfeab48e2),
          value: count,
        ),
    ];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        children: [
          if (_alertsBlocked) ...[
            ListTile(
              tileColor: Theme.of(context).colorScheme.surfaceContainer,
              leading: const Icon(Icons.notifications_off_outlined),
              title: const LocalizedText(
                AppText.uiAdminNotificationsAreOff115960,
              ),
              subtitle: const LocalizedText(
                AppText.uiOpenAndroidNotificationSettingsToEnableAdmin2c1e68,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: AdminDashboardService.openNotificationSettings,
            ),
            const SizedBox(height: 12),
          ],
          if (data.periods.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final option in DashboardPeriod.values)
                    if (data.periods.containsKey(option)) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(option.label),
                          selected: _period == option,
                          showCheckmark: false,
                          backgroundColor: StitchTokens.surfaceContainerLow,
                          selectedColor: StitchTokens.emberOrange,
                          side: BorderSide.none,
                          shape: const StadiumBorder(),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          labelStyle: StitchTokens.labelSm.copyWith(
                            color: _period == option
                                ? StitchTokens.onPrimaryContainer
                                : StitchTokens.onSurface,
                          ),
                          onSelected: (_) => setState(() => _period = option),
                        ),
                      ),
                    ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          StitchSurface.hero(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(
                  AppText.uiRECORDEDGROSSREVENUE725aa3,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '\u20b9$rupees',
                  style: StitchTokens.displayLgMobile.copyWith(
                    color: StitchTokens.emberOrange,
                  ),
                ),
                const SizedBox(height: 8),
                LocalizedPhrase(
                  AppPhrase.uiPhrase9bd3036c459d,
                  [payments.toString()],
                  style: StitchTokens.bodyMd.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
                if (period != null &&
                    (period.playRecordedPayments > 0 ||
                        period.playOtherCurrencies.isNotEmpty)) ...[
                  const SizedBox(height: StitchTokens.gutterSm),
                  if (period.playRecordedPayments > 0)
                    Text(
                      'Google Play · ₹${(period.playGrossRevenuePaise / 100).toStringAsFixed(2)}',
                      style: StitchTokens.monoSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  for (final entry in period.playOtherCurrencies.entries)
                    Text(
                      'Google Play · ${entry.key} ${(entry.value.amountMinor / math.pow(10, entry.value.minorDigits)).toStringAsFixed(entry.value.minorDigits)}',
                      style: StitchTokens.monoSm.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                ],
                if (payments == 0 &&
                    (period?.playOtherCurrencies.isEmpty ?? true)) ...[
                  const SizedBox(height: StitchTokens.gutterSm),
                  LocalizedText(
                    AppText.uiNoRevenueDataForThisRange,
                    style: StitchTokens.bodyMd.copyWith(
                      color: MacroSnapTheme.heroMutedText(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: StitchTokens.gutterLg),
          const LocalizedText(
            AppText.uiGooglePlayUsers,
            style: StitchTokens.titleLg,
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          LocalizedText(
            AppText.uiPlayInstallTotalsArriveInGoogleReports47284b,
            style: StitchTokens.bodyMd.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: StitchTokens.gutterMd),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = StitchTokens.gutterMd;
              final oneColumn =
                  constraints.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(14) > 21;
              final width = oneColumn
                  ? constraints.maxWidth
                  : (constraints.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final metric in metrics)
                    Container(
                      width: width,
                      decoration: StitchTokens.cardDecoration(
                        color: StitchTokens.cardSurface,
                        borderRadius: StitchTokens.borderLg,
                      ),
                      padding: const EdgeInsets.all(StitchTokens.gutterLg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  metric.title,
                                  style: StitchTokens.labelSm.copyWith(
                                    color: StitchTokens.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Icon(
                                metric.icon,
                                size: 18,
                                color: metric.title == 'Pro on Google Play'
                                    ? StitchTokens.success
                                    : metric.title == 'Active users'
                                    ? StitchTokens.emberOrange
                                    : StitchTokens.secondary,
                              ),
                            ],
                          ),
                          const SizedBox(height: StitchTokens.gutterXs),
                          Text(
                            metric.value?.toString() ?? '—',
                            style: StitchTokens.monoLg.copyWith(
                              color: metric.title == 'Pro on Google Play'
                                  ? StitchTokens.success
                                  : StitchTokens.onSurface,
                            ),
                          ),
                          const SizedBox(height: StitchTokens.gutterXs),
                          Text(
                            metric.detail,
                            style: StitchTokens.labelSm.copyWith(
                              color: StitchTokens.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          if (subscriptions.isNotEmpty) ...[
            const SizedBox(height: StitchTokens.gutterLg),
            const LocalizedText(
              AppText.subscriptions,
              style: StitchTokens.titleLg,
            ),
            const SizedBox(height: StitchTokens.gutterSm),
            Container(
              decoration: StitchTokens.cardDecoration(
                color: StitchTokens.cardSurface,
                borderRadius: StitchTokens.borderLg,
              ),
              child: Column(
                children: [
                  for (var i = 0; i < subscriptions.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        color: StitchTokens.outlineVariant,
                      ),
                    ListTile(
                      title: Text(
                        subscriptions[i].title,
                        style: StitchTokens.titleMd,
                      ),
                      subtitle: Text(
                        subscriptions[i].subtitle,
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                      trailing: Text(
                        '${subscriptions[i].value}',
                        style: StitchTokens.monoLg.copyWith(
                          color: i == 0
                              ? StitchTokens.emberOrange
                              : StitchTokens.secondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: StitchTokens.gutterLg),
          AdminGeminiUsageCard(revision: _usageRevision),
          const SizedBox(height: StitchTokens.gutterLg),
          const LocalizedText(
            AppText.uiAdminTools,
            style: StitchTokens.titleLg,
          ),
          const SizedBox(height: StitchTokens.gutterSm),
          StitchSurface.interactive(
            onTap: _openAlerts,
            child: const Row(
              children: [
                Icon(
                  Icons.notifications_outlined,
                  color: StitchTokens.secondary,
                ),
                SizedBox(width: StitchTokens.gutterMd),
                Expanded(
                  child: LocalizedText(
                    AppText.uiAdminAlerts1db2f2,
                    style: StitchTokens.titleMd,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: StitchTokens.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: StitchTokens.gutterSm),
          StitchSurface.interactive(
            onTap: _openModeration,
            child: const Row(
              children: [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  color: StitchTokens.secondary,
                ),
                SizedBox(width: StitchTokens.gutterMd),
                Expanded(
                  child: LocalizedText(
                    AppText.uiManageLeaderboardUsers,
                    style: StitchTokens.titleMd,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: StitchTokens.onSurfaceVariant,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LocalizedPhrase(AppPhrase.uiPhrasee8ec4298ce42, [
            updated.toString(),
            time.toString(),
          ], style: TextStyle(color: MacroSnapTheme.textSecondary(context))),
        ],
      ),
    );
  }
}

class _AdminAlertsSheet extends StatefulWidget {
  const _AdminAlertsSheet();

  @override
  State<_AdminAlertsSheet> createState() => _AdminAlertsSheetState();
}

class _AdminAlertsSheetState extends State<_AdminAlertsSheet> {
  late Future<List<AdminAlert>> _alerts = AdminDashboardService.getAlerts();
  String? _updating;

  Future<void> _acknowledge(String id) async {
    if (_updating != null) return;
    setState(() => _updating = id);
    try {
      await AdminDashboardService.acknowledgeAlert(id);
      if (mounted) setState(() => _alerts = AdminDashboardService.getAlerts());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LocalizedText(AppText.uiCouldNotAcknowledgeTheAlerte496e7),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .64,
      child: SafeArea(
        child: FutureBuilder<List<AdminAlert>>(
          future: _alerts,
          builder: (context, snapshot) {
            final alerts = snapshot.data;
            return ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: StitchTokens.pageMargin,
              ),
              children: [
                const LocalizedText(
                  AppText.uiAdminAlerts1db2f2,
                  style: StitchTokens.headlineMd,
                ),
                const SizedBox(height: StitchTokens.gutterMd),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Center(child: CircularProgressIndicator())
                else if (alerts == null)
                  TextButton(
                    onPressed: () => setState(
                      () => _alerts = AdminDashboardService.getAlerts(),
                    ),
                    child: const LocalizedText(
                      AppText.uiCouldnTLoadAlertsRetrybd4bae,
                    ),
                  )
                else if (alerts.isEmpty)
                  const LocalizedText(AppText.uiNoAlertsYet)
                else
                  for (final alert in alerts)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: StitchTokens.gutterSm,
                      ),
                      child: StitchSurface.interactive(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(alert.title, style: StitchTokens.titleMd),
                            Text(localizations.formatShortDate(alert.sentAt)),
                            if (alert.acknowledged)
                              const LocalizedText(AppText.uiAcknowledgedd87cdf)
                            else
                              TextButton(
                                onPressed: _updating == null
                                    ? () => _acknowledge(alert.id)
                                    : null,
                                child: const LocalizedText(
                                  AppText.uiAcknowledge,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AdminModerationSheet extends StatefulWidget {
  const _AdminModerationSheet();

  @override
  State<_AdminModerationSheet> createState() => _AdminModerationSheetState();
}

class _AdminModerationSheetState extends State<_AdminModerationSheet> {
  final _email = TextEditingController();
  ModerationUser? _user;
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final email = _email.text.trim();
    if (email.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _message = null;
      _user = null;
    });
    try {
      final user = await AdminDashboardService.findModerationUser(email);
      if (mounted) setState(() => _user = user);
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _act(String action) async {
    final user = _user;
    if (user == null || _busy) return;
    final description = switch (action) {
      'reset_week' => 'Reset ${user.name}’s points for this week?',
      'suspend' => 'Suspend ${user.name} from the leaderboard?',
      _ => 'Restore ${user.name} to the leaderboard?',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const LocalizedText(AppText.uiConfirmModeration),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText(AppText.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText(AppText.uiConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await AdminDashboardService.moderateUser(user.uid, action);
      final updated = await AdminDashboardService.findModerationUser(
        user.email,
      );
      if (mounted) {
        setState(() {
          _user = updated;
          _message = 'Action saved';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Could not save this action. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      8,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 20,
    ),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .62,
      child: ListView(
        children: [
          const LocalizedText(
            AppText.uiAlertsModerationcebfe7,
            style: StitchTokens.headlineMd,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: appLabel(context, AppText.uiLabel294c5b578e26),
              suffixIcon: IconButton(
                onPressed: _busy ? null : _search,
                icon: const Icon(Icons.search),
              ),
            ),
            onSubmitted: (_) => _search(),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_message!),
            ),
          if (_user case final user?) ...[
            const SizedBox(height: 16),
            StitchSurface.interactive(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: StitchTokens.titleMd),
                  Text(user.email),
                  LocalizedPhrase(AppPhrase.uiPhrasedef5b03d7ffb, [
                    user.week.toString(),
                  ]),
                  if (user.reset)
                    const LocalizedText(AppText.uiWeeklyPointsReset),
                  if (user.suspended)
                    const LocalizedText(AppText.uiSuspendedFromLeaderboard),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _busy || user.reset
                        ? null
                        : () => _act('reset_week'),
                    child: const LocalizedText(AppText.uiResetWeeklyPoints),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () => _act(user.suspended ? 'restore' : 'suspend'),
                    child: Text(
                      user.suspended
                          ? 'Restore to leaderboard'
                          : 'Suspend from leaderboard',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
