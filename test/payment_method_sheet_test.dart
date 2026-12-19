import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/widgets/payment_method_sheet.dart';

void main() {
  Future<void> openSheet(
    WidgetTester tester, {
    required bool razorAvailable,
    required ValueChanged<PaymentSelection?> onResult,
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
                  razorAvailable: razorAvailable,
                  unavailableReason: 'Razorpay is temporarily unavailable',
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

  testWidgets('Razorpay is the only checkout method', (tester) async {
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: true,
      onResult: (value) => result = value,
    );
    expect(find.text('₹99'), findsOneWidget);
    expect(find.text('Google Play Pay'), findsNothing);
    await tester.tap(find.text('Continue · Razorpay'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.razorpay);
    expect(result?.yearly, false);
  });

  testWidgets('unavailable Razorpay explains why checkout cannot start', (
    tester,
  ) async {
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: false,
      onResult: (value) => result = value,
    );
    await tester.tap(find.text('Razorpay'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Razorpay is temporarily unavailable'), findsWidgets);
    expect(result, isNull);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.retry);
  });

  testWidgets('yearly term reaches Razorpay with the yearly amount', (
    tester,
  ) async {
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: true,
      onResult: (value) => result = value,
    );
    await tester.tap(find.text('Yearly plan').last);
    await tester.pumpAndSettle();
    expect(find.text('₹999'), findsOneWidget);
    await tester.tap(find.text('Razorpay'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.razorpay);
    expect(result?.yearly, true);
  });

  testWidgets('monthly Razorpay works without Play products', (tester) async {
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: true,
      onResult: (value) => result = value,
    );
    await tester.tap(find.text('Razorpay'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.razorpay);
    expect(result?.yearly, false);
  });
}
