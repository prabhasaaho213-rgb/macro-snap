import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_snap/data/account_api_repository.dart';
import 'package:macro_snap/data/diet_plan_repository.dart';
import 'package:macro_snap/data/subscription_api_repository.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/services/auth_http.dart';

void main() {
  late http.Client previousClient;
  late Future<String?> Function({required bool forceRefresh})? previousToken;

  setUp(() {
    previousClient = AuthHttp.client;
    previousToken = AuthHttp.tokenOverride;
    AuthHttp.tokenOverride = ({required forceRefresh}) async => 'test-token';
  });

  tearDown(() {
    AuthHttp.client.close();
    AuthHttp.client = previousClient;
    AuthHttp.tokenOverride = previousToken;
  });

  test(
    'account requests use the account endpoints and preserve responses',
    () async {
      final paths = <String>[];
      final bodies = <dynamic>[];
      AuthHttp.client = MockClient((request) async {
        paths.add(request.url.path);
        bodies.add(jsonDecode(request.body));
        expect(request.headers['Authorization'], 'Bearer test-token');
        return http.Response.bytes(utf8.encode('{"message":"done"}'), 202);
      });
      const repository = BackendAccountApiRepository();
      await repository.register('Alex');
      final deleted = await repository.deleteAccount();
      expect(paths, ['/register', '/account/delete']);
      expect(bodies, [
        {'name': 'Alex'},
        <String, dynamic>{},
      ]);
      expect(deleted.status, 202);
      expect(jsonDecode(deleted.body), {'message': 'done'});
    },
  );

  test(
    'registration reports non-success status without leaking response data',
    () async {
      AuthHttp.client = MockClient((request) async {
        return http.Response('private server details', 503);
      });
      await expectLater(
        const BackendAccountApiRepository().register('Alex'),
        throwsA(
          isA<AccountRegistrationException>()
              .having((e) => e.statusCode, 'status code', 503)
              .having(
                (e) => e.toString(),
                'message',
                isNot(contains('private')),
              ),
        ),
      );
    },
  );

  test('registration accepts success after a token refresh', () async {
    var attempts = 0;
    AuthHttp.client = MockClient((request) async {
      attempts++;
      return http.Response('', attempts == 1 ? 401 : 200);
    });
    await const BackendAccountApiRepository().register('Alex');
    expect(attempts, 2);
  });

  test(
    'diet generation sends the selected diet and preserves errors',
    () async {
      AuthHttp.client = MockClient((request) async {
        expect(request.url.path, '/generate-diet-plan');
        final data = jsonDecode(request.body) as Map<String, dynamic>;
        expect(data['weight'], 70);
        expect(data['diet'], DietPreference.vegan.name);
        return http.Response('{"error":"limit"}', 429);
      });
      final profile = DietProfile(
        weightKg: 70,
        heightCm: 180,
        age: 25,
        gender: Gender.male,
        goal: Goal.maintain,
        activity: ActivityLevel.moderate,
      );
      final result = await const BackendDietPlanRepository().generate(
        profile,
        DietPreference.vegan,
      );
      expect(result.statusCode, 429);
      expect(jsonDecode(result.body), {'error': 'limit'});
    },
  );

  test('subscription status reads the current account endpoint', () async {
    AuthHttp.client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/me/payment/status');
      expect(request.headers['Authorization'], 'Bearer test-token');
      return http.Response('{"subscribed":true}', 200);
    });
    final result = await const BackendSubscriptionApiRepository()
        .paymentStatus();
    expect(result.statusCode, 200);
    expect(jsonDecode(result.body), {'subscribed': true});
  });
}
