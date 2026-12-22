import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/theme.dart';
import 'package:macro_snap/screens/onboarding_screen.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/services/onboarding_recovery_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/shared_preferences');
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const account = 'setup@example.com';
  final suffix = AccountPartition.suffix(account);
  late Map<String, Object> legacy;
  late Map<String, String> journal;
  late bool rejectWrites;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    SharedPreferences.resetStatic();
    legacy = {'flutter.account_identifier': account};
    journal = {};
    rejectWrites = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getAll' || call.method == 'getAllWithParameters') {
        return Map<String, Object>.from(legacy);
      }
      if (call.method.startsWith('set')) {
        if (rejectWrites) return false;
        final args = call.arguments as Map;
        legacy[args['key'] as String] = args['value'] as Object;
        return true;
      }
      return true;
    });
    messenger.setMockMethodCallHandler(paths, (_) async {
      throw MissingPluginException();
    });
    OnboardingRecoveryStore.testRead = (key) async => journal[key];
    OnboardingRecoveryStore.testWrite = (key, value) async {
      journal[key] = value;
    };
    OnboardingRecoveryStore.testRemove = (key) async {
      journal.remove(key);
    };
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(paths, null);
    OnboardingRecoveryStore.testRead = null;
    OnboardingRecoveryStore.testWrite = null;
    OnboardingRecoveryStore.testRemove = null;
    SharedPreferences.resetStatic();
  });

  testWidgets('Skip completes when legacy name and flag writes are rejected', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const OnboardingScreen(nextScreen: Scaffold(body: Text('Done'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Alex');
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    final record = await OnboardingRecoveryStore.read(suffix);
    expect(record?['name'], 'Alex');
    expect(record?['completed'], isTrue);
  });

  testWidgets('Continue saves the profile to the journal on legacy failure', (
    tester,
  ) async {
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
    final record = await OnboardingRecoveryStore.read(suffix);
    expect(record?['name'], 'Alex');
    expect(record?['profile']['weightKg'], 70);
  });

  test('replay retains the journal until all writes succeed', () async {
    expect(
      await OnboardingRecoveryStore.save(
        suffix: suffix,
        profile: {'weightKg': 82, 'heightCm': 180},
        name: 'Alex',
      ),
      isTrue,
    );
    final prefs = await SharedPreferences.getInstance();
    expect(await OnboardingRecoveryStore.recover(prefs, suffix), isNotNull);
    expect(await OnboardingRecoveryStore.read(suffix), isNotNull);
    expect(
      await OnboardingRecoveryStore.read(
        AccountPartition.suffix('other@example.com'),
      ),
      isNull,
    );

    rejectWrites = false;
    expect(await OnboardingRecoveryStore.recover(prefs, suffix), isNull);
    expect(await OnboardingRecoveryStore.read(suffix), isNull);
    final key = AccountPartition.key('diet_profile', suffix);
    final profile = jsonDecode(legacy['flutter.$key']! as String) as Map;
    expect(profile['weightKg'], 82);
    expect(profile['pendingCloud']['heightCm'], 180);
    expect(legacy['flutter.name'], 'Alex');
    expect(legacy['flutter.onboarding_v2_done'], isTrue);
  });

  test('a newer journal survives an older replay', () async {
    rejectWrites = false;
    final prefs = await SharedPreferences.getInstance();
    await OnboardingRecoveryStore.save(
      suffix: suffix, profile: {'weightKg': 80}, name: 'Alex',
    );
    var reads = 0;
    OnboardingRecoveryStore.testRead = (key) async {
      if (++reads == 2) {
        journal[key] = jsonEncode({
          'profile': {'weightKg': 90}, 'name': 'Alex', 'completed': true,
        });
      }
      return journal[key];
    };
    expect(await OnboardingRecoveryStore.recover(prefs, suffix), isNotNull);
    final saved = await OnboardingRecoveryStore.read(suffix);
    expect((saved!['profile'] as Map)['weightKg'], 90);
  });

  testWidgets('setup stays open when both stores reject the save', (
    tester,
  ) async {
    OnboardingRecoveryStore.testWrite = (_, _) async {
      throw StateError('storage unavailable');
    };
    await tester.pumpWidget(
      MaterialApp(
        theme: MacroSnapTheme.dark,
        home: const OnboardingScreen(nextScreen: Scaffold(body: Text('Done'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsNothing);
    expect(
      find.text('Device storage is unavailable. Check free space and try again.'),
      findsOneWidget,
    );
  });

  for (final skip in [true, false]) {
    testWidgets(
      '${skip ? 'Skip' : 'Start tracking'} navigates before legacy writes finish',
      (tester) async {
        const native = MethodChannel('macrosnap/setup_journal');
        final nativeRecords = <String, String>{};
        final stalledWrite = Completer<bool>();
        final events = <String>[];
        OnboardingRecoveryStore.testRead = null;
        OnboardingRecoveryStore.testWrite = null;
        OnboardingRecoveryStore.testRemove = null;
        messenger.setMockMethodCallHandler(native, (call) async {
          final args = call.arguments as Map;
          final key = args['key'] as String;
          events.add('native:${call.method}');
          switch (call.method) {
            case 'read':
              return nativeRecords[key];
            case 'write':
              nativeRecords[key] = args['value'] as String;
              return null;
            case 'clearIfUnchanged':
              if (nativeRecords[key] != args['value']) return false;
              nativeRecords[key] = 'null';
              return true;
            case 'clear':
              nativeRecords[key] = 'null';
              return null;
            default:
              throw MissingPluginException();
          }
        });
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getAll' ||
              call.method == 'getAllWithParameters') {
            return Map<String, Object>.from(legacy);
          }
          if (call.method.startsWith('set')) {
            events.add('legacy:write');
            return stalledWrite.future;
          }
          return true;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(native, null));
        await tester.pumpWidget(
          MaterialApp(
            theme: MacroSnapTheme.dark,
            home: const OnboardingScreen(
              nextScreen: Scaffold(body: Text('Done')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Alex');
        if (skip) {
          await tester.tap(find.text('Skip'));
        } else {
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Continue'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Build my plan'));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('Start tracking'));
          await tester.tap(find.text('Start tracking'));
        }
        await tester.pumpAndSettle();
        expect(find.text('Done'), findsOneWidget);
        expect(events, contains('native:write'));
        expect(
          events.indexOf('native:write'),
          lessThan(
            !events.contains('legacy:write')
                ? events.length
                : events.indexOf('legacy:write'),
          ),
        );
        expect(jsonDecode(nativeRecords.values.first)['name'], 'Alex');
        stalledWrite.complete(false);
        await tester.pump();
      },
    );
  }
}
