import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/screens/scan_screen.dart';
import 'package:macro_snap/services/app_locale.dart';
import 'package:macro_snap/services/auth_http.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:macro_snap/widgets/localized_diet_options.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppLocale.instance.setLanguage(null);
    await SubscriptionService.instance.load(resolveAdmin: false);
    AuthHttp.tokenOverride = ({required forceRefresh}) async => 'test';
    AuthHttp.client = MockClient((_) async => http.Response('{"subscribed":false}', 200));
  });

  tearDown(() {
    AuthHttp.tokenOverride = null;
    AuthHttp.client = http.Client();
  });

  testWidgets('language changes reach an open screen and persist', (tester) async {
    await AppLocale.instance.setLanguage('en');
    await tester.pumpWidget(ValueListenableBuilder<Locale?>(
      valueListenable: AppLocale.instance.locale,
      builder: (_, locale, _) => MaterialApp(
        locale: locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const ScanScreen(),
      ),
    ));
    await tester.pump();
    expect(find.text('View Pro plans'), findsOneWidget);

    await AppLocale.instance.setLanguage('es');
    await tester.pumpAndSettle();
    final spanish = lookupAppLocalizations(const Locale('es'));
    expect(find.text(spanish.uiViewProPlans04a50a), findsOneWidget);
    expect(find.text('View Pro plans'), findsNothing);

    await AppLocale.instance.setLanguage('ar');
    await tester.pumpAndSettle();
    final arabic = lookupAppLocalizations(const Locale('ar'));
    final button = find.text(arabic.uiViewProPlans04a50a);
    expect(button, findsOneWidget);
    expect(Directionality.of(tester.element(button)), TextDirection.rtl);

    await AppLocale.instance.setLanguage('en');
    await AppLocale.instance.load();
    expect(AppLocale.instance.locale.value, const Locale('en'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app_language'), 'en');
  });

  test('rapid language changes retain the last choice', () async {
    await Future.wait([
      AppLocale.instance.setLanguage('es'),
      AppLocale.instance.setLanguage('hi'),
      AppLocale.instance.setLanguage('ar'),
    ]);
    await AppLocale.instance.load();
    expect(AppLocale.instance.locale.value, const Locale('ar'));
    expect((await SharedPreferences.getInstance()).getString('app_language'), 'ar');
  });

  testWidgets('diet options follow the selected locale', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Builder(builder: (context) => Text(
        '${localizedGoal(context, Goal.loseWeight)} · '
        '${localizedDiet(context, DietPreference.vegan)}',
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Pérdida de peso · Vegano'), findsOneWidget);
  });
}
