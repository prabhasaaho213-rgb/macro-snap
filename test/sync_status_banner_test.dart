import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/screens/main_shell.dart';
import 'package:macro_snap/services/sync_status_service.dart';
import 'package:macro_snap/ui/stitch/stitch_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('backup failures stay off the app shell', (tester) async {
    final status = SyncStatusService.instance;
    SharedPreferences.setMockInitialValues({});
    status.reportFailure('Meal restore failed');
    addTearDown(status.reportSuccess);

    await tester.pumpWidget(
      MaterialApp(theme: MacroSnapTheme.dark, home: const MainShell()),
    );
    final navigation = find.byType(StitchBottomNav);
    expect(navigation, findsOneWidget);
    expect(find.textContaining('Cloud sync paused'), findsNothing);
    final navigationPosition = tester.getTopLeft(navigation);

    status.reportFailure('Meal sync failed');
    await tester.pump();
    expect(status.backendUnreachable, isTrue);
    expect(find.textContaining('Cloud sync paused'), findsNothing);
    expect(find.byTooltip('Dismiss sync notice'), findsNothing);
    expect(tester.getTopLeft(navigation), navigationPosition);
  });
}
