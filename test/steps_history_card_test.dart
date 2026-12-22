import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/l10n/app_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:macro_snap/widgets/steps_history_card.dart';

void main() {
  testWidgets('selects days and navigates recorded weeks', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StepsHistoryCard(
              now: DateTime(2026, 12, 22),
              goal: 10000,
              todaySteps: 7840,
              weightKg: 70,
              days: {
                '2026-12-21': 9640,
                '2026-12-20': 6920,
                '2026-12-19': 11420,
                '2026-12-15': 7820,
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('Steps history'), findsOneWidget);
    expect(find.text('9,640'), findsOneWidget);
    expect(find.text('Goal hit'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('steps-day-2026-12-22')));
    await tester.pump();
    expect(find.text('7,840'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pump();
    expect(find.text('7,820'), findsOneWidget);
    await tester.tap(find.byTooltip('Next week'));
    await tester.pump();
    expect(find.text('Last 7 days'), findsOneWidget);
  });

  testWidgets('missing history is not shown as zero', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StepsHistoryCard(
            now: DateTime(2026, 12, 22),
            goal: 10000,
            todaySteps: null,
            days: {},
          ),
        ),
      ),
    );
    expect(find.text('No recorded days'), findsOneWidget);
    expect(find.text('No recorded steps'), findsOneWidget);
    final previous = tester.widget<IconButton>(
      find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Previous week',
      ),
    );
    expect(previous.onPressed, isNull);
  });

  testWidgets('renders translated history at large text sizes', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: StepsHistoryCard(
                  now: DateTime(2026, 12, 22),
                  goal: 10000,
                  todaySteps: 7840,
                  days: const {'2026-12-15': 7820, '2026-12-21': 9640},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('سجل الخطوات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
