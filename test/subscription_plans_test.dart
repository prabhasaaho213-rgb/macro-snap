import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/screens/subscription_screen.dart';
import 'package:macro_snap/services/currency_service.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Stitch paywall presents the current Pro offer instead of a Free/Pro
/// comparison card. The amounts are quoted in the buyer's own currency, so
/// assert against [CurrencyService] rather than a fixed rupee symbol.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpPaywall(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SubscriptionScreen()));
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
    expect(
      find.textContaining(
        '${CurrencyService.instance.monthlyLabel} /month',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        '${CurrencyService.instance.yearlyLabel} /year',
        findRichText: true,
      ),
      findsOneWidget,
    );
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
}
