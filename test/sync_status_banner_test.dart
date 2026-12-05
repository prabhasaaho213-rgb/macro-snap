import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/services/sync_status_service.dart';
import 'package:macro_snap/widgets/sync_status_banner.dart';

void main() {
  testWidgets('cloud failure shows a recoverable banner and can be dismissed', (
    tester,
  ) async {
    final status = SyncStatusService.instance;
    status.reportSuccess();
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const Scaffold(bottomNavigationBar: SyncStatusBanner()),
      ),
    );
    expect(find.textContaining('Cloud sync paused'), findsNothing);

    status.reportFailure('Meal sync failed');
    await tester.pump();
    expect(find.textContaining('Cloud sync paused'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.byTooltip('Dismiss sync notice'));
    await tester.pump();
    expect(find.textContaining('Cloud sync paused'), findsNothing);
    status.reportSuccess();
  });
}
