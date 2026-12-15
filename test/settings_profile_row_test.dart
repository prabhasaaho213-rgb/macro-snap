import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/screens/diet_plan_screen.dart';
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
    DietPlanService.testFetchCloudProfile = ({required account}) async =>
        (available: false, data: null);
    addTearDown(() => DietPlanService.testFetchCloudProfile = null);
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

  testWidgets('Settings has a profile card and no App Version row', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.text('App Version'), findsNothing);
    expect(
      find.byTooltip('Open profile'),
      findsOneWidget,
      reason: 'Health is the fourth tab, so Profile lives here again',
    );
    expect(find.text('Upgrade to Pro'), findsOneWidget);
    await finishProfileReads(tester);
  });

  testWidgets('Profile matches the Stitch section order with empty metrics', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 884);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await finishProfileReads(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('ada@example.com'), findsOneWidget);
    expect(find.byTooltip('Go back'), findsOneWidget);
    expect(find.byTooltip('Edit profile'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('Body metrics'), findsOneWidget);

    final weight = tester.getTopLeft(find.text('Weight'));
    final height = tester.getTopLeft(find.text('Height'));
    final age = tester.getTopLeft(find.text('Age'));
    final bmi = tester.getTopLeft(find.text('BMI'));
    expect(weight.dy, height.dy);
    expect(age.dy, bmi.dy);
    expect(weight.dx, age.dx);
    expect(height.dx, bmi.dx);
    expect(weight.dy, lessThan(age.dy));
    expect(weight.dx, lessThan(height.dx));

    final trophies = ['7d Streak', 'Macros', '10k Steps', '30d Club'];
    final trophyTops = [
      for (final label in trophies) tester.getTopLeft(find.text(label)).dy,
    ];
    expect(trophyTops.toSet(), hasLength(1));
    expect(
      tester.getTopLeft(find.text('Trophies')).dy,
      lessThan(tester.getTopLeft(find.text('Plan & metrics')).dy),
    );

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<DietPlanScreen>(find.byType(DietPlanScreen))
          .editDetailsOnly,
      isTrue,
    );
    await finishProfileReads(tester);
  });

  testWidgets('Profile uses saved metrics and fits at 2x on 320dp', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(
      () => DietPlanService.instance.save(
        DietProfile(
          weightKg: 72.4,
          heightCm: 176,
          age: 25,
          gender: Gender.male,
          goal: Goal.maintain,
          activity: ActivityLevel.moderate,
        ),
      ),
    );
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await finishProfileReads(tester);
    expect(find.text('72.4 kg'), findsOneWidget);
    expect(find.text('176 cm'), findsOneWidget);
    expect(find.text('25 yrs'), findsOneWidget);
    expect(find.text('23.4'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('MacroSnap Pro'), 180);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile opens once while a subscription check waits', (
    tester,
  ) async {
    final claim = Completer<bool>();
    SubscriptionService.adminCheckOverride = () => claim.future;
    addTearDown(() => SubscriptionService.adminCheckOverride = null);

    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    final profileCard = find.byTooltip('Open profile');
    await tester.tap(profileCard);
    await tester.tap(profileCard, warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Ada'), findsWidgets);
    expect(claim.isCompleted, isFalse);

    await tester.tap(find.byTooltip('Go back'));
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
    expect(find.text('Manage subscription'), findsOneWidget);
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
    expect(avatar.size, 48);
    expect(
      find.descendant(of: find.byType(SnapAvatar), matching: find.text('A')),
      findsNothing,
      reason: 'the name-letter tile is gone',
    );
    await finishProfileReads(tester);
  });
}
