import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/admin_dashboard_service.dart';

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
      _inFlight ??= AdminDashboardService.fetch()
          .then((data) {
            _lastSnapshot = data;
            return data;
          })
          .whenComplete(() {
            _inFlight = null;
          });

  Future<void> _refresh() async {
    final request = _fetch();
    setState(() {
      _snapshot = request;
    });
    try {
      await request;
    } catch (_) {
      // The builder displays the error state.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Refresh dashboard',
            icon: const Icon(Icons.refresh_rounded),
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
                      const Text(
                        'Dashboard unavailable',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _refresh,
                        child: const Text('Try again'),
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
        title: 'Total users',
        value: playTotal,
        detail: playTotal == null
            ? 'Play Console data unavailable for this period'
            : playDate == null
            ? 'Play Console user installs'
            : 'Play Console user installs through ${localizations.formatShortDate(playDate)}',
      ),
      (
        icon: Icons.insights_outlined,
        title: 'Active users',
        value: data.activeUsers,
        detail: 'On Google Play installs in the last ${data.activeDays} days',
      ),
      (
        icon: Icons.person_outline_rounded,
        title: 'Free users',
        value: data.freeUsers,
        detail: 'Free tier',
      ),
      (
        icon: Icons.workspace_premium_outlined,
        title: 'Pro on Google Play',
        value: data.proUsers,
        detail: 'Active Pro access',
      ),
    ];
    final subscriptions = [
      if (data.activeProUsers case final int count)
        (
          title: 'Active Pro users',
          subtitle: 'Paid or time-limited Pro access across all installs',
          value: count,
        ),
      if (data.activeSubscribers case final int count)
        (
          title: 'Active subscribers',
          subtitle: 'Current subscriptions across all installs',
          value: count,
        ),
    ];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          if (_alertsBlocked) ...[
            ListTile(
              tileColor: Theme.of(context).colorScheme.surfaceContainer,
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('Admin notifications are off'),
              subtitle: const Text(
                'Open Android notification settings to enable Admin alerts.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: AdminDashboardService.openNotificationSettings,
            ),
            const SizedBox(height: 12),
          ],
          if (data.periods.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              children: [
                for (final option in DashboardPeriod.values)
                  if (data.periods.containsKey(option))
                    ChoiceChip(
                      label: Text(option.label),
                      selected: _period == option,
                      onSelected: (_) => setState(() => _period = option),
                    ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Container(
            decoration: MacroSnapTheme.habitlyHeroCard(context),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recorded gross revenue',
                  style: TextStyle(
                    color: MacroSnapTheme.heroMutedText(context),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '\u20b9$rupees',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  '$payments recorded Razorpay payments across all installs',
                  style: TextStyle(
                    color: MacroSnapTheme.heroMutedText(context),
                  ),
                ),
              ],
            ),
          ),
          for (final metric in subscriptions) ...[
            const SizedBox(height: 12),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              tileColor: Theme.of(context).colorScheme.surfaceContainer,
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(metric.title),
              subtitle: Text(metric.subtitle),
              trailing: Text(
                '${metric.value}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Google Play users',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            'Active, Free and Pro reflect signed-in Google Play accounts.',
            style: TextStyle(color: MacroSnapTheme.textSecondary(context)),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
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
                      decoration: MacroSnapTheme.habitlyCard(context),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(metric.icon, color: MacroSnapTheme.neonOrange),
                          const SizedBox(height: 10),
                          Text(
                            metric.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            metric.value?.toString() ?? '—',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          Text(
                            metric.detail,
                            style: TextStyle(
                              color: MacroSnapTheme.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Updated $updated at $time',
            style: TextStyle(color: MacroSnapTheme.textSecondary(context)),
          ),
        ],
      ),
    );
  }
}
