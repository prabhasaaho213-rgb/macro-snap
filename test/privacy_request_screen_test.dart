import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/screens/privacy_request_screen.dart';
import 'package:macro_snap/widgets/serving_amount_dialog.dart';

void main() {
  test('privacy request opens an editable email without account details', () {
    final uri = PrivacyRequestScreen.requestUri('Opt out of sale or sharing');
    expect(uri.scheme, 'mailto');
    expect(uri.path, PrivacyRequestScreen.email);
    expect(uri.queryParameters['subject'], contains('Opt out of sale or sharing'));
    expect(uri.queryParameters.keys, unorderedEquals(['subject', 'body']));
  });

  testWidgets('privacy request labels follow Arabic direction', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const PrivacyRequestScreen(),
    ));
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(find.byType(PrivacyRequestScreen))), TextDirection.rtl);
    expect(find.text('اختر طلبًا'), findsOneWidget);
  });

  testWidgets('serving amount retains weights above one kilogram', (tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      TextButton(onPressed: () async {
        result = await showDialog<int>(context: context, builder: (_) =>
          const ServingAmountDialog(initialGrams: 1500));
      }, child: const Text('Open')))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(result, 1500);
  });
}
