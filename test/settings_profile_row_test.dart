import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/screens/profile_screen.dart';
import 'package:macro_snap/screens/settings_screen.dart';
import 'package:macro_snap/widgets/snap_avatar.dart';
import 'package:macro_snap/services/meal_store.dart';
import 'package:macro_snap/services/subscription_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Profile moved out of Settings when it was a bottom-nav tab, and back into
/// Settings as a row when Health took that tab (the nav is now home · cam ·
/// habits · health). This file pins two things: Settings offers Profile as a
/// normal row of the settings list, and the screen itself still renders on its
/// own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('macrosnap-test-');
    messenger.setMockMethodCallHandler(pathChannel, (_) async => dir.path);
    addTearDown(() async {
      messenger.setMockMethodCallHandler(pathChannel, null);
      await dir.delete(recursive: true);
    });
    SharedPreferences.setMockInitialValues({
      'phone': 'guest_test',
      'name': 'Ada',
      'email': 'ada@example.com',
    });
    await MealStore.instance.reload();
  });

  Future<void> finishProfileReads(WidgetTester tester) async {
    var done = false;
    unawaited(DietPlanService.instance.load().then((_) => done = true));
    // File I/O completes in real time. Pump the widget zone so its queued
    // profile reads also finish before the next widget test starts.
    for (var attempt = 0; attempt < 100 && !done; attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(done, isTrue);
  }

  testWidgets('Settings has no appearance toggle in the dark-only app', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    expect(find.byTooltip('Switch to dark mode'), findsNothing);
    expect(find.byTooltip('Switch to light mode'), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    await finishProfileReads(tester);
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Profile is a Settings row and App Version stays gone', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.text('App Version'), findsNothing);
    expect(
      find.text('Profile'),
      findsOneWidget,
      reason: 'Health is the fourth tab, so Profile lives here again',
    );
    expect(find.text('Name, details, BMI, badges and account'), findsOneWidget);
    expect(find.text('Upgrade to Pro'), findsOneWidget);
    await finishProfileReads(tester);
  });

  testWidgets('profile screen says when there is nothing saved yet', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(tester.takeException(), isNull);
    expect(
      find.textContaining('No height, weight or goal saved yet'),
      findsOneWidget,
    );
    expect(find.text('Ada'), findsWidgets, reason: 'name comes from prefs');
    expect(find.text('YOUR DETAILS'), findsOneWidget);
    expect(find.text('ACHIEVEMENTS'), findsOneWidget);
    expect(find.text('Add your details'), findsOneWidget);

    // The achievements board sits between the details and the account card,
    // so ACCOUNT may start below the fold — scroll it into view before
    // asserting on it.
    await tester.scrollUntilVisible(
      find.text('ACCOUNT'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('ACCOUNT'), findsOneWidget);
    expect(find.text('Guest (not linked)'), findsOneWidget);
    await finishProfileReads(tester);
  });

  testWidgets('Profile opens once while a subscription check waits', (
    tester,
  ) async {
    final claim = Completer<bool>();
    SubscriptionService.adminCheckOverride = () => claim.future;
    addTearDown(() => SubscriptionService.adminCheckOverride = null);

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    final profileRow = find.text('Profile');
    await tester.tap(profileRow);
    await tester.tap(profileRow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Ada'), findsWidgets);
    expect(claim.isCompleted, isFalse);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(ProfileScreen), findsNothing);
    claim.complete(false);
    await finishProfileReads(tester);
  });

  testWidgets('Settings tolerates an invalid saved subscription date', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('subscribed', true);
    await prefs.setString('subscribed_at', 'bad');
    await SubscriptionService.instance.load();

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Pro membership active'), findsOneWidget);
    await finishProfileReads(tester);
  });

  testWidgets('the account card shows the chosen avatar, not a name letter', (
    tester,
  ) async {
    final saved = await tester.runAsync(
      () => DietPlanService.instance.save(
        DietProfile(
          weightKg: 70,
          heightCm: 175,
          age: 30,
          gender: Gender.male,
          goal: Goal.maintain,
          activity: ActivityLevel.moderate,
          avatar: SnapAvatars.encode('panda'),
        ),
      ),
    );

    expect(saved, isTrue);

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    final avatar = tester.widget<SnapAvatar>(find.byType(SnapAvatar));
    expect(
      avatar.avatar,
      'art:panda',
      reason: 'Settings reads the picture the Profile page saved',
    );
    expect(avatar.size, 52);
    expect(
      find.descendant(of: find.byType(SnapAvatar), matching: find.text('A')),
      findsNothing,
      reason: 'the name-letter tile is gone',
    );
    await finishProfileReads(tester);
  });
}
