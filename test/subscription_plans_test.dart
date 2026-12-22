import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:macro_snap/screens/subscription_screen.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/services/play_billing_service.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:macro_snap/ui/stitch/stitch_tokens.dart';
import 'package:macro_snap/widgets/glow_subscribe_slider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Pro page shows advertised prices independently of store availability.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpPaywall(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SubscriptionScreen(checkoutSupported: false)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('a normal user sees the Stitch Pro offer and benefits', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'phone': 'guest_test',
      'email': 'someone@example.com',
    });

    await pumpPaywall(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('MacroSnap Pro'), findsOneWidget);
    expect(find.text('Everything in Pro'), findsOneWidget);
    expect(find.text('MONTHLY'), findsOneWidget);
    expect(find.text('YEARLY'), findsOneWidget);
    expect(find.textContaining('₹99', findRichText: true), findsWidgets);
    expect(find.textContaining('₹999', findRichText: true), findsWidgets);
    expect(find.textContaining('Price unavailable'), findsNothing);
    expect(find.text('Subscribe'), findsNothing);
    expect(
      find.text('Purchases are unavailable in this build.'),
      findsOneWidget,
    );
    expect(find.text('Choose payment method'), findsNothing);
    expect(find.textContaining('Subscribe for'), findsNothing);
    expect(find.text('10 meal and barcode scans daily'), findsOneWidget);
    expect(find.text('Unlimited habits & private leagues'), findsOneWidget);
    expect(find.text('CURRENT PLAN'), findsNothing);
    expect(find.text('Free'), findsNothing);
    expect(
      find.textContaining('Lifetime'),
      findsNothing,
      reason: 'Lifetime Pro is not a plan offered to users',
    );
  });

  testWidgets('build without direct checkout offers no billing actions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'phone': 'guest_test'});
    await pumpPaywall(tester);
    expect(find.textContaining('₹99', findRichText: true), findsWidgets);
    expect(find.text('Google Play Pay'), findsNothing);
    expect(find.text('Razorpay'), findsNothing);
    expect(find.text('Subscribe'), findsNothing);
    expect(find.text('Restore purchases'), findsNothing);
    expect(
      find.text('Purchases are unavailable in this build.'),
      findsOneWidget,
    );
  });

  testWidgets('the admin still sees their Lifetime Pro marker', (tester) async {
    // The privilege is a Firebase custom claim; the harness has no Firebase
    // app, so the claim check is injected.
    SubscriptionService.adminCheckOverride = () async => true;
    addTearDown(() => SubscriptionService.adminCheckOverride = null);
    SharedPreferences.setMockInitialValues({'phone': 'admin_test'});

    await pumpPaywall(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Lifetime'), findsWidgets);
    expect(find.text('Everything in Pro'), findsOneWidget);
    expect(find.text('Free'), findsNothing);
  });

  testWidgets('plan cards are informational and stay readable', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpPaywall(tester);
    Color? labelColor(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;
    expect(labelColor('MONTHLY'), StitchTokens.onSurfaceVariant);
    expect(labelColor('YEARLY'), StitchTokens.onSurfaceVariant);
    await tester.tap(find.text('YEARLY'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(labelColor('YEARLY'), StitchTokens.onSurfaceVariant);
    expect(labelColor('MONTHLY'), StitchTokens.onSurfaceVariant);
  });

  testWidgets('eligible Google Play checkout uses the subscribe slider', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      AccountPartition.accountIdentifierPreferenceKey: 'test@example.com',
    });
    AuthHttp.tokenOverride = ({required forceRefresh}) async => 'test';
    AuthHttp.client = MockClient(
      (_) async => http.Response('{"subscribed":false}', 200),
    );
    addTearDown(() {
      AuthHttp.tokenOverride = null;
      AuthHttp.client = http.Client();
    });
    final product = ProductDetails(
      id: PlayBillingService.monthlyId,
      title: 'Monthly',
      description: 'Pro',
      price: '₹99',
      rawPrice: 99,
      currencyCode: 'INR',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(
          githubBuild: false,
          checkoutSupported: true,
          loadPlayProducts: () async => {product.id: product},
          playEvents: const Stream.empty(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(GlowSubscribeSlider), findsOneWidget);
    expect(find.text('Slide to subscribe'), findsOneWidget);
  });
}
