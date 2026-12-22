import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_snap/screens/scan_screen.dart';
import 'package:macro_snap/screens/text_meal_screen.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> setAccess(bool pro) async {
    SharedPreferences.setMockInitialValues({'subscribed': pro});
    await SubscriptionService.instance.load(resolveAdmin: false);
  }

  setUp(() {
    AuthHttp.tokenOverride = ({required forceRefresh}) async => 'test';
    AuthHttp.client = MockClient(
      (_) async => http.Response('{"subscribed":false}', 200),
    );
  });

  tearDown(() {
    AuthHttp.tokenOverride = null;
    AuthHttp.client = http.Client();
  });

  testWidgets('free scan screen hides typed meal and offers Pro plans', (
    tester,
  ) async {
    await setAccess(false);
    await tester.pumpWidget(const MaterialApp(home: ScanScreen()));
    await tester.pump();
    expect(find.text('Type a meal'), findsNothing);
    expect(find.text('View Pro plans'), findsOneWidget);
  });

  testWidgets('direct typed meal route requires Pro', (tester) async {
    await setAccess(false);
    await tester.pumpWidget(const MaterialApp(home: TextMealScreen()));
    expect(find.byType(TextField), findsNothing);
    expect(
      find.text('A Pro subscription is required for estimates.'),
      findsOneWidget,
    );
  });

  testWidgets('Pro users can still enter a typed meal', (tester) async {
    await setAccess(true);
    await tester.pumpWidget(const MaterialApp(home: TextMealScreen()));
    expect(find.byType(TextField), findsWidgets);
    expect(find.text('Text & voice log'), findsOneWidget);
    expect(find.text('Estimated totals'), findsOneWidget);
    expect(find.text('Review and edit before logging'), findsOneWidget);
  });

  testWidgets('serving preset scales editable nutrition totals', (
    tester,
  ) async {
    await setAccess(true);
    await tester.pumpWidget(const MaterialApp(home: TextMealScreen()));
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(5));
    await tester.enterText(fields.at(1), '100');
    await tester.enterText(fields.at(2), '10');
    await tester.enterText(fields.at(3), '20');
    await tester.enterText(fields.at(4), '5');
    await tester.ensureVisible(find.text('10 oz'));
    await tester.tap(find.text('10 oz'));
    await tester.pump();
    expect(tester.widget<TextField>(fields.at(1)).controller!.text, '283');
    expect(tester.widget<TextField>(fields.at(2)).controller!.text, '28.3');
    expect(tester.widget<TextField>(fields.at(3)).controller!.text, '56.6');
    expect(tester.widget<TextField>(fields.at(4)).controller!.text, '14.2');
  });
}
