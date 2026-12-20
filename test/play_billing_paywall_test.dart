import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:macro_snap/screens/subscription_screen.dart';
import 'package:macro_snap/services/play_billing_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Play plans show store prices and switch billing period', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    ProductDetails product(String id, String price) => ProductDetails(
      id: id,
      title: id,
      description: '',
      price: price,
      rawPrice: 9.99,
      currencyCode: 'EUR',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(
          githubBuild: false,
          checkoutSupported: true,
          playEvents: const Stream<PlayBillingEvent>.empty(),
          loadPlayProducts: () async => {
            PlayBillingService.monthlyId: product(
              PlayBillingService.monthlyId,
              '€9.99',
            ),
            PlayBillingService.yearlyId: product(
              PlayBillingService.yearlyId,
              '€99.99',
            ),
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('€9.99'), findsOneWidget);
    expect(find.text('Restore purchases'), findsOneWidget);
    expect(find.textContaining('Razorpay'), findsNothing);
    await tester.tap(find.text('YEARLY'));
    await tester.pump();
    expect(find.text('€99.99'), findsOneWidget);
  });
}
