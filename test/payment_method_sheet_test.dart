import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/widgets/payment_method_sheet.dart';

void main() {
  Future<void> openSheet(
    WidgetTester tester, {
    required bool razorAvailable,
    required bool playAvailable,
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
                  monthlyPlayPrice: '₹109',
                  yearlyPlayPrice: '₹1099',
                  monthlyPlayAvailable: playAvailable,
                  yearlyPlayAvailable: playAvailable,
                  monthlyRazorAvailable: razorAvailable,
                  yearlyRazorAvailable: razorAvailable,
                  unavailableReason: 'Play plans unavailable',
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
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: true,
      playAvailable: true,
      onResult: (value) => result = value,
    );
    expect(find.text('₹99'), findsOneWidget);
    await tester.tap(find.text('Google Play Pay'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.googlePlay);
    expect(result?.yearly, false);
  });

  testWidgets('unavailable providers explain why checkout cannot start', (
    tester,
  ) async {
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: false,
      playAvailable: false,
      onResult: (value) => result = value,
    );
    await tester.tap(find.text('Razorpay'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(
      find.text(
        'Razorpay becomes available after billing-choice setup is complete.',
      ),
      findsNWidgets(2),
    );
    expect(result, isNull);
    await tester.tap(find.text('Retry payment methods'));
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
      playAvailable: true,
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

  testWidgets('direct Razorpay is selectable when Play plans are unavailable', (
    tester,
  ) async {
    PaymentSelection? result;
    await openSheet(
      tester,
      razorAvailable: true,
      playAvailable: false,
      onResult: (value) => result = value,
    );
    await tester.tap(find.text('Razorpay'));
    await tester.pumpAndSettle();
    expect(result?.method, PaymentMethod.razorpay);
    expect(result?.yearly, false);
  });
}
