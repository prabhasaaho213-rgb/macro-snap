import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:macro_snap/core/app_nav.dart';
import 'package:macro_snap/screens/habits_tab.dart';
import 'package:macro_snap/screens/main_shell.dart';
import 'package:macro_snap/ui/stitch/home_dashboard.dart';
import 'package:macro_snap/ui/stitch/stitch_widgets.dart';
import 'package:macro_snap/screens/health_dashboard_screen.dart';
import 'package:macro_snap/screens/scan_screen.dart';
import 'package:macro_snap/services/habit_store.dart';
import 'package:macro_snap/services/subscription_service.dart';

/// Pumps MainShell and settles the initial async work (subscription check,
/// RateUs launch counter, StitchHomeDashboard _load, entrance animations).
Future<void> pumpShell(WidgetTester tester) async {
  await tester.pumpWidget(const MaterialApp(home: MainShell()));
  await tester.pump(); // post-frame callbacks (subscription offer check)
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Flushes AnimatedEntrance `Future.delayed` timers so a test can end without
/// "A Timer is still pending" failures. StreakFlame repeats forever, so we
/// must use fixed pumps — never pumpAndSettle once the Habits tab is mounted.
Future<void> flushEntranceTimers(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 2));
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const permissionChannel = MethodChannel(
    'flutter.baseflow.com/permissions/methods',
  );
  const cameraChannel = MethodChannel('plugins.flutter.io/camera');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HabitStore.instance.habits.clear();
    // The shell reads the shared tab index at startup — reset it so a prior
    // test that switched tabs can't leak into this one.
    shellTabIndex.value = 0;

    // ScanScreen (tab 1) requests the camera permission in initState OUTSIDE
    // its try/catch, so an unmocked channel would throw an unhandled async
    // error and fail the test. Grant the permission and return no cameras so
    // the screen lands in its safe "Camera unavailable" state.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
          if (call.method == 'requestPermissions') {
            final args = (call.arguments as List).cast<int>();
            return <int, int>{for (final a in args) a: 1}; // granted
          }
          if (call.method == 'checkPermissionStatus') return 1; // granted
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(cameraChannel, (call) async {
          if (call.method == 'availableCameras') return <dynamic>[];
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(cameraChannel, null);
    shellTabIndex.value = 0;
  });

  testWidgets('a guest cannot open the fifth tab by index', (tester) async {
    await pumpShell(tester);
    openShellTab(4);
    await tester.pump();
    expect(find.byType(StitchHomeDashboard), findsOneWidget);
    expect(find.bySemanticsLabel('Admin'), findsNothing);
  });

  testWidgets('Home Snap opens Scan again after returning with bottom nav', (
    tester,
  ) async {
    var cameraRequests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
          if (call.method == 'requestPermissions') {
            final args = (call.arguments as List).cast<int>();
            if (args.contains(1)) cameraRequests++;
            return <int, int>{for (final a in args) a: 1};
          }
          return 1;
        });
    await pumpShell(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Snap'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Scanning requires Pro'), findsOneWidget);
      expect(find.text('View Pro plans'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(StitchBottomNav),
          matching: find.text('Home'),
        ),
      );
      await tester.pump();
      expect(shellTabIndex.value, 0);
    }
    expect(cameraRequests, 0);
    await flushEntranceTimers(tester);
  });

  testWidgets('the launch permission stays dismissed when Home reopens', (
    tester,
  ) async {
    var requests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
          if (call.method == 'checkPermissionStatus') return 0;
          if (call.method == 'requestPermissions') {
            requests++;
            final args = (call.arguments as List).cast<int>();
            return <int, int>{for (final permission in args) permission: 0};
          }
          return null;
        });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await pumpShell(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(requests, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpShell(tester);
    await tester.pump(const Duration(milliseconds: 400));
    expect(requests, 1);
  });

  testWidgets('every navigation label stays whole and tappable at 2x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpShell(tester);

    final nav = find.byType(StitchBottomNav);
    expect(nav, findsOneWidget);
    for (final name in ['Home', 'Scan', 'Habits', 'Health']) {
      expect(
        find.descendant(of: nav, matching: find.text(name)),
        findsOneWidget,
        reason: 'every destination keeps its label at 2x text',
      );
    }

    await tester.tap(find.descendant(of: nav, matching: find.text('Scan')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(StitchBottomNav),
        matching: find.text('Home'),
      ),
      findsOneWidget,
      reason: 'a label that wrapped away would read as a missing tab',
    );

    await flushEntranceTimers(tester);
    expect(tester.takeException(), isNull);
  });

  // ─── SWIPE-TO-SWITCH-TABS GESTURE ──────────────────────────
  //
  // NOTE: these tests fling at the center of MainShell. That is only safe
  // because setUp clears all habits — if habits are ever seeded here, the
  // mission cards' Dismissibles would claim the horizontal drag (completing/
  // resetting a habit instead of switching tabs). Keep habits empty in this
  // file, or fling from a fixed offset away from mission cards.

  testWidgets('swipe left moves Home → Scan → Habits', (tester) async {
    await pumpShell(tester);

    expect(
      find.byType(StitchHomeDashboard),
      findsOneWidget,
      reason: 'shell must start on the Home tab',
    );

    // Swipe left (negative velocity) → next tab (Scan).
    await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
    await tester.pump();
    await tester.pump(
      const Duration(milliseconds: 450),
    ); // AnimatedSwitcher 400ms
    expect(
      find.byType(ScanScreen),
      findsOneWidget,
      reason: 'swipe left on Home must open the Scan tab',
    );
    expect(
      find.byType(StitchHomeDashboard),
      findsNothing,
      reason: 'Home must be removed after the transition completes',
    );

    // Swipe left again → Habits.
    await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(
      find.byType(HabitsTab),
      findsOneWidget,
      reason: 'swipe left on Scan must open the Habits tab',
    );
    expect(find.byType(ScanScreen), findsNothing);

    await flushEntranceTimers(tester);
  });

  testWidgets('swipe right moves Habits → Scan → Home', (tester) async {
    await pumpShell(tester);

    // Go to the Habits tab first (two left swipes).
    await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(HabitsTab), findsOneWidget);

    // Swipe right (positive velocity) → previous tab (Scan).
    await tester.fling(find.byType(MainShell), const Offset(300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(
      find.byType(ScanScreen),
      findsOneWidget,
      reason: 'swipe right on Habits must open the Scan tab',
    );
    expect(find.byType(HabitsTab), findsNothing);

    // Swipe right again → Home.
    await tester.fling(find.byType(MainShell), const Offset(300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(
      find.byType(StitchHomeDashboard),
      findsOneWidget,
      reason: 'swipe right on Scan must open the Home tab',
    );

    await flushEntranceTimers(tester);
  });

  testWidgets('slow drag (below 300 px/s velocity) does NOT switch tabs', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(find.byType(StitchHomeDashboard), findsOneWidget);

    // 300px over 2s → 150 px/s < the 300 px/s threshold.
    await tester.timedDrag(
      find.byType(MainShell),
      const Offset(-300, 0),
      const Duration(seconds: 2),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(
      find.byType(StitchHomeDashboard),
      findsOneWidget,
      reason: 'a slow drag under the velocity threshold must not switch tabs',
    );
    expect(find.byType(ScanScreen), findsNothing);

    await flushEntranceTimers(tester);
  });

  testWidgets('swipe left walks to the last tab (Profile) and stops there', (
    tester,
  ) async {
    await pumpShell(tester);

    // Three left swipes: Home → Scan → Habits → Profile. Profile owns the
    // last slot now that it is a tab of its own rather than a Settings row.
    for (var i = 0; i < 3; i++) {
      await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }
    expect(find.byType(HealthDashboardScreen), findsOneWidget);
    expect(find.byType(ScanScreen), findsNothing);

    // Already at the last tab — swiping further left must be a no-op.
    await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(
      find.byType(HealthDashboardScreen),
      findsOneWidget,
      reason: 'swiping left past the last tab must stay on the Profile tab',
    );

    await flushEntranceTimers(tester);
  });

  // ─── TAB KEEP-ALIVE (no black re-init on every switch) ────

  testWidgets(
    'switching tabs keeps each tab mounted instead of rebuilding it',
    (tester) async {
      // Camera initialization is restricted to Pro accounts.
      SharedPreferences.setMockInitialValues({'subscribed': true});
      await SubscriptionService.instance.load(resolveAdmin: false);
      addTearDown(() async {
        SharedPreferences.setMockInitialValues({});
        await SubscriptionService.instance.load(resolveAdmin: false);
      });
      var cameraLookups = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(cameraChannel, (call) async {
            if (call.method == 'availableCameras') {
              cameraLookups++;
              return <dynamic>[];
            }
            return null;
          });

      await pumpShell(tester);
      final homeState = tester.state(find.byType(StitchHomeDashboard));

      // Home → Scan.
      await tester.fling(find.byType(MainShell), const Offset(-300, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(ScanScreen), findsOneWidget);
      expect(
        find.byType(StitchHomeDashboard, skipOffstage: false),
        findsOneWidget,
        reason: 'Home must stay mounted (offstage) while Scan is on screen',
      );
      expect(
        cameraLookups,
        1,
        reason: 'the Scan tab opens the camera once, on first visit',
      );

      // Scan → Home.
      await tester.fling(find.byType(MainShell), const Offset(300, 0), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(
        tester.state(find.byType(StitchHomeDashboard)),
        same(homeState),
        reason:
            'returning must reuse the original State — rebuilding it '
            'replays every entrance animation from zero, which is what '
            'looked like a black screen on each switch',
      );
      expect(
        find.byType(ScanScreen, skipOffstage: false),
        findsOneWidget,
        reason: 'the Scan tab stays mounted so the camera is never re-opened',
      );
      expect(cameraLookups, 1);

      await flushEntranceTimers(tester);
    },
  );

  // ─── NOTIFICATION TAP → HABITS TAB (via shellTabIndex) ────

  testWidgets('openShellTab(2) switches the shell to the Habits tab', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(find.byType(StitchHomeDashboard), findsOneWidget);

    // This is exactly what a plain tap on a habit reminder notification does
    // (NotificationService calls openShellTab(2)).
    openShellTab(2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(
      shellTabIndex.value,
      2,
      reason: 'openShellTab must update the shared tab index',
    );
    expect(
      find.byType(HabitsTab),
      findsOneWidget,
      reason: 'the shell must listen to shellTabIndex and switch to Habits',
    );

    await flushEntranceTimers(tester);
  });
}
