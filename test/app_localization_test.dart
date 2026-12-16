import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/widgets/localized_text.dart';

void main() {
  testWidgets('Arabic resources set RTL and translate shared labels', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: LocalizedText(AppText.settings)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(LocalizedText))), TextDirection.rtl);
  });
}
