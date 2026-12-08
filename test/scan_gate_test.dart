import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/services/scan_gate.dart';
import 'package:macro_snap/services/subscription_service.dart';

/// Scans require Pro and are capped at 10 per IST day. The SERVER is the
/// authority: the local counter is only a display estimate, and a count the
/// server sent is trusted only when it arrived today.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Fresh prefs + subscription state for each test (the subscription service
  /// is a singleton, so its state would otherwise leak between tests).
  Future<void> reset({bool subscribed = false}) async {
    SharedPreferences.setMockInitialValues(
      subscribed ? {'subscribed': true} : {},
    );
    await SubscriptionService.instance.load();
  }

  setUp(() async {
    AuthHttp.tokenOverride = ({required forceRefresh}) async => 'tok';
    AuthHttp.client = MockClient(
      (_) async => http.Response('{"subscribed":false}', 200),
    );
  });

  tearDown(() {
    AuthHttp.tokenOverride = null;
    AuthHttp.client = http.Client();
  });

  test('the day boundary is IST midnight, not UTC', () {
    // 18:29 UTC is 23:59 IST on the 16th; one minute later it is the 17th.
    expect(
      ScanGate.istDayKey(DateTime.utc(2026, 10, 16, 18, 29)),
      '2026-10-16',
    );
    expect(
      ScanGate.istDayKey(DateTime.utc(2026, 10, 16, 18, 30)),
      '2026-10-17',
    );
    // 05:30 UTC is 11:00 IST, still the same IST day.
    expect(ScanGate.istDayKey(DateTime.utc(2026, 10, 17, 5, 30)), '2026-10-17');
    expect(ScanGate.dailyLimit, 10);
  });

  test('free accounts cannot scan even with an unspent allowance', () async {
    await reset();
    await ScanGate.recordServerCounts(used: 0, limit: 10);
    expect(ScanGate.remaining.value, 0);
    expect(await ScanGate.canScan(), isFalse);
    expect(await ScanGate.getScansRemaining(), 0);
  });

  test('a server count received today drives the display', () async {
    await reset(subscribed: true);
    await ScanGate.recordServerCounts(used: 2, limit: 10);

    expect(await ScanGate.getScansRemaining(), 8);
    expect(await ScanGate.getScansUsed(), 2);
    expect(await ScanGate.canScan(), isTrue);
  });

  test('an exhausted LOCAL estimate alone never blocks a scan', () async {
    await reset(subscribed: true);
    // Burn past the display limit with no server number at all.
    for (var i = 0; i < 10; i++) {
      await ScanGate.incrementScan();
    }

    expect(
      await ScanGate.getScansRemaining(),
      0,
      reason: 'the local estimate says 0 left',
    );
    expect(
      await ScanGate.canScan(),
      isTrue,
      reason: 'the local display estimate never blocks; the server decides',
    );
  });

  test('a server count of 10/10 today stops offering scans', () async {
    await reset(subscribed: true);
    await ScanGate.recordServerCounts(used: 10, limit: 10);

    expect(await ScanGate.getScansRemaining(), 0);
    expect(await ScanGate.canScan(), isFalse);
  });

  test("yesterday's server count is ignored", () async {
    SharedPreferences.setMockInitialValues({
      'subscribed': true,
      'server_scan_used': 3,
      'server_scan_limit': 10,
      'server_scan_day': '2020-01-01',
    });
    await SubscriptionService.instance.load();

    expect(
      await ScanGate.canScan(),
      isTrue,
      reason: 'a stale count must never block today',
    );
    expect(
      await ScanGate.getScansRemaining(),
      ScanGate.dailyLimit,
      reason: 'nor may it be shown as today\'s usage',
    );
  });

  test('the local estimate resets when the IST day changes', () async {
    SharedPreferences.setMockInitialValues({
      'subscribed': true,
      'scan_count': 10,
      'scan_day': '2020-01-01',
    });
    await SubscriptionService.instance.load();

    expect(await ScanGate.getScansRemaining(), ScanGate.dailyLimit);
  });

  test(
    'a 403 sets the stored count to the limit, so the UI shows 0 left',
    () async {
      await reset(subscribed: true);
      await ScanGate.markLimitReached();

      expect(await ScanGate.getScansRemaining(), 0);
      expect(await ScanGate.getScansUsed(), ScanGate.dailyLimit);
      expect(await ScanGate.canScan(), isFalse);
    },
  );

  test(
    'Pro is capped at 10 scans and is blocked at the server limit',
    () async {
      await reset(subscribed: true);
      await ScanGate.recordServerCounts(used: 10, limit: 10);

      expect(await ScanGate.getScansRemaining(), 0);
      expect(await ScanGate.canScan(), isFalse);
    },
  );

  test('refreshFromServer adopts the numbers the server reports', () async {
    await reset(subscribed: true);
    AuthHttp.client = MockClient((req) async {
      expect(req.url.path, '/me/entitlements');
      expect(req.headers['Authorization'], 'Bearer tok');
      return http.Response(
        jsonEncode({
          'subscribed': true,
          'scans_used': 1,
          'scans_limit': 10,
          'scans_remaining': 9,
          'scan_day': '2026-10-16',
          'reset_at': '2026-10-16T18:30:00.000Z',
        }),
        200,
      );
    });

    expect(await ScanGate.refreshFromServer(force: true), isTrue);
    expect(await ScanGate.getScansRemaining(), 9);
    expect(
      await ScanGate.getResetAt(),
      DateTime.parse('2026-10-16T18:30:00.000Z'),
      reason: 'the reset time is kept for the countdown',
    );
  });

  test('a failed refresh leaves the current state alone', () async {
    await reset(subscribed: true);
    AuthHttp.client = MockClient(
      (_) async => http.Response('{"error":"unauthenticated"}', 401),
    );

    expect(await ScanGate.refreshFromServer(force: true), isFalse);
    expect(await ScanGate.getScansRemaining(), ScanGate.dailyLimit);
    expect(await ScanGate.canScan(), isTrue);
  });
}
