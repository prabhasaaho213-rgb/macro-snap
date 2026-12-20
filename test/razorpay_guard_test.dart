import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:macro_snap/services/razorpay_service.dart';

/// The money path: a retry must never mint a second subscription, and someone
/// who is already Pro must never be sent to checkout again. Both are
/// regression guards for the in-app Razorpay flow shipped in 1.4.96.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('razorpay_flutter');
  tearDown(() {
    RazorpayService.createSubscriptionForTest = null;
    RazorpayService.refreshStatusForTest = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'verified email refresh retries only the rejected checkout once',
    () async {
      var sends = 0;
      var refreshes = 0;
      final response = await RazorpayService.retryAfterVerifiedEmail(
        send: () async => ++sends == 1
            ? http.Response('{"error":"email_not_verified"}', 403)
            : http.Response('{}', 200),
        refresh: () async {
          refreshes++;
          return true;
        },
      );
      expect(response.statusCode, 200);
      expect(sends, 2);
      expect(refreshes, 1);
    },
  );

  test('checkout eligibility errors do not trigger an email retry', () async {
    var refreshes = 0;
    final response = await RazorpayService.retryAfterVerifiedEmail(
      send: () async => http.Response('{"error":"checkout_disabled"}', 403),
      refresh: () async {
        refreshes++;
        return true;
      },
    );
    expect(response.statusCode, 403);
    expect(refreshes, 0);
  });

  test(
    'a second tap while checkout is opening creates no second subscription',
    () async {
      var created = 0;
      final gate = Completer<Map<String, dynamic>>();
      RazorpayService.refreshStatusForTest = () async => false;
      RazorpayService.createSubscriptionForTest = ({required String name}) {
        created++;
        return gate.future;
      };

      final first = RazorpayService.purchase(name: 'Ada');
      // Let the first call get as far as the server request.
      await Future<void>.delayed(Duration.zero);

      final second = await RazorpayService.purchase(name: 'Ada');
      expect(second.outcome, PaymentOutcome.pending);
      expect(second.message, contains('already in progress'));
      expect(created, 1, reason: 'one purchase attempt, one subscription');

      gate.completeError(Exception('test stops the flow here'));
      expect((await first).outcome, PaymentOutcome.failed);
    },
  );

  test('hosted checkout accepts only HTTPS Razorpay links', () {
    expect(
      RazorpayService.trustedCheckoutUrl('https://rzp.io/i/example'),
      isNotNull,
    );
    expect(
      RazorpayService.trustedCheckoutUrl(
        'https://checkout.razorpay.com/example',
      ),
      isNotNull,
    );
    expect(
      RazorpayService.trustedCheckoutUrl('https://razorpay.com.evil.example'),
      isNull,
    );
    expect(
      RazorpayService.trustedCheckoutUrl('http://rzp.io/i/example'),
      isNull,
    );
    expect(
      RazorpayService.trustedCheckoutUrl('https://user@rzp.io/i/example'),
      isNull,
    );
  });

  test(
    'native launch errors complete the checkout instead of hanging',
    () async {
      RazorpayService.refreshStatusForTest = () async => false;
      RazorpayService.createSubscriptionForTest =
          ({required String name}) async => {
            'subscription_id': 'sub_test',
            'razorpay_key': 'rzp_test_key',
          };
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
            throw PlatformException(code: 'launch_failed');
          });
      final result = await RazorpayService.purchase(name: 'Ada');
      expect(result.outcome, PaymentOutcome.failed);
    },
  );

  test('network errors are not mistaken for cancellation', () async {
    RazorpayService.refreshStatusForTest = () async => false;
    RazorpayService.createSubscriptionForTest =
        ({required String name}) async => {
          'subscription_id': 'sub_test',
          'razorpay_key': 'rzp_test_key',
        };
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (_) async => {
            'type': 1,
            'data': {'code': 0, 'message': 'Network error'},
          },
        );
    final result = await RazorpayService.purchase(name: 'Ada');
    expect(result.outcome, PaymentOutcome.failed);
  });

  test(
    'already subscribed → success, and no subscription is created',
    () async {
      var created = 0;
      RazorpayService.refreshStatusForTest = () async => true;
      RazorpayService
          .createSubscriptionForTest = ({required String name}) async {
        created++;
        return {'subscription_id': 'sub_test', 'razorpay_key': 'rzp_test_key'};
      };

      final result = await RazorpayService.purchase(name: 'Ada');
      expect(result.outcome, PaymentOutcome.success);
      expect(created, 0, reason: 'a paid user is never charged twice');
    },
  );

  test('a fresh purchase still reaches the server create call', () async {
    var created = 0;
    RazorpayService.refreshStatusForTest = () async => false;
    RazorpayService.createSubscriptionForTest = ({required String name}) async {
      created++;
      return {'subscription_id': '', 'razorpay_key': ''};
    };

    final result = await RazorpayService.purchase(name: 'Ada');
    // An empty subscription id is a failed start, but the call did happen.
    expect(result.outcome, PaymentOutcome.failed);
    expect(created, 1);
  });
}
