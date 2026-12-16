import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/widgets/payment_method_sheet.dart';

void main() {
  Future<void> openSheet(
    WidgetTester tester, {
    required bool razorAvailable,
    required bool playAvailable,
    required ValueChanged<PaymentMethod?> onResult,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => onResult(
                await showPaymentMethodSheet(
                  context,
                  planName: 'Monthly plan',
                  renewal: 'Renews monthly · Cancel anytime',
                  playPrice: '₹109',
                  razorPrice: '₹99',
                  playAvailable: playAvailable,
                  razorAvailable: razorAvailable,
                ),
              ),
              child: const Text('Subscribe'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Subscribe'));
    await tester.pumpAndSettle();
  }

  testWidgets('selects the available provider and returns it on continue', (
    tester,
  ) async {
    PaymentMethod? result;
    await openSheet(
      tester,
      razorAvailable: true,
      playAvailable: true,
      onResult: (value) => result = value,
    );
    expect(find.text('₹99'), findsOneWidget);
    await tester.tap(find.text('Google Play Pay'));
    await tester.pumpAndSettle();
    expect(find.text('₹109'), findsOneWidget);
    await tester.tap(find.text('Continue · Google Play Pay'));
    await tester.pumpAndSettle();
    expect(result, PaymentMethod.googlePlay);
  });

  testWidgets('unavailable providers cannot start checkout', (tester) async {
    PaymentMethod? result;
    await openSheet(
      tester,
      razorAvailable: false,
      playAvailable: false,
      onResult: (value) => result = value,
    );
    await tester.tap(find.text('Razorpay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry payment methods'));
    await tester.pumpAndSettle();
    expect(result, PaymentMethod.retry);
  });
}
