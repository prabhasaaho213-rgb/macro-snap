part of 'health_dashboard_screen.dart';

class _HealthDashboardController extends ChangeNotifier
    with WidgetsBindingObserver {
  /// How often the steps/calories pair is re-read while the tab is visible.
  /// Five seconds is short enough that the number visibly moves while the
  /// phone is in a pocket, and far below anything that shows up in battery
  /// stats for a foreground screen.
  static const Duration _pollInterval = Duration(seconds: 5);

  bool _initialized = false;
  bool _available = false;
  bool _hasReadPermission = false;
  int? _steps;
  double? _caloriesBurned;
  double? _activeCalories;
  bool _loadFailed = false;
  DateTime? _lastUpdated;

  /// The calendar day the figures belong to. A new day clears them instead of
  /// leaving yesterday's numbers on screen until the first read lands.
  String _loadedDay = '';
  Future<void>? _loadingToday;

  Timer? _pollTimer;
  bool _appInForeground = true;

  bool get _sensorActive => StepCounterService.instance.active;

  /// Today's steps from ONE source, never a blend.
  ///
  /// Health Connect is the source the moment it is connected and holds a step
  /// record: it covers midnight-to-now and de-duplicates the phone and a
  /// watch. Only when it is not connected — or has no step data yet — does the
  /// phone's own sensor supply the number. The two are never added together.
  int? get _stepsNow {
    final health = _steps == null ? null : StepLimit.cap(_steps!);
    if (_hasReadPermission && health != null) return health;
    return StepCounterService.instance.todaySteps;
  }

  /// True when the figure on screen came from Health Connect — which is also
  /// what makes the burn a platform reading instead of an in-app estimate.
  bool get _healthIsSource => _hasReadPermission && _steps != null;

  /// Calories burned today.
  ///
  /// Connected: Health Connect's own figure (total, falling back to active
  /// energy), the same source as the steps above. Not connected: estimated
  /// inside the app from the steps the phone counted and the profile weight,
  /// because there is no platform to ask.
  double? get _caloriesShown {
    if (_hasReadPermission) return _caloriesBurned;
    return CalorieEstimate.activeKcal(
      steps: _stepsNow,
      weightKg: DietPlanService.instance.profile?.weightKg,
    )?.toDouble();
  }

  bool get _connected => _sensorActive || _hasReadPermission;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    healthTabVisible.addListener(_onTabVisibilityChanged);
    // The "Eaten" figure is read from the meal store, so a meal logged from
    // another tab must repaint this one.
    MealStore.instance.changeNotifier.addListener(notifyListeners);
    // The target and the streak are redrawn from the same store that owns
    // them, so changing the goal in the picker repaints this screen without
    // any state being copied twice.
    StepGoalService.instance.addListener(notifyListeners);
    // Pro can be confirmed after this screen is built (the claim and the server
    // check both answer late). Without this listener the free step ceiling
    // stayed applied — and every target above 5,000 stayed locked — for a Pro
    // account until the tab was rebuilt.
    SubscriptionService.instance.addListener(notifyListeners);
    StepCounterService.instance.addListener(_onSensorChanged);
    unawaited(_initialize());
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    healthTabVisible.removeListener(_onTabVisibilityChanged);
    MealStore.instance.changeNotifier.removeListener(notifyListeners);
    StepGoalService.instance.removeListener(notifyListeners);
    SubscriptionService.instance.removeListener(notifyListeners);
    StepCounterService.instance.removeListener(_onSensorChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onSensorChanged() {
    if (_disposed) return;
    final service = StepCounterService.instance;
    if (service.active && service.todaySteps != null) {
      _lastUpdated = DateTime.now();
    }
    notifyListeners();
    // Scoring is handled centrally (LeaderboardService listens to the sensor),
    // so this only repaints the number. Doing the store writes here as well
    // meant two prefs writes per sensor tick.
    _syncPolling();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _appInForeground;
    _appInForeground = state == AppLifecycleState.resumed;
    _syncPolling();
    if (!wasForeground && _appInForeground) {
      // Returning from Android app permissions must retry the phone sensor
      // even if neither source was connected before leaving the screen.
      unawaited(StepCounterService.instance.start());
      if (_available) unawaited(_checkPermission());
    }
  }

  void _onTabVisibilityChanged() {
    _syncPolling();
    // Returning to the tab should show current numbers immediately, not the
    // ones from up to [_pollInterval] ago.
    if (healthTabVisible.value) {
      unawaited(StepCounterService.instance.start());
      if (_hasReadPermission) unawaited(_loadToday());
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
    final service = HealthService.instance;
    if (!service.isPlatformSupported) {
      return;
    }

    final ok = await service.isHealthAvailable;
    if (_disposed) return;
    _available = ok;
    notifyListeners();
    if (ok) {
      await _checkPermission();
    }
  }

  Future<void> _checkPermission() async {
    final service = HealthService.instance;
    final access = await service.checkAccess();
    if (_disposed) return;
    _hasReadPermission = access.canReadActivity;
    if (!_hasReadPermission) {
      _steps = null;
      _caloriesBurned = null;
      _activeCalories = null;
      _loadFailed = false;
    }
    notifyListeners();
    if (access.canReadActivity) {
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
    await HealthService.instance.requestReadPermissions();
    if (_disposed) return;
    final access = await HealthService.instance.checkAccess();
    if (_disposed) return;
    _hasReadPermission = access.canReadActivity;
    if (access.canReadActivity) _loadFailed = false;
    notifyListeners();
    if (access.canReadActivity) {
      await _loadToday();
    }
    _syncPolling();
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
      _activeCalories = null;
      notifyListeners();
    }
    if (_hasReadPermission) {
      try {
        final today = await HealthService.instance.fetchToday();
        if (_disposed || !_hasReadPermission || day != _dayStamp()) {
          return;
        }
        if (today.ok) {
          _steps = today.steps;
          _caloriesBurned = today.caloriesBurned;
          _activeCalories = today.activeCalories;
          _lastUpdated = DateTime.now();
        }
        _loadFailed = !today.ok;
        notifyListeners();
      } catch (error, stack) {
        logError('HealthDashboardController.loadToday', error, stack);
        if (_disposed || !_hasReadPermission || day != _dayStamp()) {
          return;
        }
        _loadFailed = true;
        notifyListeners();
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
