import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:macro_snap/screens/subscription_screen.dart';
import 'package:macro_snap/services/play_billing_service.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:macro_snap/ui/stitch/stitch_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Pro page shows advertised prices independently of store availability.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpPaywall(
    WidgetTester tester, {
    Future<Map<String, ProductDetails>> Function()? loadProducts,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(loadProducts: loadProducts ?? () async => {}),
      ),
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
    expect(find.text('Subscribe'), findsOneWidget);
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

  testWidgets('a failed price query can be retried without offering checkout', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'phone': 'guest_test'});
    var attempts = 0;
    final pending = Completer<Map<String, ProductDetails>>();
    final yearly = ProductDetails(
      id: PlayBillingService.yearlyId,
      title: 'Yearly',
      description: 'Pro',
      price: '€19.99',
      rawPrice: 19.99,
      currencyCode: 'EUR',
    );
    await pumpPaywall(
      tester,
      loadProducts: () async {
        attempts++;
        if (attempts == 1) return pending.future;
        return {PlayBillingService.yearlyId: yearly};
      },
    );
    expect(find.textContaining('₹99', findRichText: true), findsWidgets);
    pending.completeError(
      const PlayProductException(PlayProductProblem.storeUnavailable),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Subscribe'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Google Play Billing is unavailable'),
      findsOneWidget,
    );
    expect(find.text('Razorpay'), findsOneWidget);
    expect(find.text('Google Play Pay'), findsOneWidget);
    await tester.tap(find.text('Retry payment methods'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(attempts, 2);
    expect(find.text('Retry payment methods'), findsNothing);
    expect(find.text('Subscribe'), findsOneWidget);
    await tester.tap(find.text('Subscribe'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yearly plan').last);
    await tester.pumpAndSettle();
    expect(find.text('€19.99'), findsOneWidget);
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
}
