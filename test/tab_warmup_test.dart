import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/app_nav.dart';
import 'package:macro_snap/screens/habits_tab.dart';
import 'package:macro_snap/screens/health_dashboard_screen.dart';
import 'package:macro_snap/screens/main_shell.dart';
import 'package:macro_snap/screens/scan_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'idle preparation is incremental and never requests permissions',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      shellTabIndex.value = 0;
      var permissionRequests = 0;
      const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'requestPermissions') permissionRequests++;
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        shellTabIndex.value = 0;
        scanTabVisible.value = false;
        healthTabVisible.value = false;
      });

      await tester.pumpWidget(const MaterialApp(home: MainShell()));
      await tester.pump();
      final touch = await tester.startGesture(const Offset(2, 2));
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(HabitsTab, skipOffstage: false), findsNothing);
      await touch.up();
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();
      expect(find.byType(HabitsTab, skipOffstage: false), findsOneWidget);
      expect(find.byType(HabitsTab), findsNothing);
      expect(
        find.byType(HealthDashboardScreen, skipOffstage: false),
        findsNothing,
      );

      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();
      expect(
        find.byType(HealthDashboardScreen, skipOffstage: false),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 1700));
      await tester.pump();
      expect(find.byType(ScanScreen, skipOffstage: false), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(permissionRequests, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
