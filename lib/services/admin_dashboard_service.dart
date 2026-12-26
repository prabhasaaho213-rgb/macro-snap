import 'dart:convert';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'auth_http.dart';
import 'gemini_service.dart';

enum DashboardPeriod {
  month('1m', '1 month'),
  quarter('3m', '3 months'),
  halfYear('6m', '6 months'),
  lifetime('lifetime', 'Lifetime');

  const DashboardPeriod(this.key, this.label);

  final String key;
  final String label;
}

class DashboardPeriodTotals {
  const DashboardPeriodTotals({
    required this.grossRevenuePaise,
    required this.recordedPayments,
    this.playGrossRevenuePaise = 0,
    this.playRecordedPayments = 0,
    this.playOtherCurrencies = const {},
  });

  factory DashboardPeriodTotals.fromJson(Map<String, dynamic> json) =>
      DashboardPeriodTotals(
        grossRevenuePaise: json['grossRevenuePaise'] as int,
        recordedPayments: json['recordedPayments'] as int,
        playGrossRevenuePaise: json['playGrossRevenuePaise'] as int? ?? 0,
        playRecordedPayments: json['playRecordedPayments'] as int? ?? 0,
        playOtherCurrencies: {
          for (final entry
              in (json['playOtherCurrencies'] as Map<String, dynamic>? ??
                      const {})
                  .entries)
            if (entry.value is Map<String, dynamic>)
              entry.key: PlayCurrencyTotal.fromJson(
                entry.value as Map<String, dynamic>,
              ),
        },
      );

  final int grossRevenuePaise;
  final int recordedPayments;
  final int playGrossRevenuePaise;
  final int playRecordedPayments;
  final Map<String, PlayCurrencyTotal> playOtherCurrencies;
}

class PlayCurrencyTotal {
  const PlayCurrencyTotal(
    this.amountMinor,
    this.minorDigits,
    this.recordedPayments,
  );
  factory PlayCurrencyTotal.fromJson(Map<String, dynamic> json) =>
      PlayCurrencyTotal(
        json['amountMinor'] as int,
        json['minorDigits'] as int,
        json['recordedPayments'] as int,
      );
  final int amountMinor;
  final int minorDigits;
  final int recordedPayments;
}

class AdminDashboardSnapshot {
  const AdminDashboardSnapshot({
    required this.activeUsers,
    required this.activeDays,
    required this.freeUsers,
    required this.proUsers,
    required this.grossRevenuePaise,
    required this.recordedPayments,
    required this.asOf,
    this.activeSubscribers,
    this.activeProUsers,
    this.periods = const {},
    this.playConsoleTotals = const {},
    this.playConsoleAsOf,
  });

  factory AdminDashboardSnapshot.fromJson(Map<String, dynamic> json) {
    final play = json['googlePlay'] as Map<String, dynamic>;
    final periods = json['periods'] as Map<String, dynamic>? ?? const {};
    final playConsole = json['playConsole'] as Map<String, dynamic>?;
    final reportTotals =
        playConsole?['totals'] as Map<String, dynamic>? ?? const {};
    return AdminDashboardSnapshot(
      activeUsers: play['activeUsers'] as int,
      activeDays: json['activeDays'] as int,
      freeUsers: play['freeUsers'] as int,
      proUsers: play['proUsers'] as int,
      grossRevenuePaise: json['grossRevenuePaise'] as int,
      recordedPayments: json['recordedPayments'] as int,
      asOf: DateTime.parse(json['asOf'] as String),
      activeSubscribers: json['activeSubscribers'] as int?,
      activeProUsers: json['activeProUsers'] as int?,
      playConsoleAsOf: playConsole?['asOf'] as String?,
      playConsoleTotals: {
        for (final period in DashboardPeriod.values)
          if (reportTotals[period.key] case final int count) period: count,
      },
      periods: {
        for (final period in DashboardPeriod.values)
          if (periods[period.key] case final Map<String, dynamic> values)
            period: DashboardPeriodTotals.fromJson(values),
      },
    );
  }

  final int activeUsers;
  final int activeDays;
  final int freeUsers;
  final int proUsers;
  final int grossRevenuePaise;
  final int recordedPayments;
  final DateTime asOf;
  final int? activeSubscribers;
  final int? activeProUsers;
  final Map<DashboardPeriod, DashboardPeriodTotals> periods;
  final Map<DashboardPeriod, int> playConsoleTotals;
  final String? playConsoleAsOf;
}

class AdminAlert {
  const AdminAlert({
    required this.id,
    required this.title,
    required this.sentAt,
    required this.acknowledged,
  });

  final String id;
  final String title;
  final DateTime sentAt;
  final bool acknowledged;
}

class ModerationUser {
  const ModerationUser({
    required this.uid,
    required this.email,
    required this.name,
    required this.week,
    required this.reset,
    required this.suspended,
  });

  factory ModerationUser.fromJson(Map<String, dynamic> data) => ModerationUser(
    uid: data['uid'] as String,
    email: data['email'] as String,
    name: data['name'] as String,
    week: data['week'] as String,
    reset: data['reset'] == true,
    suspended: data['suspended'] == true,
  );

  final String uid;
  final String email;
  final String name;
  final String week;
  final bool reset;
  final bool suspended;
}

class AdminDashboardAccessDenied implements Exception {
  const AdminDashboardAccessDenied();
}

class AdminDashboardService {
  static const _timeout = Duration(seconds: 10);
  static final _activitySent = <String, DateTime>{};
  static const _adminAlerts = MethodChannel('macrosnap/admin_alerts');
  static String? _registeredToken;
  static DateTime? _registeredAt;
  static Future<String>? _playInstallId;
  static bool _reportingInstall = false;
  static bool _installReported = false;

  static Uri _url(String path) => Uri.parse('${GeminiService.serverUrl}$path');

  static Future<ModerationUser> findModerationUser(String email) async {
    final response = await AuthHttp.get(
      _url('/admin/moderation/user').replace(queryParameters: {'email': email}),
    ).timeout(_timeout);
    if (response.statusCode == 404) {
      throw StateError('No account with that email');
    }
    if (response.statusCode != 200) {
      throw StateError('Could not find that account');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return ModerationUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  static Future<void> moderateUser(String uid, String action) async {
    final response = await AuthHttp.post(
      _url('/admin/moderation/user'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({'uid': uid, 'action': action}),
    ).timeout(_timeout);
    if (response.statusCode != 200) {
      throw StateError('Moderation action failed');
    }
  }

  /// Null means access could not be checked temporarily.
  static Future<bool?> canView(User user) async {
    try {
      final response = await AuthHttp.get(
        _url('/admin/dashboard/access'),
      ).timeout(_timeout);
      if (response.statusCode == 403) return false;
      if (response.statusCode != 200) return null;
      return (jsonDecode(response.body) as Map<String, dynamic>)['allowed'] ==
          true;
    } catch (_) {
      return null;
    }
  }

  static Future<List<AdminAlert>> getAlerts() async {
    final response = await AuthHttp.get(
      _url('/admin/alerts'),
    ).timeout(_timeout);
    if (response.statusCode != 200) throw StateError('Could not load alerts');
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return [
      for (final alert in (json['alerts'] as List).cast<Map<String, dynamic>>())
        AdminAlert(
          id: alert['id'] as String,
          title: alert['type'] == 'new_subscription'
              ? 'New Pro subscription'
              : 'New Google Play install',
          sentAt: DateTime.parse(alert['sentAt'] as String).toLocal(),
          acknowledged: alert['acknowledged'] == true,
        ),
    ];
  }

  static Future<void> acknowledgeAlert(String id) async {
    final response = await AuthHttp.post(
      _url('/admin/alerts/${Uri.encodeComponent(id)}/acknowledge'),
    ).timeout(_timeout);
    if (response.statusCode != 200) {
      throw StateError('Could not acknowledge alert');
    }
  }

  static String _accessKey(User user) => 'admin_dashboard_verified_${user.uid}';

  static Future<bool> wasAllowed(User user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!user.emailVerified || prefs.getBool(_accessKey(user)) != true) {
        return false;
      }
      final token = await user.getIdTokenResult().timeout(_timeout);
      return token.claims?['admin'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> rememberAccess(User user, bool allowed) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (allowed) {
        await prefs.setBool(_accessKey(user), true);
      } else if (prefs.containsKey(_accessKey(user))) {
        await prefs.remove(_accessKey(user));
      }
    } catch (_) {
      // The backend remains authoritative when preferences are unavailable.
    }
  }

  static Future<void> registerAlerts(User user) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final token = await _adminAlerts
          .invokeMethod<String>('token')
          .timeout(_timeout);
      if (token == null || FirebaseAuth.instance.currentUser?.uid != user.uid) {
        return;
      }
      final registration = '${user.uid}:$token';
      final lastRegistration = _registeredAt;
      if (_registeredToken == registration &&
          lastRegistration != null &&
          DateTime.now().difference(lastRegistration) <
              const Duration(minutes: 15)) {
        return;
      }
      final response = await AuthHttp.post(
        _url('/admin/dashboard/notification-token'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'token': token}),
      ).timeout(_timeout);
      if (response.statusCode == 200) {
        _registeredToken = registration;
        _registeredAt = DateTime.now();
      }
    } catch (_) {
      // Retry token registration on the next resume or auth refresh.
    }
  }

  static Future<bool?> notificationsEnabled() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _adminAlerts.invokeMethod<bool>('notificationsEnabled');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _adminAlerts.invokeMethod<bool>('openNotificationSettings');
    } on PlatformException {
      // The OS settings app is unavailable.
    } on MissingPluginException {
      // Only the Android app provides the settings launcher.
    }
  }

  static Future<AdminDashboardSnapshot> fetch() async {
    final response = await AuthHttp.get(
      _url('/admin/dashboard'),
    ).timeout(const Duration(seconds: 30));
    if (response.statusCode == 403) throw const AdminDashboardAccessDenied();
    if (response.statusCode != 200) {
      throw StateError('Dashboard data unavailable');
    }
    return AdminDashboardSnapshot.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  static Future<void> recordActivity(String uid) async {
    final now = DateTime.now();
    final previous = _activitySent[uid];
    if (previous != null &&
        now.difference(previous) < const Duration(hours: 6)) {
      return;
    }
    _activitySent[uid] = now;
    try {
      final play = await _playActivity();
      final response = await AuthHttp.post(
        _url('/me/activity'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'accountUid': uid, ...play}),
      ).timeout(_timeout);
      if (response.statusCode == 200) return;
    } catch (_) {
      // Offline sessions retry on a later app resume.
    }
    _activitySent.remove(uid);
  }

  /// Reports a Play install on first launch, including before sign-in.
  static Future<void> reportPlayLaunch() async {
    if (_reportingInstall ||
        _installReported ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _reportingInstall = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      const key = 'admin_play_install_reported';
      if (prefs.getBool(key) == true) {
        _installReported = true;
        return;
      }
      final play = await _playActivity();
      if (play['installedAt'] == null) return;
      final token = await FirebaseAppCheck.instance.getToken().timeout(
        _timeout,
      );
      if (token == null || token.isEmpty) return;
      final response = await http
          .post(
            _url('/play-install'),
            headers: {
              'Content-Type': 'application/json',
              'X-Firebase-AppCheck': token,
            },
            body: jsonEncode(play),
          )
          .timeout(_timeout);
      if (response.statusCode == 200 || response.statusCode == 400) {
        _installReported = true;
        await prefs.setBool(key, true);
      }
    } catch (_) {
      // A real launch or resume retries after a temporary failure.
    } finally {
      _reportingInstall = false;
    }
  }

  static Future<Map<String, Object>> _playActivity() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return {};
    try {
      final info = await PackageInfo.fromPlatform().timeout(_timeout);
      if (info.installerStore != 'com.android.vending') return {};
      final installed = info.installTime;
      return {
        'distribution': 'google_play',
        if (installed != null) ...{
          'installedAt': installed.millisecondsSinceEpoch,
          'installId': await (_playInstallId ??= _readPlayInstallId()),
        },
      };
    } catch (_) {
      _playInstallId = null;
      return {};
    }
  }

  static Future<String> _readPlayInstallId() async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'admin_play_install_id';
    final existing = prefs.getString(key);
    if (existing != null) return existing;
    final id = const Uuid().v4();
    if (!await prefs.setString(key, id)) {
      throw StateError('Unable to store Play install identifier');
    }
    return id;
  }
}
