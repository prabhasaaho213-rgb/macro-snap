import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_partition.dart';
import 'crash_reporting.dart';
import 'step_limit.dart';
import 'step_update_batcher.dart';

/// Today's step count from the phone's own step sensor.
///
/// Health Connect is the preferred source: it de-duplicates the phone and a
/// watch, and it is the only source for calories burned. But it is also
/// optional. When it is not installed, not supported, or the user never granted
/// it, the dashboard used to read zero steps forever. This reads Android's
/// `TYPE_STEP_COUNTER`, or `TYPE_STEP_DETECTOR` if the counter cannot start,
/// over the `macrosnap/steps` event channel
/// implemented in MainActivity.kt, which needs only the activity-recognition
/// permission the manifest already declares — no Health Connect, no separate
/// app, no account, and no plugin dependency.
///
/// The hardware counter is Android-only. iOS keeps HealthKit as its source, so
/// [supported] is false there and the dashboard simply uses the health read.
///
/// ## What the number means
///
/// The counter emits a cumulative count since boot, so the day is tracked as
///
///     today = carried + (total − baseline)
///
/// where `baseline` is the counter value when the current segment started and
/// `carried` is everything already counted today in earlier segments. A segment
/// ends when the counter goes BACKWARDS — a reboot restarts it at zero — and,
/// deliberately, when a different account signs in ([resetForNewAccount]).
///
/// All four values are persisted, so:
///   * an app restart continues the same day instead of starting again;
///   * a reboot while the app is closed does NOT lose the day: the persisted
///     total becomes `carried`, the new low counter becomes the baseline;
///   * a new day starts at zero.
///
/// The detector reports one step at a time while Android delivers events.
/// Neither sensor can recover steps taken before tracking started, and
/// Android can pause delivery while the app is in the background.
class StepCounterService extends ChangeNotifier with WidgetsBindingObserver {
  StepCounterService._();
  static final StepCounterService instance = StepCounterService._();

  /// Per ACCOUNT, not per device: the counter is a property of the phone, but
  /// the steps a day scores belong to whoever was signed in. These keys used to
  /// be global, so the second account on a shared phone inherited the first
  /// one's day (and the leaderboard published it as its own).
  static const String _dayPref = 'sensor_steps_day';
  static const String _baselinePref = 'sensor_steps_baseline';
  static const String _carriedPref = 'sensor_steps_carried';
  static const String _todayPref = 'sensor_steps_today';
  static const String _lastTotalPref = 'sensor_steps_last_total';
  static const String _lastAtPref = 'sensor_steps_last_at';

  late final StepUpdateBatcher _updates = StepUpdateBatcher(
    onDisplay: notifyListeners,
    onPersist: _persist,
  );
  bool _observingLifecycle = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_updates.flush());
  }

  String? _partitionAccount;
  Future<void> _writeTail = Future<void>.value();
  final Map<String, int> _writeRevisions = {};

  /// The persisted key for [base] in the active account's partition.
  static String _key(SharedPreferences prefs, String base) =>
      AccountPartition.key(
        base,
        AccountPartition.suffix(AccountPartition.activeFromPrefs(prefs)),
      );

  /// A sanity ceiling for one day. Anything above this is a corrupt reading,
  /// not a walk.
  static const int maxDailySteps = 200000;

  /// The `macrosnap/steps` event channel, defined in MainActivity.kt.
  static const EventChannel _channel = EventChannel('macrosnap/steps');

  StreamSubscription<dynamic>? _sub;
  Future<bool>? _starting;
  Future<void>? _cancelling;
  bool _requestingPermission = false;
  bool _unavailable = false;
  bool _granted = false;
  bool _failed = false;

  /// Counter value at the start of the current segment.
  int? _baseline;

  /// Steps already counted today before the current segment (earlier boots).
  int _carried = 0;

  /// Steps today, `carried + (total − baseline)`.
  int? _todaySteps;

  /// Last counter value seen in this segment, used to spot a counter reset.
  int? _lastTotal;

  /// When [_lastTotal] was read. Used to carry a day's total across midnight.
  int? _lastAtMs;

  /// Counter value from late yesterday, so steps taken between that reading
  /// and midnight are counted today instead of being thrown away. Only set
  /// when the last reading was close to midnight (see [_restore]).
  int? _overnightFrom;

  /// Today's total restored from the account's cloud history, waiting to be
  /// applied. Kept until [_restore] has finished so the empty local day a
  /// fresh install reads cannot wipe it.
  int? _pendingCloudSeed;

  /// The last permission answer, for an honest empty state in the Health tab.
  bool _denied = false;

  String? _day;

  /// The user refused the activity permission (not merely "not asked yet").
  bool get permissionDenied => _denied;

  /// This platform has a step counter that does not need Health Connect.
  bool get supported => _platformSupported && !_unavailable;

  /// Listening and permitted — [todaySteps] is a real reading.
  bool get active => _sub != null && _granted;

  /// Today's steps as the rest of the app may use them, or null before the
  /// first reading.
  ///
  /// Capped for a free account: the sensor cannot be told to stop counting, so
  /// the ceiling lives on the number the dashboard, the goal, the streak and
  /// the leaderboard read. Pro removes it.
  int? get todaySteps {
    final steps = rawTodaySteps;
    return steps == null ? null : StepLimit.cap(steps);
  }

  /// The sensor's real total for today, before the free-plan cap.
  ///
  /// Kept separate so an upgrade shows the steps already walked: capping this
  /// value instead would silently rewrite the day for every account.
  int? get rawTodaySteps => _day == _dayStamp() ? _todaySteps : null;

  /// The sensor is supported but the stream reported an error.
  bool get failed => _failed;

  /// Android only: the channel is backed by the Android step-counter sensor.
  /// iOS has no equivalent here, and HealthKit already supplies its steps.
  bool get _platformSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Starts listening. Safe to call repeatedly; returns whether the sensor is
  /// usable.
  ///
  /// [requestPermission] is false by default: [main] starts the sensor at
  /// launch, and a permission dialog before the first frame is not acceptable
  /// there. When it is false and the grant is missing, this returns false and
  /// the Health tab asks for it explicitly.
  Future<bool> start({bool requestPermission = false}) async {
    if (!_platformSupported) return false;
    if (_starting case final pending?) {
      final wasInteractive = _requestingPermission;
      final started = await pending;
      if (started || !requestPermission || wasInteractive) return started;
    }
    if (active) return true;
    if (_starting case final pending?) return pending;
    _requestingPermission = requestPermission;
    return _starting = _start(requestPermission).whenComplete(() {
      _starting = null;
    });
  }

  Future<bool> _start(bool requestPermission) async {
    await _cancelling;
    if (!await _hasPermission(requestPermission: requestPermission)) {
      _granted = false;
      _denied = true;
      notifyListeners();
      return false;
    }
    _granted = true;
    _denied = false;
    _failed = false;
    _unavailable = false;
    await _restore();
    if (!_observingLifecycle) {
      WidgetsBinding.instance.addObserver(this);
      _observingLifecycle = true;
    }
    _sub = _channel.receiveBroadcastStream().listen(
      (event) {
        if (event is Map && event['step'] == 1) {
          _onDetectedStep();
          return;
        }
        if (event is int && event >= 0) _onStepCount(event);
      },
      onError: _onError,
      onDone: () =>
          _onError(StateError('Step sensor stream closed'), StackTrace.current),
    );
    notifyListeners();
    return true;
  }

  Future<void> stop() async {
    await _starting;
    _granted = false;
    await _cancelSensor();
    await _updates.flush();
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _observingLifecycle = false;
    }
    notifyListeners();
  }

  Future<void> _cancelSensor() async {
    final subscription = _sub;
    _sub = null;
    if (subscription == null) {
      await _cancelling;
      return;
    }
    final cancelling = subscription.cancel().catchError((
      Object e,
      StackTrace st,
    ) {
      logError('StepCounterService.cancel', e, st);
    });
    _cancelling = cancelling;
    try {
      await cancelling;
    } finally {
      if (identical(_cancelling, cancelling)) _cancelling = null;
    }
  }

  /// Seeds today's total from the account's cloud history after a reinstall.
  ///
  /// The hardware counter only counts from the moment THIS install starts it,
  /// and a fresh install has no saved day, so the Health tab showed 0 steps
  /// even though the account had already walked that day. The total the
  /// account uploaded before the reinstall is the honest starting point;
  /// steps walked since are added on top by the sensor.
  ///
  /// A local count that is already higher always wins — this only fills a gap.
  Future<void> seedTodayFromCloud(int steps) async {
    if (steps <= 0) return;
    _pendingCloudSeed = steps;
    await _applyCloudSeed();
  }

  Future<void> _applyCloudSeed() async {
    final seed = _pendingCloudSeed;
    if (seed == null) return;
    final today = _dayStamp();
    if (_day == today && (_todaySteps ?? 0) >= seed) {
      _pendingCloudSeed = null;
      return;
    }
    _pendingCloudSeed = null;
    _day = today;
    _carried = seed.clamp(0, maxDailySteps).toInt();
    _todaySteps = _carried;
    // Continue from the sensor's next reading instead of restarting the day.
    _baseline = _lastTotal;
    await _persist();
    notifyListeners();
  }

  /// Starts today's count again from zero for a newly signed-in account.
  ///
  /// The sensor measures a PHONE, but the points are banked by an ACCOUNT. On a
  /// shared phone, without this, the next person to sign in would inherit the
  /// previous person's walking as their own leaderboard points. Rebasing means
  /// each account only scores the steps taken while it was the active one.
  Future<void> resetForNewAccount() async {
    await _updates.flush();
    final prefs = await SharedPreferences.getInstance();
    _partitionAccount = AccountPartition.activeFromPrefs(prefs);
    _carried = 0;
    _baseline = _lastTotal;
    _todaySteps = 0;
    _day = _dayStamp();
    await _persist();
    notifyListeners();
  }

  /// Android 10+ gates the step counter behind ACTIVITY_RECOGNITION.
  ///
  /// iOS has no permission_handler mapping for motion: CoreMotion prompts on
  /// the first read, and a refusal arrives as an error on the stream (handled
  /// by [_onError]) rather than as a request result.
  Future<bool> _hasPermission({required bool requestPermission}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      final status = requestPermission
          ? await Permission.activityRecognition.request()
          : await Permission.activityRecognition.status;
      return status.isGranted || status.isLimited;
    } catch (e, st) {
      logError('StepCounterService.permission', e, st);
      return false;
    }
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _partitionAccount = AccountPartition.activeFromPrefs(prefs);
      if (prefs.getString(_key(prefs, _dayPref)) == _dayStamp()) {
        // −1 means "no reading yet today", which is different from a genuine
        // baseline of 0 (the counter really can start at 0 right after boot).
        // Treating the absent case as 0 would make the first reading count the
        // phone's whole since-boot total as today's steps.
        final baseline = prefs.getInt(_key(prefs, _baselinePref));
        _baseline = (baseline != null && baseline >= 0) ? baseline : null;
        _carried = prefs.getInt(_key(prefs, _carriedPref)) ?? 0;
        _todaySteps = prefs.getInt(_key(prefs, _todayPref));
        // The last counter value is persisted so a restart ABOVE the saved
        // baseline is still recognised as a counter reset. Without it, a reboot
        // whose first reading happened to exceed the baseline was taken as a
        // continuation and the day was undercounted.
        final lastTotal = prefs.getInt(_key(prefs, _lastTotalPref));
        _lastTotal = (lastTotal != null && lastTotal >= 0) ? lastTotal : null;
        final lastAt = prefs.getInt(_key(prefs, _lastAtPref));
        _lastAtMs = (lastAt != null && lastAt > 0) ? lastAt : null;
        _day = _dayStamp();
      } else {
        // A new day. Carry the steps taken since the last reading YESTERDAY
        // when that reading was close to midnight (21:00+), so a night's walk
        // and the first steps before the app opens are not lost. A reading
        // from mid-afternoon would drag a day of walking into today, so it is
        // deliberately not used.
        final storedDay = prefs.getString(_key(prefs, _dayPref));
        final lastTotal = prefs.getInt(_key(prefs, _lastTotalPref));
        final lastAt = prefs.getInt(_key(prefs, _lastAtPref));
        final yesterday = _dayStamp(
          DateTime.now().subtract(const Duration(days: 1)),
        );
        _overnightFrom = null;
        if (storedDay == yesterday &&
            lastTotal != null &&
            lastTotal >= 0 &&
            lastAt != null) {
          final at = DateTime.fromMillisecondsSinceEpoch(lastAt);
          if (at.hour >= 21) _overnightFrom = lastTotal;
        }
        _day = null;
        _baseline = null;
        _carried = 0;
        _todaySteps = null;
        _lastTotal = null;
        _lastAtMs = null;
      }
    } catch (e, st) {
      logError('StepCounterService.restore', e, st);
    }
    // A cloud total that arrived while this read was running is applied now:
    // the reinstall restore and the sensor start are concurrent, and the empty
    // local day just loaded must not win over the account's real total.
    await _applyCloudSeed();
  }

  void _onStepCount(int total) {
    final today = _dayStamp();
    var changed = false;

    if (_day != today) {
      // First reading of a new day. `_overnightFrom` (a reading from late
      // yesterday) turns the difference into today's steps instead of starting
      // from zero; without it, the only honest "midnight" is now.
      _day = today;
      final carriedFrom = _overnightFrom;
      _overnightFrom = null;
      if (carriedFrom != null && total >= carriedFrom) {
        _carried = (total - carriedFrom).clamp(0, maxDailySteps).toInt();
      } else {
        _carried = 0;
      }
      _baseline = total;
      _todaySteps = _carried;
      changed = true;
    } else if (_baseline == null ||
        total < _baseline! ||
        (_lastTotal != null && total < _lastTotal!)) {
      // A new segment: the counter restarted (the phone rebooted, or the sensor
      // was re-registered) or went backwards. The steps already counted today
      // survive in `_carried`; only the baseline moves. This is what stops a
      // reboot from zeroing the day — and, through noteSteps(0), from taking
      // the leaderboard points back and breaking the step streak.
      _carried = _todaySteps ?? _carried;
      _baseline = total;
      changed = true;
    }

    _lastTotal = total;
    _lastAtMs = DateTime.now().millisecondsSinceEpoch;
    final steps = (_carried + (total - _baseline!))
        .clamp(0, maxDailySteps)
        .toInt();
    if (steps != _todaySteps) changed = true;
    _todaySteps = steps;

    if (changed) _updates.changed();
  }

  void _onError(Object error, StackTrace st) {
    final code = error is PlatformException ? error.code : null;
    _unavailable = code == 'unavailable';
    _denied = code == 'permission_denied';
    _failed = true;
    _granted = false;
    unawaited(_cancelSensor());
    if (!_unavailable && !_denied) {
      logError('StepCounterService.stream', error, st);
    }
    notifyListeners();
  }

  void _onDetectedStep() {
    final today = _dayStamp();
    final previous = _day == today ? _todaySteps ?? 0 : 0;
    _day = today;
    _baseline = null;
    _lastTotal = null;
    _lastAtMs = null;
    _overnightFrom = null;
    final steps = (previous + 1).clamp(0, maxDailySteps).toInt();
    _carried = steps;
    if (_todaySteps == steps) return;
    _todaySteps = steps;
    _updates.changed();
  }

  Future<void> _persist() {
    final account = _partitionAccount;
    if (account == null) return Future<void>.value();
    final suffix = AccountPartition.suffix(account);
    final day = _day ?? _dayStamp();
    final baseline = _baseline ?? -1;
    final carried = _carried;
    final today = _todaySteps ?? 0;
    final total = _lastTotal ?? -1;
    final at = _lastAtMs ?? -1;
    final revision = (_writeRevisions[account] ?? 0) + 1;
    _writeRevisions[account] = revision;
    final write = _writeTail.then((_) async {
      // A newer snapshot for this partition already contains these steps.
      if (_writeRevisions[account] != revision) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        String key(String base) => AccountPartition.key(base, suffix);
        await prefs.setString(key(_dayPref), day);
        await prefs.setInt(key(_baselinePref), baseline);
        await prefs.setInt(key(_carriedPref), carried);
        await prefs.setInt(key(_todayPref), today);
        await prefs.setInt(key(_lastTotalPref), total);
        await prefs.setInt(key(_lastAtPref), at);
      } catch (e, st) {
        logError('StepCounterService.persist', e, st);
      }
    });
    _writeTail = write;
    return write;
  }

  static String _dayStamp([DateTime? at]) {
    final now = at ?? DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }
}
