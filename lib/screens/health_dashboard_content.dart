part of 'health_dashboard_screen.dart';

extension _HealthDashboardContent on _HealthDashboardScreenState {
  Widget _buildBody(BuildContext context, bool isDark) {
    if (!_health._initialized) {
      return const Center(child: CircularProgressIndicator());
    }
    // Health Connect being unavailable is NOT a dead end any more: the phone's
    // own step counter is enough, so the dashboard shows as soon as that is
    // running.
    if (!_health._connected) {
      return _buildConnectState(context, isDark);
    }
    return _buildDashboard(context, isDark);
  }

  /// Nothing is counting yet. The phone's own step sensor is offered first —
  /// it needs no Health Connect and no extra app — so a user who declines the
  /// health platform still gets steps, a ring and movement points.
  Widget _buildConnectState(BuildContext context, bool isDark) {
    final sensor = StepCounterService.instance;
    final sensorSupported = sensor.supported;
    final denied = sensor.permissionDenied;
    final failed = sensor.failed && !denied;
    // Name the actual reason instead of showing the same card forever: a
    // denied permission and a phone with no counter need different actions.
    final title = sensorSupported
        ? (denied ? 'Allow step access' : 'Count your steps')
        : appLabel(context, AppText.uiLabelb44790761aa5);
    final body = sensorSupported
        ? (denied
              ? 'Android is blocking "Physical activity", so the phone\'s '
                    'step sensor cannot start. Allow it in app permissions.'
              : failed
              ? 'The phone step sensor could not start. Try enabling it again.'
              : 'Allow "Physical activity" to count steps on this phone, '
                    'even when offline. Health Connect is optional.')
        : 'This device does not provide a step counter or step detector to '
              'MacroSnap. Health Connect can supply steps when available.';
    return SafeArea(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            AnimatedEntrance(
              animate: false,
              delayMs: 40,
              child: _buildIconCard(
                context,
                isDark,
                icon: Icons.directions_walk_rounded,
                iconColor: MacroSnapTheme.neonGreen,
                backgroundColor: MacroSnapTheme.neonGreen.withValues(
                  alpha: 0.12,
                ),
                title: title,
                body: body,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: sensorSupported
                    ? _health._connectPhoneSteps
                    : (_health._available ? _health._connectHealth : null),
                icon: Icon(
                  sensorSupported
                      ? Icons.directions_walk_rounded
                      : Icons.link_rounded,
                  size: 20,
                ),
                label: Text(
                  sensorSupported
                      ? appLabel(context, AppText.uiLabelfc2068b143d4)
                      : appLabel(context, AppText.connectHealthConnect),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: MacroSnapTheme.neonGreen,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
            if (denied) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => unawaited(openAppSettings()),
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: const LocalizedText(AppText.uiOpenAppPermissions),
                ),
              ),
            ],
            if (sensorSupported && _health._available) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _health._connectHealth,
                icon: const Icon(Icons.link_rounded),
                label: const LocalizedText(AppText.connectHealthConnect),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  /// Permissions granted: the live dashboard, arranged like health_activity:
  /// the step hero, the eaten/burned row, the step target, the Health Connect
  /// state and the streak — with the sync caveats demoted to single lines.
  Widget _buildDashboard(BuildContext context, bool isDark) {
    final goal = _stepGoal;
    final eaten = MealStore.instance.todayCalories;
    final connected = _health._hasReadPermission;

    return RefreshIndicator(
      onRefresh: _health._refresh,
      color: StitchTokens.emberOrange,
      backgroundColor: StitchTokens.surfaceContainer,
      child: SingleChildScrollView(
        // Always scrollable so pull-to-refresh works even when the content is
        // shorter than the screen — without it the gesture did nothing on tall
        // phones, which is why the manual refresh looked broken.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          StitchTokens.pageMargin,
          StitchTokens.gutterXs,
          StitchTokens.pageMargin,
          StitchTokens.gutterXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sensorSection(() {
              final steps = _health._stepsNow ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildStepsHero(
                    context,
                    isDark,
                    steps: steps,
                    progress: (steps / goal).clamp(0.0, 1.0),
                  ),
                  if (StepLimit.reached(steps)) ...[
                    const SizedBox(height: StitchTokens.gutterMd),
                    _buildStepLimitCard(context, isDark),
                  ],
                ],
              );
            }),
            const SizedBox(height: StitchTokens.gutterLg),
            _sensorSection(() => _buildBalanceCard(
              context,
              burned: _health._caloriesShown,
              eaten: eaten,
              mealCount: MealStore.instance.todayMeals.length,
              estimated: _health._usesPhoneCalorieEstimate,
            )),
            const SizedBox(height: StitchTokens.gutterLg),
            _sensorSection(() => ListenableBuilder(
              listenable: LeaderboardService.instance,
              builder: (context, _) => StepsHistoryCard(
                days: LeaderboardService.instance.stepDays,
                goal: goal,
                todaySteps: _health._stepsNow,
                weightKg: DietPlanService.instance.profile?.weightKg,
              ),
            )),
            const SizedBox(height: StitchTokens.gutterMd),
            AnimatedEntrance(animate: false, delayMs: 160, child: _buildStepTargetRow()),
            const SizedBox(height: StitchTokens.gutterMd),
            AnimatedEntrance(
              animate: false,
              delayMs: 190,
              child: _buildStreakCard(context, isDark),
            ),
            if (_health._available) ...[
              const SizedBox(height: StitchTokens.gutterMd),
              AnimatedEntrance(
                animate: false,
                delayMs: 210,
                child: connected
                    ? _buildHealthConnectRow()
                    : _buildHealthConnectCard(context, isDark),
              ),
            ],
            if (_health._loadFailed) ...[
              const SizedBox(height: StitchTokens.gutterMd),
              StitchSurface.hairline(
                child: Row(
                  children: [
                    const Expanded(child: LocalizedText(AppText.uiHealthConnectSyncFailed)),
                    TextButton.icon(
                      onPressed: _health._refresh,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const LocalizedText(AppText.uiRetry),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: StitchTokens.gutterMd),
            _sensorSection(() => Column(
              children: [
                Text(
                  _health._lastUpdated == null
                      ? appLabel(context, AppText.uiLabelb234bb456806)
                      : _updatedLabel(),
                  textAlign: TextAlign.center,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterXs),
                Text(
                  _stepSourceLabel(),
                  textAlign: TextAlign.center,
                  style: StitchTokens.labelSm.copyWith(color: StitchTokens.outline),
                ),
              ],
            )),
            const SizedBox(height: StitchTokens.gutterLg),
          ],
        ),
      ),
    );
  }

  /// Rebuild sensor-dependent sections without rebuilding the static cards.
  Widget _sensorSection(Widget Function() builder) => ValueListenableBuilder<int>(
    valueListenable: _health._sensorRevision,
    builder: (context, _, _) => builder(),
  );

  /// The mock's step-target row: the goal, the way to change it, and the
  /// source caveat beneath, so the number is never a dead end.
  Widget _buildStepTargetRow() {
    return StitchSurface(
      onTap: _pickGoal,
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: StitchTokens.borderMd,
            ),
            child: const Icon(
              Icons.directions_walk_rounded,
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(AppText.dailyStepTarget, style: StitchTokens.titleMd),
                const SizedBox(height: StitchTokens.gutterXs),
                LocalizedPhrase(AppPhrase.uiPhrasebcc7ab3bb6a9, [(_thousands(_stepGoal)).toString()],
                  style: StitchTokens.monoSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: StitchTokens.outline),
        ],
      ),
    );
  }

  /// The connected state of the mock's last row: one line, not a card.
  Widget _buildHealthConnectRow() {
    return StitchSurface.interactive(
      child: Row(
        children: [
          const Icon(Icons.sync_rounded, size: 20, color: StitchTokens.success),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(AppText.uiHealthConnect, style: StitchTokens.titleMd),
                Text(
                  _updatedLabel(),
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: StitchTokens.gutterSm,
              vertical: StitchTokens.gutterXs,
            ),
            decoration: BoxDecoration(
              color: StitchTokens.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
            ),
            child: LocalizedText(AppText.uiActive923406,
              style: StitchTokens.labelSm.copyWith(color: StitchTokens.success),
            ),
          ),
        ],
      ),
    );
  }

  /// Shown the moment a free account reaches the daily step ceiling.
  ///
  /// Deliberately here and not in Settings: this is the moment the number stops
  /// moving, which is the only moment an upgrade answers what the user is
  /// looking at.
  Widget _buildStepLimitCard(BuildContext context, bool isDark) {
    return StitchSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonOrange.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.lock_rounded,
                  size: 18,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonOrange,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LocalizedText(AppText.uiDailyStepLimitReached,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'The free plan records '
                      '${_thousands(StepLimit.freeDaily)} steps a day. Your '
                      'phone keeps counting — Pro shows and scores every step.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _openStepsPro,
              style: FilledButton.styleFrom(
                backgroundColor: MacroSnapTheme.neonOrange,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
              child: const LocalizedText(AppText.uiUnlockUnlimitedSteps),
            ),
          ),
        ],
      ),
    );
  }

  /// The optional Health Connect upgrade, offered from the running dashboard.
  ///
  /// Steps already work from the phone's own sensor, so this is deliberately a
  /// choice and not a gate: connecting adds a watch's records (de-duplicated)
  /// and the calories-burned figures that only the health platform has.
  Widget _buildHealthConnectCard(BuildContext context, bool isDark) {
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    return StitchSurface(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonCyan.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.watch_rounded,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonCyan,
                  ),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LocalizedText(AppText.uiAddHealthConnect,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: titleColour,
                      ),
                    ),
                    const SizedBox(height: 2),
                    LocalizedText(AppText.uiOptionalIncludesAWatchSStepsAnde4da45,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _health._connectHealth,
              icon: const Icon(Icons.link_rounded, size: 18),
              label: const LocalizedText(AppText.connectHealthConnect),
              style: OutlinedButton.styleFrom(
                foregroundColor: MacroSnapTheme.accentText(
                  context,
                  MacroSnapTheme.neonCyan,
                ),
                side: BorderSide(
                  color: MacroSnapTheme.neonCyan.withValues(alpha: 0.55),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Which single source feeds the numbers above. Naming both used to imply
  /// the two were added together; one number, one source.
  String _stepSourceLabel() {
    if (_health._healthIsSource) {
      return 'Steps and calories: Health Connect';
    }
    if (_health._hasReadPermission) {
      return 'Steps: phone sensor · calories: Health Connect';
    }
    if (StepCounterService.instance.active) {
      return 'Steps: phone sensor · calories: estimated in app';
    }
    return 'No step source is running — allow activity access to start.';
  }

  String _updatedLabel() {
    final at = _health._lastUpdated;
    if (at == null) return '';
    final diff = DateTime.now().difference(at).inSeconds;
    if (diff < 5) return 'Live · just updated';
    if (diff < 60) return 'Updated ${diff}s ago';
    final mins = diff ~/ 60;
    return 'Updated ${mins}m ago';
  }
}
