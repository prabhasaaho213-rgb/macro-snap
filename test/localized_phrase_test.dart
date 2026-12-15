import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/widgets/localized_phrase.dart';

void main() {
  testWidgets('translated phrases preserve supplied values in Arabic', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: LocalizedPhrase(AppPhrase.uiPhrasee8ec4298ce42, ['DATE', 'TIME'])),
    ));
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.byType(Text)).data!;
    expect(text, contains('DATE'));
    expect(text, contains('TIME'));
    expect(Directionality.of(tester.element(find.byType(LocalizedPhrase))), TextDirection.rtl);
  });
}
