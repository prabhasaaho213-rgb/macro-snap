import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:macro_snap/services/privacy_choices.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PrivacyChoices.consentKeyOverride = 'test-account';
    PrivacyChoices.consentOverride = null;
  });

  tearDown(() {
    PrivacyChoices.consentKeyOverride = null;
    PrivacyChoices.consentOverride = null;
  });

  Future<void> openConsent(
    WidgetTester tester, {
    bool assistant = false,
    bool both = true,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                if (assistant) {
                  await PrivacyChoices.ensureAssistantConsent(
                    context,
                    offerBoth: both,
                  );
                } else {
                  await PrivacyChoices.ensureAiConsent(
                    context,
                    offerBoth: both,
                  );
                }
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('first opt-in can enable nutrition and coaching together', (
    tester,
  ) async {
    await openConsent(tester);
    expect(find.text('AI features and privacy'), findsOneWidget);
    await tester.tap(find.text('Allow both'));
    await tester.pumpAndSettle();
    expect(await PrivacyChoices.allowed(), isTrue);
    expect(await PrivacyChoices.assistantAllowed(), isTrue);
  });

  testWidgets('coaching can also offer the combined choice', (tester) async {
    await openConsent(tester, assistant: true);
    await tester.tap(find.text('Allow both'));
    await tester.pumpAndSettle();
    expect(await PrivacyChoices.allowed(), isTrue);
    expect(await PrivacyChoices.assistantAllowed(), isTrue);
  });

  testWidgets('declining never enables either feature', (tester) async {
    await openConsent(tester);
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(await PrivacyChoices.allowed(), isFalse);
    expect(await PrivacyChoices.assistantAllowed(), isFalse);
  });

  testWidgets('an existing opt-out is not overwritten by the combined prompt', (
    tester,
  ) async {
    await PrivacyChoices.setAllowed(false);
    await openConsent(tester, assistant: true);
    expect(find.text('Allow both'), findsNothing);
    await tester.tap(find.text('Allow AI processing'));
    await tester.pumpAndSettle();
    expect(await PrivacyChoices.allowed(), isFalse);
    expect(await PrivacyChoices.assistantAllowed(), isTrue);
  });

  testWidgets(
    'settings can request one permission without enabling the other',
    (tester) async {
      await openConsent(tester, both: false);
      expect(find.text('Allow both'), findsNothing);
      await tester.tap(find.text('Allow AI processing'));
      await tester.pumpAndSettle();
      expect(await PrivacyChoices.allowed(), isTrue);
      expect(await PrivacyChoices.assistantAllowed(), isFalse);
    },
  );
}
