part of 'health_dashboard_screen.dart';

class _HealthDashboardController extends ChangeNotifier
    with WidgetsBindingObserver {
  /// How often the steps/calories pair is re-read while the tab is visible.
  /// Five seconds is short enough that the number visibly moves while the
  /// phone is in a pocket, and far below anything that shows up in battery
  /// stats for a foreground screen.
  static const Duration _pollInterval = Duration(seconds: 5);

  bool _initialized = false;
  // Sensor readings change much more often than the rest of the dashboard.
  // Keep their listeners separate from the full dashboard notification.
  final _sensorRevision = ValueNotifier<int>(0);
  bool _lastSensorActive = false;
  late final HealthConnectionMonitor _healthMonitor = HealthConnectionMonitor(
    HealthService.instance,
  );
  int? _steps;
  double? _caloriesBurned;
  bool _loadFailed = false;
  DateTime? _lastUpdated;
  DateTime? _lastHealthPaint;

  /// The calendar day the figures belong to. A new day clears them instead of
  /// leaving yesterday's numbers on screen until the first read lands.
  String _loadedDay = '';
  Future<void>? _loadingToday;

  Timer? _pollTimer;
  Timer? _tabRefreshTimer;
  bool _appInForeground = true;

  HealthConnectionStatus get _healthStatus => _healthMonitor.status;
  bool get _available => _healthStatus.available;
  bool get _hasReadPermission => _healthStatus.hasReadPermission;

  bool get _sensorActive => StepCounterService.instance.active;

  /// Today's steps from one source, never a blend.
  ///
  /// Health Connect can briefly return zero or a partial total immediately
  /// after permission is granted, while its records are still syncing. Keep
  /// the higher of its total and the phone sensor's total during that window;
  /// never add them, since they can describe the same steps. This also keeps a
  /// refresh from moving the displayed total backwards during the day.
  int? get _stepsNow {
    final health = _steps == null ? null : StepLimit.cap(_steps!);
    final sensor = StepCounterService.instance.todaySteps;
    if (!_hasReadPermission || health == null) return sensor;
    if (sensor == null) return health;
    return health >= sensor ? health : sensor;
  }

  /// True when the displayed step count came from Health Connect.
  bool get _healthIsSource {
    if (!_hasReadPermission || _steps == null) return false;
    final health = StepLimit.cap(_steps!);
    final sensor = StepCounterService.instance.todaySteps;
    return sensor == null || health >= sensor;
  }

  /// Whether the displayed calorie value is estimated from phone steps.
  ///
  /// A Health Connect connection can grant steps but have no calorie records.
  /// In that case, the estimate is still useful and its source must be labeled
  /// as an estimate instead of showing a misleading empty Health Connect value.
  bool get _usesPhoneCalorieEstimate =>
      !_hasReadPermission || _caloriesBurned == null;

  /// Calories burned today. Prefer Health Connect's total (which may include
  /// resting energy) or active-energy fallback. If it has no calorie reading,
  /// estimate active walking energy from the displayed steps and profile
  /// weight, even when Health Connect is connected for steps only.
  double? get _caloriesShown {
    if (_hasReadPermission && _caloriesBurned != null) {
      return _caloriesBurned;
    }
    return CalorieEstimate.activeKcal(
      steps: _stepsNow,
      weightKg: DietPlanService.instance.profile?.weightKg,
    )?.toDouble();
  }

  bool get _connected => _sensorActive || _hasReadPermission;

  void start() {
    _lastSensorActive = StepCounterService.instance.active;
    WidgetsBinding.instance.addObserver(this);
    healthTabVisible.addListener(_onTabVisibilityChanged);
    // The "Eaten" figure is read from the meal store, so a meal logged from
    // another tab must repaint this one.
    MealStore.instance.changeNotifier.addListener(_onStoreChanged);
    // The target and the streak are redrawn from the same store that owns
    // them, so changing the goal in the picker repaints this screen without
    // any state being copied twice.
    StepGoalService.instance.addListener(_onStoreChanged);
    // Pro can be confirmed after this screen is built (the claim and the server
    // check both answer late). Without this listener the free step ceiling
    // stayed applied — and every target above 5,000 stayed locked — for a Pro
    // account until the tab was rebuilt.
    SubscriptionService.instance.addListener(_onStoreChanged);
    StepCounterService.instance.addListener(_onSensorChanged);
    unawaited(_initialize());
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    _tabRefreshTimer?.cancel();
    healthTabVisible.removeListener(_onTabVisibilityChanged);
    MealStore.instance.changeNotifier.removeListener(_onStoreChanged);
    StepGoalService.instance.removeListener(_onStoreChanged);
    SubscriptionService.instance.removeListener(_onStoreChanged);
    StepCounterService.instance.removeListener(_onSensorChanged);
    WidgetsBinding.instance.removeObserver(this);
    _sensorRevision.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (!_disposed && healthTabVisible.value && _appInForeground) {
      notifyListeners();
    }
  }

  void _onSensorChanged() {
    if (_disposed) return;
    final service = StepCounterService.instance;
    if (service.active && service.todaySteps != null) {
      _lastUpdated = DateTime.now();
    }
    final activeChanged = _lastSensorActive != service.active;
    _lastSensorActive = service.active;
    // Connection changes can replace the entire dashboard. Ordinary step
    // updates only rebuild the widgets that display changing values.
    if (healthTabVisible.value && _appInForeground) {
      if (activeChanged) {
        notifyListeners();
      } else {
        _sensorRevision.value++;
      }
    }
    // Scoring is handled centrally (LeaderboardService listens to the sensor),
    // so this only repaints the number. Doing the store writes here as well
    // meant two prefs writes per sensor tick.
    _syncPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _appInForeground;
    _appInForeground = state == AppLifecycleState.resumed;
    if (!_appInForeground) _tabRefreshTimer?.cancel();
    _syncPolling();
    if (!wasForeground && _appInForeground) {
      // Store changes received in the background are rendered on resume.
      if (healthTabVisible.value && !_disposed) notifyListeners();
      // Returning from Android app permissions must retry the phone sensor
      // even if neither source was connected before leaving the screen.
      unawaited(StepCounterService.instance.start());
      // Start the known-good read immediately; don't hold fresh figures behind
      // an availability/permission round trip.
      if (_hasReadPermission) unawaited(_loadToday());
      // Re-query availability every time. Health Connect may have been
      // installed or enabled while MacroSnap was in the background, so a
      // cached false must not permanently hide its connection action.
      unawaited(_refreshHealthConnection(force: true));
    }
  }

  void _onTabVisibilityChanged() {
    _syncPolling();
    _tabRefreshTimer?.cancel();
    if (healthTabVisible.value) {
      // Render cached sensor data immediately. Native queries wait until the
      // reveal finishes and are cancelled if the user leaves in the meantime.
      notifyListeners();
      _tabRefreshTimer = Timer(const Duration(milliseconds: 220), () {
        if (_disposed || !healthTabVisible.value || !_appInForeground) return;
        unawaited(StepCounterService.instance.start());
        if (_hasReadPermission) unawaited(_loadToday());
        unawaited(_refreshHealthConnection(force: true));
      });
    }
  }

  /// Runs the 5-second poll only while this tab is visible and the app is in
  /// the foreground. A timer left running behind another tab (or behind the
  /// lock screen) is pure battery cost for a number nobody can see.
  void _syncPolling() {
    final shouldPoll =
        _hasReadPermission && _appInForeground && healthTabVisible.value;
    if (!shouldPoll) {
      _pollTimer?.cancel();
      _pollTimer = null;
      return;
    }
    if (_pollTimer != null) return;
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (_disposed) return;
      unawaited(_loadToday());
    });
  }

  /// One-time check: is Health Connect / HealthKit available on this device,
  /// is the stored step target loaded, and do we already have read permission?
  Future<void> _initialize() async {
    if (_disposed) return;
    _initialized = true;
    notifyListeners();

    await StepGoalService.instance.load();
    if (_disposed) return;

    // The phone's own step counter works independently. Its permission
    // (ACTIVITY_RECOGNITION) is asked for HERE, on the screen that shows the
    // number — never at launch — and Android remembers the grant afterwards.
    await StepCounterService.instance.start(requestPermission: true);
    if (_disposed) return;
    await _refreshHealthConnection();
  }

  /// Refresh both Health Connect availability and its current grants.
  ///
  /// A cached `_available == false` used to prevent future permission checks,
  /// even after the user installed Health Connect or returned from its access
  /// screen. Re-checking on tab entry and app resume keeps the badge and card
  /// in sync with the platform's actual state.
  Future<void> _refreshHealthConnection({
    bool force = false,
    bool loadToday = true,
  }) async {
    final previous = _healthStatus;
    final fresh = await _healthMonitor.refresh(force: force);
    if (_disposed) return;

    // `unknown` is deliberately non-destructive. The status model keeps the
    // last known grant when availability or permission reads fail transiently.
    if (fresh.readPermission == false) {
      _steps = null;
      _caloriesBurned = null;
      _lastUpdated = null;
      _loadFailed = false;
    }
    if (fresh != previous) notifyListeners();
    if (loadToday && fresh.hasReadPermission) {
      await _loadToday();
    }
    _syncPolling();
  }

  /// Connect / authorize: ask the user for read permission to steps and
  /// calories burned. On success, load today's data immediately.
  /// Connects the health platform WITHOUT touching the step sensor.
  ///
  /// Used by the optional card on the running dashboard: the sensor is already
  /// counting, and this only adds the health records on top.
  Future<void> _connectHealth() async {
    unawaited(Haptics.light());
    _healthMonitor.invalidate();
    await HealthService.instance.requestReadPermissions();
    if (_disposed) return;
    // Do a fresh, non-coalesced read after the permission sheet closes. This
    // prevents a resume check that began before the grant from winning later.
    await _refreshHealthConnection(force: true);
  }

  Future<void> _connectPhoneSteps() async {
    unawaited(Haptics.light());
    await StepCounterService.instance.start(requestPermission: true);
  }

  /// Refresh today's steps and calories from the health platform.
  ///
  /// Background polls use the same path as pull-to-refresh: a failed read keeps
  /// the last good numbers on screen instead of blanking them.
  Future<void> _loadToday() {
    return _loadingToday ??= _readToday().whenComplete(() {
      _loadingToday = null;
    });
  }

  Future<void> _readToday() async {
    if (_disposed || !_connected) return;
    // A new calendar day starts from zero. The old code kept the last known
    // values when a read returned nothing, so the first look of the morning
    // showed the previous day's steps and calories.
    final day = _dayStamp();
    if (day != _loadedDay) {
      _loadedDay = day;
      _steps = null;
      _caloriesBurned = null;
      notifyListeners();
    }
    if (_hasReadPermission) {
      try {
        final today = await HealthService.instance.fetchToday();
        if (_disposed || !_hasReadPermission || day != _dayStamp()) {
          return;
        }
        if (today.ok) {
          final changed =
              _steps != today.steps || _caloriesBurned != today.caloriesBurned;
          _steps = today.steps;
          _caloriesBurned = today.caloriesBurned;
          _lastUpdated = DateTime.now();
          final repaintDue =
              _lastHealthPaint == null ||
              _lastUpdated!.difference(_lastHealthPaint!) >=
                  const Duration(seconds: 30);
          final wasFailed = _loadFailed;
          _loadFailed = false;
          if (changed || wasFailed || repaintDue) {
            _lastHealthPaint = _lastUpdated;
            notifyListeners();
          }
        } else if (!_loadFailed) {
          _loadFailed = true;
          notifyListeners();
        }
        if (today.readError && !today.ok) {
          // Some devices throw while checking an unsupported activity type.
          // Recheck grants only when no data type could be read. Optional
          // calorie types can be unsupported even while steps still work, and
          // must not force a permissions round trip on every five-second poll.
          // The monitor requires repeated ambiguous denials before clearing
          // the previous grant.
          unawaited(_refreshHealthConnection(force: true, loadToday: false));
        }
      } catch (error, stack) {
        logError('HealthDashboardController.loadToday', error, stack);
        if (_disposed || !_hasReadPermission || day != _dayStamp()) {
          return;
        }
        _loadFailed = true;
        notifyListeners();
        unawaited(_refreshHealthConnection(force: true, loadToday: false));
      }
    }
    // The streak advances the moment the target is crossed, not at the next
    // launch — the poll runs while the tab is open, so this is the only place
    // that sees the crossing happen. The number is the one on screen: Health
    // Connect when it is connected, the phone's sensor otherwise, never both.
    final steps = _stepsNow;
    if (steps != null) {
      await StepGoalService.instance.recordToday(steps);
      await LeaderboardService.instance.noteSteps(steps);
    }
  }

  Future<void> _refresh() async {
    if (!_connected) {
      // No permission yet: the button still does something useful instead of
      // being a dead tap.
      if (StepCounterService.instance.supported) {
        await _connectPhoneSteps();
      } else if (_available) {
        await _connectHealth();
      }
      return;
    }
    unawaited(Haptics.light());
    await _loadToday();
  }

  /// `2026-11-27` — the calendar day a figure belongs to.
  static String _dayStamp([DateTime? at]) {
    final now = at ?? DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }
}
