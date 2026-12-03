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
        : 'Phone step sensor unavailable';
    final body = sensorSupported
        ? (denied
              ? 'Android is blocking "Physical activity", so the phone\'s '
                    'step sensor cannot start. Allow it in app permissions.'
              : failed
              ? 'The phone step sensor could not start. Try enabling it again.'
              : 'Allow "Physical activity" to count steps using your phone. '
                    'Health Connect is optional.')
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
                      ? 'Enable step counting'
                      : 'Connect Health Connect',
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
                  label: const Text('Open app permissions'),
                ),
              ),
            ],
            if (sensorSupported && _health._available) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _health._connectHealth,
                icon: const Icon(Icons.link_rounded),
                label: const Text('Connect Health Connect'),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  /// Permissions granted: the live dashboard.
  Widget _buildDashboard(BuildContext context, bool isDark) {
    final steps = _health._stepsNow ?? 0;
    final cals = _health._caloriesShown;
    final goal = _stepGoal;
    final progress = (steps / goal).clamp(0.0, 1.0);
    final eaten = MealStore.instance.todayCalories;

    return RefreshIndicator(
      onRefresh: _health._refresh,
      color: MacroSnapTheme.neonGreen,
      backgroundColor: isDark
          ? MacroSnapTheme.cardDark
          : MacroSnapTheme.surfaceLight,
      child: SingleChildScrollView(
        // Always scrollable so pull-to-refresh works even when the content is
        // shorter than the screen — without it the gesture did nothing on tall
        // phones, which is why the manual refresh looked broken.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedEntrance(
              delayMs: 20,
              child: _buildStepsHero(
                context,
                isDark,
                steps: steps,
                progress: progress,
              ),
            ),
            if (StepLimit.reached(steps)) ...[
              const SizedBox(height: 12),
              AnimatedEntrance(
                delayMs: 55,
                child: _buildStepLimitCard(context, isDark),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AnimatedEntrance(
                    delayMs: 90,
                    child: _buildMetricTile(
                      context,
                      isDark,
                      icon: Icons.local_fire_department_rounded,
                      color: MacroSnapTheme.neonOrange,
                      label: 'Burned',
                      value: cals,
                      unit: 'kcal',
                      subtitle: cals == null
                          ? 'No data yet'
                          : (_health._hasReadPermission
                                ? (_health._activeCalories != null &&
                                          cals > _health._activeCalories! + 1
                                      ? 'includes resting burn'
                                      : 'active energy')
                                : 'estimated from your steps'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedEntrance(
                    delayMs: 140,
                    child: _buildMetricTile(
                      context,
                      isDark,
                      icon: Icons.restaurant_rounded,
                      color: MacroSnapTheme.neonPurple,
                      label: 'Eaten',
                      value: eaten.toDouble(),
                      unit: 'kcal',
                      subtitle: 'from your food log',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AnimatedEntrance(
              delayMs: 160,
              child: _buildStreakCard(context, isDark),
            ),
            const SizedBox(height: 14),
            AnimatedEntrance(
              delayMs: 190,
              child: _buildBalanceCard(
                context,
                isDark,
                steps,
                cals,
                eaten,
                estimated: !_health._hasReadPermission,
              ),
            ),
            // Health Connect is optional, but the option has to stay visible
            // AFTER the phone sensor starts working — otherwise a user who
            // wants their watch and calorie burn has nowhere to tap.
            if (_health._available && !_health._hasReadPermission) ...[
              const SizedBox(height: 14),
              AnimatedEntrance(
                delayMs: 210,
                child: _buildHealthConnectCard(context, isDark),
              ),
            ],
            if (_health._available && _health._hasReadPermission) ...[
              const SizedBox(height: 10),
              Text(
                'Health Connect connected — steps include your watch, and '
                'calories burned are shown.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: MacroSnapTheme.textTertiary(context),
                ),
              ),
            ],
            if (_health._loadFailed) ...[
              const SizedBox(height: 12),
              Text(
                'Health Connect did not answer just now. Pull down to try again.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: MacroSnapTheme.accentText(
                    context,
                    MacroSnapTheme.neonPink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              _health._lastUpdated == null
                  ? 'Waiting for the first reading…'
                  : _updatedLabel(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: MacroSnapTheme.textTertiary(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _stepSourceLabel(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: MacroSnapTheme.textTertiary(context),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: AnimatedEntrance(
                    delayMs: 240,
                    child: _buildNoteCard(
                      context,
                      isDark,
                      icon: Icons.sync_rounded,
                      iconColor: MacroSnapTheme.textTertiary(context),
                      title: 'Updates itself',
                      body: _health._healthIsSource
                          ? 'Health Connect refreshes while this tab is open.'
                          : 'Steps update as Android reports them from your '
                                'phone sensor.',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedEntrance(
                    delayMs: 280,
                    child: _buildNoteCard(
                      context,
                      isDark,
                      icon: Icons.phone_android_rounded,
                      iconColor: MacroSnapTheme.textTertiary(context),
                      title: 'Source',
                      body: _health._hasReadPermission
                          ? 'Steps and calories are read from Health Connect '
                                '— your watch included. MacroSnap only reads '
                                'them, it never edits them.'
                          : 'Steps come from your phone\'s sensor, and '
                                'calories are estimated from them in the app. '
                                'Connect Health Connect to use your watch.',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  /// Shown the moment a free account reaches the daily step ceiling.
  ///
  /// Deliberately here and not in Settings: this is the moment the number stops
  /// moving, which is the only moment an upgrade answers what the user is
  /// looking at.
  Widget _buildStepLimitCard(BuildContext context, bool isDark) {
    return GlassCard(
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
                    Text(
                      'Daily step limit reached',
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
              child: const Text('Unlock unlimited steps'),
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
    return GlassCard(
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
                    Text(
                      'Add Health Connect',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: titleColour,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Optional. Includes a watch\'s steps and the calories '
                      'you burn — your phone\'s own counter already works '
                      'without it.',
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
              label: const Text('Connect Health Connect'),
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
