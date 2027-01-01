import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/screens/admin_dashboard_screen.dart';
import 'package:macro_snap/services/admin_dashboard_service.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/widgets/admin_gemini_usage_card.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _VerifiedAdmin extends Fake implements User {
  @override
  String get uid => 'owner';

  @override
  bool get emailVerified => true;

  @override
  Future<IdTokenResult> getIdTokenResult([bool forceRefresh = false]) async =>
      _AdminToken();
}

class _AdminToken extends Fake implements IdTokenResult {
  @override
  Map<String, dynamic> get claims => {'admin': true};
}

http.Response _usageResponse({int requests = 8, num? target}) => http.Response(
  jsonEncode({
    'model': 'gemini-3.5-flash-lite',
    'dailyRequestTarget': target,
    'today': '2026-12-27',
    'current': {
      'requests': requests,
      'failures': 1,
      'rateLimited': 1,
      'inputTokens': 100,
      'outputTokens': 20,
      'estimatedUsd': 0.01,
      'unpricedRequests': 1,
      'operations': {'scan': 8},
      'operationUsage': {
        'scan': {'requests': 8, 'estimatedUsd': 0.01, 'unpricedRequests': 0},
      },
      'localResults': {'diet': 3},
    },
    'week': {'requests': 12, 'estimatedUsd': 0.02},
    'alerts': [
      {'kind': 'rate_limited', 'level': 'warning', 'value': 1},
    ],
  }),
  200,
);

void main() {
  testWidgets('Gemini usage displays model, costs and rate-limit alerts', (
    tester,
  ) async {
    final original = AuthHttp.client;
    addTearDown(() => AuthHttp.client = original);
    AuthHttp.client = MockClient((request) async {
      expect(request.url.path, '/admin/gemini-usage');
      return _usageResponse();
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminGeminiUsageCard(revision: 0)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Model · gemini-3.5-flash-lite'), findsOneWidget);
    expect(find.textContaining('8 requests'), findsOneWidget);
    expect(find.textContaining('rate-limit responses'), findsOneWidget);
    expect(find.text('scan · \$0.0100'), findsOneWidget);
    expect(find.text('Local diet: 3'), findsOneWidget);
  });

  testWidgets('Gemini daily usage shows target percentage and caps the bar', (
    tester,
  ) async {
    final original = AuthHttp.client;
    addTearDown(() => AuthHttp.client = original);
    var requests = 8;
    AuthHttp.client = MockClient(
      (_) async => _usageResponse(requests: requests, target: 10),
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminGeminiUsageCard(revision: 0)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('80%'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      closeTo(0.8, 0.001),
    );

    requests = 12;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminGeminiUsageCard(revision: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('120%'), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      1.0,
    );
  });

  testWidgets('Gemini daily usage handles a disabled target', (tester) async {
    final original = AuthHttp.client;
    addTearDown(() => AuthHttp.client = original);
    AuthHttp.client = MockClient((_) async => _usageResponse());
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AdminGeminiUsageCard(revision: 0)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Daily request target unavailable'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('visible dashboard refreshes revenue after a payment', (
    tester,
  ) async {
    final original = AuthHttp.client;
    addTearDown(() => AuthHttp.client = original);
    var paymentCount = 3;
    var requests = 0;
    var settingsOpened = false;
    const alerts = MethodChannel('macrosnap/admin_alerts');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(alerts, (call) async {
      if (call.method == 'notificationsEnabled') return false;
      settingsOpened = call.method == 'openNotificationSettings';
      return settingsOpened;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(alerts, null));
    AuthHttp.client = MockClient((request) async {
      if (request.url.path == '/admin/gemini-usage') return _usageResponse();
      requests++;
      return http.Response(
        jsonEncode({
          'grossRevenuePaise': paymentCount * 100,
          'recordedPayments': paymentCount,
          'activeDays': 30,
          'googlePlay': {'activeUsers': 0, 'freeUsers': 0, 'proUsers': 0},
          'asOf': '2026-12-03T12:10:48Z',
        }),
        200,
      );
    });
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pumpAndSettle();
    expect(find.text('₹3.00'), findsOneWidget);
    await tester.tap(find.text('Admin notifications are off'));
    await tester.pump();
    expect(settingsOpened, isTrue);

    paymentCount = 4;
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('₹4.00'), findsOneWidget);
    expect(requests, 2);
  });

  testWidgets('admin dashboard shows recorded revenue and each user count', (
    tester,
  ) async {
    final original = AuthHttp.client;
    AuthHttp.client = MockClient((request) async {
      if (request.url.path == '/admin/gemini-usage') return _usageResponse();
      expect(request.url.path, '/admin/dashboard');
      return http.Response(
        jsonEncode({
          'activeDays': 30,
          'totalUsers': 100,
          'googlePlay': {
            'totalUsers': 50,
            'activeUsers': 23,
            'freeUsers': 42,
            'proUsers': 8,
          },
          'grossRevenuePaise': 5150,
          'recordedPayments': 3,
          'asOf': '2026-11-30T05:00:00Z',
        }),
        200,
      );
    });
    addTearDown(() => AuthHttp.client = original);
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const AdminDashboardScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('\u20b951.50'), findsOneWidget);
    expect(find.text('Total users'), findsOneWidget);
    expect(find.text('Active users'), findsOneWidget);
    expect(
      find.text('Play Console data unavailable for this period'),
      findsOneWidget,
    );
    expect(find.text('50'), findsNothing);
    expect(find.text('100'), findsNothing);
    expect(find.text('Free users'), findsOneWidget);
    expect(find.text('Pro on Google Play'), findsOneWidget);
  });

  testWidgets(
    'period changes revenue and Play totals but keeps current subscribers',
    (tester) async {
      tester.view.physicalSize = const Size(500, 1440);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final original = AuthHttp.client;
      addTearDown(() => AuthHttp.client = original);
      AuthHttp.client = MockClient(
        (request) async => request.url.path == '/admin/gemini-usage'
            ? _usageResponse()
            : http.Response(
                jsonEncode({
                  'activeDays': 30,
                  'googlePlay': {
                    'totalUsers': 40,
                    'activeUsers': 11,
                    'freeUsers': 29,
                    'proUsers': 11,
                  },
                  'grossRevenuePaise': 9000,
                  'recordedPayments': 9,
                  'activeSubscribers': 17,
                  'activeProUsers': 25,
                  'playConsole': {
                    'asOf': '2026-11-26',
                    'totals': {'1m': 7, '3m': 20, '6m': 43, 'lifetime': 75},
                  },
                  'asOf': '2026-11-30T05:00:00Z',
                  'periods': {
                    '1m': {
                      'totalUsers': 2,
                      'grossRevenuePaise': 1300,
                      'recordedPayments': 1,
                    },
                    '3m': {
                      'totalUsers': 5,
                      'grossRevenuePaise': 2600,
                      'recordedPayments': 2,
                    },
                    '6m': {
                      'totalUsers': 8,
                      'grossRevenuePaise': 3300,
                      'recordedPayments': 3,
                    },
                    'lifetime': {
                      'totalUsers': 40,
                      'grossRevenuePaise': 9000,
                      'recordedPayments': 9,
                    },
                  },
                }),
                200,
              ),
      );
      await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
      await tester.pumpAndSettle();
      expect(find.text('₹90.00'), findsOneWidget);
      expect(find.text('Active subscribers'), findsOneWidget);
      expect(find.text('Active Pro users'), findsOneWidget);
      expect(find.text('25'), findsOneWidget);
      expect(find.text('17'), findsOneWidget);
      for (final (label, amount, users) in [
        ('1 month', '₹13.00', '7'),
        ('3 months', '₹26.00', '20'),
        ('6 months', '₹33.00', '43'),
        ('Lifetime', '₹90.00', '75'),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text(amount), findsOneWidget);
        expect(find.text(users), findsOneWidget);
        expect(find.text('17'), findsOneWidget);
      }
    },
  );

  test(
    'only an Android Google Play installer marks activity as Play',
    () async {
      final original = AuthHttp.client;
      final oldPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      SharedPreferences.setMockInitialValues({});
      final installed = DateTime(2026, 11, 30);
      final sent = <Map<String, dynamic>>[];
      AuthHttp.client = MockClient((request) async {
        expect(request.url.path, '/me/activity');
        sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response('{}', 200);
      });
      addTearDown(() {
        AuthHttp.client = original;
        debugDefaultTargetPlatformOverride = oldPlatform;
      });

      for (final installer in [
        'com.android.vending',
        'com.android.packageinstaller',
      ]) {
        PackageInfo.setMockInitialValues(
          appName: 'MacroSnap',
          packageName: 'com.macrosnap.macro_snap',
          version: '1.5.37',
          buildNumber: '10545',
          buildSignature: '',
          installerStore: installer,
          installTime: installed,
        );
        await AdminDashboardService.recordActivity(installer);
      }
      expect(sent.first['distribution'], 'google_play');
      expect(sent.first['accountUid'], 'com.android.vending');
      expect(sent.first['installedAt'], installed.millisecondsSinceEpoch);
      expect(sent.first['installId'], isA<String>());
      expect(sent.last, {'accountUid': 'com.android.packageinstaller'});
    },
  );

  test('temporary access failure differs from explicit denial', () async {
    final original = AuthHttp.client;
    addTearDown(() => AuthHttp.client = original);
    final user = _VerifiedAdmin();
    var code = 200;
    AuthHttp.client = MockClient(
      (_) async => http.Response('{"allowed":true}', code),
    );
    expect(await AdminDashboardService.canView(user), isTrue);
    code = 503;
    expect(await AdminDashboardService.canView(user), isNull);
    code = 403;
    expect(await AdminDashboardService.canView(user), isFalse);
  });

  test(
    'a confirmed owner stays eligible until the decision is revoked',
    () async {
      SharedPreferences.setMockInitialValues({});
      final user = _VerifiedAdmin();
      expect(await AdminDashboardService.wasAllowed(user), isFalse);
      await AdminDashboardService.rememberAccess(user, true);
      expect(await AdminDashboardService.wasAllowed(user), isTrue);
      await AdminDashboardService.rememberAccess(user, false);
      expect(await AdminDashboardService.wasAllowed(user), isFalse);
    },
  );

  testWidgets('unauthorized response displays no metrics', (tester) async {
    final original = AuthHttp.client;
    AuthHttp.client = MockClient((_) async => http.Response('{}', 403));
    addTearDown(() => AuthHttp.client = original);
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard unavailable'), findsOneWidget);
    expect(find.text('Recorded gross revenue'), findsNothing);
  });
}
