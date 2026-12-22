import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/screens/onboarding_screen.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/widgets/snap_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const journal = MethodChannel('macrosnap/setup_journal');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    final records = <String, String>{};
    messenger.setMockMethodCallHandler(journal, (call) async {
      final args = call.arguments as Map;
      final key = args['key'] as String;
      switch (call.method) {
        case 'read':
          return records[key] ?? 'null';
        case 'write':
          records[key] = args['value'] as String;
          return null;
        case 'clearIfUnchanged':
          if (records[key] != args['value']) return false;
          records[key] = 'null';
          return true;
        case 'clear':
          records[key] = 'null';
          return null;
        default:
          throw MissingPluginException();
      }
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(journal, null));

  testWidgets('setup completes while cloud is unreachable', (tester) async {
    const account = 'offline@example.com';
    SharedPreferences.setMockInitialValues({
      AccountPartition.accountIdentifierPreferenceKey: account,
    });
    final fetch = Completer<({bool available, Map<String, dynamic>? data})>();
    DietPlanService.testFetchCloudProfile = ({required account}) =>
        fetch.future;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(pathProvider, (_) async {
      throw MissingPluginException();
    });
    addTearDown(() {
      DietPlanService.testFetchCloudProfile = null;
      if (!fetch.isCompleted) fetch.complete((available: false, data: null));
      messenger.setMockMethodCallHandler(pathProvider, null);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const OnboardingScreen(nextScreen: Scaffold(body: Text('Done'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Alex');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Build my plan'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start tracking'));
    await tester.tap(find.text('Start tracking'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    expect(fetch.isCompleted, isFalse);
    final prefs = await SharedPreferences.getInstance();
    final key = AccountPartition.key(
      'diet_profile',
      AccountPartition.suffix(account),
    );
    expect(jsonDecode(prefs.getString(key)!)['pendingCloud'], isNotEmpty);
    expect(prefs.getBool('onboarding_v2_done'), isTrue);
    fetch.complete((available: false, data: null));
    await tester.pump();
  });

  testWidgets('chosen setup avatar survives skipping', (tester) async {
    SharedPreferences.setMockInitialValues({
      'diet_profile': '{"avatar":"art:sprinter"}',
    });
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(pathProvider, (_) async {
      throw MissingPluginException();
    });
    addTearDown(() => messenger.setMockMethodCallHandler(pathProvider, null));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const OnboardingScreen(nextScreen: Scaffold(body: Text('Done'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('First name or nickname')).dy,
      lessThan(tester.getTopLeft(find.text('Choose your avatar')).dy),
    );
    final choice = find.bySemanticsLabel('Headphones girl avatar');
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(find.text('Headphones girl'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SnapAvatar && widget.avatar == 'art:headphones-girl',
      ),
      findsWidgets,
    );
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(DietPlanService.instance.avatar, 'art:headphones-girl');
    expect(find.text('Done'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('three onboarding steps retain the nickname and allow skipping', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const OnboardingScreen(
          nextScreen: Scaffold(body: Text('Account sign-in')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Alex');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Choose your avatar'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Your body & goal'), findsOneWidget);
    expect(
      find.text('Used to calculate your daily calorie and protein targets.'),
      findsOneWidget,
    );
    expect(find.byType(ListWheelScrollView), findsNothing);
    await tester.tap(find.text('Weight'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byType(ListWheelScrollView), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(ListWheelScrollView), findsNothing);
    await tester.tap(find.text('Build my plan'));
    await tester.pumpAndSettle();
    expect(find.text('Activity & diet'), findsOneWidget);
    expect(find.text('Start tracking'), findsOneWidget);
    await tester.tap(find.text('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Sex for calorie estimates'), findsOneWidget);
    await tester.ensureVisible(find.text('Mostly seated'));
    await tester.tap(find.text('Mostly seated'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Done'));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Mostly seated'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('onboarding_v2_done'), isTrue);
    expect(preferences.getString('name'), 'Alex');
    expect(find.text('Account sign-in'), findsOneWidget);
  });
}
