import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/screens/subscription_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android build opens only the Razorpay plan sheet', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'phone': 'guest_test'});
    PackageInfo.setMockInitialValues(
      appName: 'MacroSnap',
      packageName: 'com.macrosnap.macro_snap',
      version: '1.5.74',
      buildNumber: '10600',
      buildSignature: '',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SubscriptionScreen(
          checkDirectRazorpay: () async => true,
          checkoutSupported: true,
          githubBuild: true,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Slide to subscribe'), findsOneWidget);
    expect(find.text('Google Play Pay'), findsNothing);
    await tester.tap(find.text('Slide to subscribe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Razorpay'), findsWidgets);
    expect(find.text('Google Play Pay'), findsNothing);
    expect(find.text('Monthly plan'), findsWidgets);
    expect(find.text('Yearly plan'), findsWidgets);
    await tester.tap(find.text('Continue · Razorpay'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('MacroSnap Pro · ₹99/month'), findsOneWidget);
  });
}
