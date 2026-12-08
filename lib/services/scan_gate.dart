import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_http.dart';
import 'gemini_service.dart';
import '../core/app_limits.dart';
import 'subscription_service.dart';

/// Pro-only daily scan access shared by AI photo and barcode scans.
///
/// THE SERVER IS THE AUTHORITY. The backend enforces [dailyLimit] scans per
/// IST day for an active Pro user and returns the real
/// `scans_used` / `scans_limit` / `reset_at`; `GET /me/entitlements` reports
/// the same numbers. The local state is a display estimate only. The server
/// checks Pro access and atomically reserves every scan.
///
/// The day boundary is IST midnight (Asia/Kolkata), exactly like the server's,
/// so a stale number from yesterday is never presented as today's.
class ScanGate {
  ScanGate._();

  /// Pro scans per IST day. The backend mirrors this limit.
  static const int dailyLimit = AppLimits.proScansPerDay;

  /// Compatibility name for existing call sites and saved test fixtures.
  @Deprecated('Use dailyLimit. Scans require Pro.')
  static const int freeLimitPerDay = dailyLimit;

  /// Local estimate of today's usage (display only).
  static const String _usedKey = 'scan_count';
  static const String _dayKey = 'scan_day';

  /// The last numbers the SERVER reported, and the IST day they belong to.
  static const String _serverUsedKey = 'server_scan_used';
  static const String _serverLimitKey = 'server_scan_limit';
  static const String _serverDayKey = 'server_scan_day';
  static const String _serverResetKey = 'server_scan_reset';

  /// Now, in IST (UTC+5:30, no DST).
  static DateTime istNow([DateTime? now]) => (now ?? DateTime.now())
      .toUtc()
      .add(const Duration(hours: 5, minutes: 30));

  /// The IST calendar day as `yyyy-MM-dd` — the key the counter resets on.
  static String istDayKey([DateTime? now]) {
    final d = istNow(now);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  /// Whether the current account can start another scan.
  ///
  /// Non-Pro accounts never get a scan allowance. For Pro, a fresh server
  /// count can gray out the action; the backend rechecks it atomically.
  static Future<bool> canScan() async {
    if (!_isSubscribed()) return false;
    final server = await _serverState();
    if (!server.isFresh) return true;
    return server.used < (server.limit ?? dailyLimit);
  }

  /// The badge's single source of truth: scans left today, or null until the
  /// first answer. Non-Pro accounts show zero.
  ///
  /// Every screen renders THIS instead of keeping its own copy. Before, Home,
  /// Cam and the result screen each held an `int` that different async paths
  /// wrote at different times, so the header could flicker between a stale
  /// stale remaining count while a subscription or scan answer landed.
  static final ValueNotifier<int?> remaining = ValueNotifier<int?>(null);

  /// Retained for reading old local state; current plans are always capped.
  @Deprecated('Daily Pro scans are capped; use dailyLimit')
  static const int unlimited = 999;

  /// Scans left to show in the UI.
  static Future<int> getScansRemaining() async {
    final value = await _computeRemaining();
    _publish(value);
    return value;
  }

  static Future<int> _computeRemaining() async {
    if (!_isSubscribed()) return 0;
    final server = await _serverState();
    if (server.isFresh) {
      final limit = server.limit ?? dailyLimit;
      return (limit - server.used).clamp(0, limit);
    }
    // Nothing trustworthy from the server yet — show the local estimate.
    final prefs = await SharedPreferences.getInstance();
    final used = await _localUsed(prefs);
    return (dailyLimit - used).clamp(0, dailyLimit);
  }

  /// Publishes a new value only when it actually changed, so listeners are not
  /// woken (and the badge not rebuilt) for identical numbers.
  static void _publish(int value) {
    if (remaining.value != value) remaining.value = value;
  }

  /// Today's usage as far as the UI knows.
  static Future<int> getScansUsed() async {
    final server = await _serverState();
    if (server.isFresh) return server.used;
    final prefs = await SharedPreferences.getInstance();
    return _localUsed(prefs);
  }

  /// The server's `reset_at` (next IST midnight) when we know it.
  static Future<DateTime?> getResetAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_serverResetKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  /// Stores the numbers the server reported (after a successful /analyze, or
  /// from GET /me/entitlements). Only a same-day report is ever trusted, so
  /// the IST day is recorded alongside them.
  static Future<void> recordServerCounts({
    required int used,
    int? limit,
    DateTime? resetAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_serverUsedKey, used);
    final effectiveLimit = limit ?? dailyLimit;
    await prefs.setInt(_serverLimitKey, effectiveLimit);
    await prefs.setString(_serverDayKey, istDayKey());
    if (resetAt != null) {
      await prefs.setString(_serverResetKey, resetAt.toIso8601String());
    }
    // Keep the local estimate in step so the two can't disagree on screen.
    await prefs.setInt(_usedKey, used);
    await prefs.setString(_dayKey, istDayKey());
    // Publish immediately: every badge reflects the number the server just
    // reported instead of waiting for the next screen to ask for it.
    _publish(
      _isSubscribed() ? (effectiveLimit - used).clamp(0, effectiveLimit) : 0,
    );
  }

  /// The server answered 403 `scan_limit_reached`: today's Pro allowance is
  /// gone. Records the authoritative count so the UI immediately shows zero.
  static Future<void> markLimitReached({int? used, DateTime? resetAt}) =>
      recordServerCounts(
        used: used ?? dailyLimit,
        limit: dailyLimit,
        resetAt: resetAt,
      );

  /// Reserves a barcode scan from the shared server-side daily allowance.
  /// A successful lookup must not count separately in the local counter.
  static Future<void> consumeBarcodeScan() async {
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/scan/consume'),
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode(const <String, dynamic>{'kind': 'barcode'}),
    ).timeout(const Duration(seconds: 10));
    final data = _decodeResponse(response.body);
    if (response.statusCode == 403) {
      if (data?['error'] == 'scan_limit_reached') {
        final used = (data?['scans_used'] as num?)?.toInt();
        await markLimitReached(
          used: used,
          resetAt: DateTime.tryParse(data?['reset_at'] as String? ?? ''),
        );
        throw StateError('Daily Pro scan limit reached');
      }
      if (data?['error'] == 'pro_required') {
        throw StateError('MacroSnap Pro is required to scan');
      }
    }
    if (response.statusCode != 200 || data == null) {
      throw StateError('Could not verify scan access. Please try again.');
    }
    await recordServerCounts(
      used: (data['scans_used'] as num?)?.toInt() ?? 0,
      limit: (data['scans_limit'] as num?)?.toInt() ?? dailyLimit,
      resetAt: DateTime.tryParse(data['reset_at'] as String? ?? ''),
    );
  }

  static Map<String, dynamic>? _decodeResponse(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Bumps the LOCAL estimate by one. Display only — the server counts the
  /// scans that actually happened.
  static Future<int> incrementScan() async {
    final prefs = await SharedPreferences.getInstance();
    final count = (await _localUsed(prefs)) + 1;
    await prefs.setInt(_usedKey, count);
    await prefs.setString(_dayKey, istDayKey());
    return count;
  }

  /// Asks the server for the authoritative numbers (`GET /me/entitlements`).
  /// Best-effort: a failure or a guest leaves the current state untouched and
  /// returns false, and the next scan simply lets the server decide.
  /// How long a server answer is reused before another call goes out.
  ///
  /// Returning to the Cam tab and logging a meal both used to fire a fresh
  /// `GET /me/entitlements`. A badge does not need re-verifying that often —
  /// today's numbers can only change with a scan, and a successful scan
  /// reports its own counts.
  static const Duration _refreshWindow = Duration(seconds: 45);
  static DateTime? _lastRefresh;

  /// Asks the server for the authoritative numbers (`GET /me/entitlements`).
  /// Best-effort: a failure or a guest leaves the current state untouched and
  /// returns false, and the next scan simply lets the server decide.
  ///
  /// Throttled to one call per [_refreshWindow]; pass [force] to bypass it
  /// after something that really changes the allowance (a purchase).
  static Future<bool> refreshFromServer({bool force = false}) async {
    final now = DateTime.now();
    final last = _lastRefresh;
    if (!force && last != null && now.difference(last) < _refreshWindow) {
      // No request: answer with today's known state so the caller can repaint
      // from the numbers already stored.
      return (await _serverState()).isFresh;
    }
    _lastRefresh = now;
    try {
      final res = await AuthHttp.get(
        Uri.parse('${GeminiService.serverUrl}/me/entitlements'),
      ).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return false;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final used = (data['scans_used'] as num?)?.toInt();
      if (used == null) return false;
      await recordServerCounts(
        used: used,
        limit:
            (data['scans_limit'] as num?)?.toInt() ??
            (data['subscribed'] == true ? dailyLimit : 0),
        resetAt: DateTime.tryParse(data['reset_at'] as String? ?? ''),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Reads the already-loaded subscription state.
  ///
  /// This used to call `SubscriptionService.load()` on every check, which
  /// re-read prefs and could fire notifications — i.e. checking the scan
  /// allowance had the side effect of flipping Pro state mid-scan. Startup and
  /// the purchase flow own loading; this is a plain read.
  static bool _isSubscribed() => SubscriptionService.instance.isPro;

  /// Today's local estimate, resetting when the IST day changes.
  static Future<int> _localUsed(SharedPreferences prefs) async {
    final today = istDayKey();
    if (prefs.getString(_dayKey) != today) {
      await prefs.setInt(_usedKey, 0);
      await prefs.setString(_dayKey, today);
      return 0;
    }
    return prefs.getInt(_usedKey) ?? 0;
  }

  /// The last server report, and whether it belongs to today (IST).
  static Future<({int used, int? limit, bool isFresh})> _serverState() async {
    final prefs = await SharedPreferences.getInstance();
    final fresh = prefs.getString(_serverDayKey) == istDayKey();
    return (
      used: prefs.getInt(_serverUsedKey) ?? 0,
      limit: prefs.getInt(_serverLimitKey),
      isFresh: fresh,
    );
  }
}
