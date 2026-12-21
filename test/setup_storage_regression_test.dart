import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/core/local_preference_write.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a preferences initialization failure is reported as a failed save',
    () async {
      SharedPreferences.resetStatic();
      const channel = MethodChannel('plugins.flutter.io/shared_preferences');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(code: 'storage_unavailable');
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        SharedPreferences.setMockInitialValues({});
      });
      expect(await DietPlanService.instance.saveAvatar('art:panda'), isFalse);
    },
  );

  test('a rejected preference write is retried', () async {
    var attempts = 0;
    await writeLocalPreference('test', () async => ++attempts == 2);
    expect(attempts, 2);
  });

  test('a persistent preference failure is reported', () async {
    var attempts = 0;
    await expectLater(
      writeLocalPreference('test', () async {
        attempts++;
        return false;
      }),
      throwsStateError,
    );
    expect(attempts, 2);
  });

  test(
    'offline onboarding saves locally while cloud requests are stalled',
    () async {
      const account = 'offline@example.com';
      final key = AccountPartition.key(
        'diet_profile',
        AccountPartition.suffix(account),
      );
      SharedPreferences.setMockInitialValues({
        AccountPartition.accountIdentifierPreferenceKey: account,
      });
      final fetchStarted = Completer<void>();
      final fetch = Completer<({bool available, Map<String, dynamic>? data})>();
      DietPlanService.testFetchCloudProfile = ({required account}) {
        if (!fetchStarted.isCompleted) fetchStarted.complete();
        return fetch.future;
      };
      addTearDown(() {
        DietPlanService.testFetchCloudProfile = null;
        if (!fetch.isCompleted) fetch.complete((available: false, data: null));
      });
      final profile = DietProfile(
        weightKg: 70,
        heightCm: 180,
        age: 25,
        gender: Gender.male,
        goal: Goal.maintain,
        activity: ActivityLevel.sedentary,
      );
      expect(
        await DietPlanService.instance
            .save(profile)
            .timeout(const Duration(seconds: 4)),
        isTrue,
      );
      await fetchStarted.future.timeout(const Duration(seconds: 4));
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      expect(stored['weightKg'], 70);
      expect(stored['pendingCloud']['heightCm'], 180);
      expect(fetch.isCompleted, isFalse);
      fetch.complete((available: false, data: null));
    },
  );

  test(
    'a stalled legacy path cannot block setup or discard legacy data',
    () async {
      SharedPreferences.setMockInitialValues({});
      final directory = await Directory.systemTemp.createTemp('setup-storage-');
      final path = Completer<String>();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      messenger.setMockMethodCallHandler(channel, (_) => path.future);
      addTearDown(() async {
        if (!path.isCompleted) path.complete(directory.path);
        messenger.setMockMethodCallHandler(channel, null);
        await directory.delete(recursive: true);
      });
      final legacy = File('${directory.path}/diet_profile.json');
      await legacy.writeAsString(
        jsonEncode({'heightCm': 183, 'avatar': 'old'}),
      );

      final service = DietPlanService.instance;
      expect(
        await service
            .saveAvatar('art:panda')
            .timeout(const Duration(seconds: 4)),
        isTrue,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        jsonDecode(prefs.getString('diet_profile')!)['legacyProfilePending'],
        isTrue,
      );

      path.complete(directory.path);
      await service.load(restoreCloud: false);
      expect(service.heightCm, 183);
      expect(service.avatar, 'art:panda');
      expect(await legacy.exists(), isTrue);
    },
  );

  test(
    'a slow cloud upload cannot block or erase a newer local edit',
    () async {
      const account = 'setup@example.com';
      final key = AccountPartition.key(
        'diet_profile',
        AccountPartition.suffix(account),
      );
      SharedPreferences.setMockInitialValues({
        AccountPartition.accountIdentifierPreferenceKey: account,
        key: jsonEncode({
          'weightKg': 70,
          'cloudProfileChecked': true,
          'pendingCloud': {'weightKg': 70},
        }),
      });
      final started = Completer<void>();
      final firstResponse = Completer<bool>();
      var calls = 0;
      DietPlanService.testSyncCloudProfile =
          (fields, {required account}) async {
            if (++calls == 1) {
              started.complete();
              return firstResponse.future;
            }
            return false;
          };
      addTearDown(() => DietPlanService.testSyncCloudProfile = null);
      final service = DietPlanService.instance;
      final upload = service.syncToCloud();
      await started.future;
      expect(
        await service
            .saveMeasurement(weightKg: 80)
            .timeout(const Duration(seconds: 2)),
        isTrue,
      );
      firstResponse.complete(true);
      expect(await upload, isTrue);
      await service.syncToCloud();
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      expect(stored['weightKg'], 80);
      expect(stored['pendingCloud']['weightKg'], 80);
    },
  );
}
