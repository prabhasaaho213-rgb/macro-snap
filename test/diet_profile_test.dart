import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/models/diet_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'local profile reads and edits can finish during cloud restore',
    () async {
      final dir = await Directory.systemTemp.createTemp('macrosnap-restore-');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        DietPlanService.testFetchCloudProfile = null;
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      SharedPreferences.setMockInitialValues({'phone': 'slow@example.com'});
      final response =
          Completer<({bool available, Map<String, dynamic>? data})>();
      final requested = Completer<void>();
      var requests = 0;
      DietPlanService.testFetchCloudProfile = ({required account}) {
        if (++requests == 1) requested.complete();
        return response.future;
      };

      final plan = DietPlanService.instance;
      await plan.load(restoreCloud: false);
      expect(requests, 0);
      final restore = plan.load();
      await requested.future;
      final anotherLoad = plan.load();
      await plan.load(restoreCloud: false).timeout(const Duration(seconds: 2));
      expect(
        await plan
            .saveMeasurement(heightCm: 183)
            .timeout(const Duration(seconds: 2)),
        isTrue,
      );
      expect(plan.heightCm, 183);
      response.complete((
        available: true,
        data: {'heightCm': 170, 'weightKg': 75, 'avatar': 'art:panda'},
      ));
      await Future.wait([restore, anotherLoad]);
      expect(requests, 1);
      expect(plan.heightCm, 183);
      expect(plan.weightKg, 75);
      expect(plan.avatar, 'art:panda');
      await plan.syncToCloud();
    },
  );

  test('a local BMI edit cannot suppress a failed account restore', () async {
    final directory = await Directory.systemTemp.createTemp('profile-retry-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() async {
      DietPlanService.testFetchCloudProfile = null;
      messenger.setMockMethodCallHandler(channel, null);
      await directory.delete(recursive: true);
    });
    SharedPreferences.setMockInitialValues({'phone': 'retry@example.com'});
    var online = false;
    var attempts = 0;
    DietPlanService.testFetchCloudProfile = ({required account}) async {
      expect(account, 'retry@example.com');
      attempts++;
      return (
        available: online,
        data: online
            ? {
                'heightCm': 170,
                'weightKg': 75,
                'age': 32,
                'avatar': 'art:panda',
              }
            : null,
      );
    };
    final plan = DietPlanService.instance;
    await plan.load(preferCloud: true);
    expect(await plan.saveMeasurement(heightCm: 183), isTrue);
    await plan.load();
    expect(plan.heightCm, 183);
    expect(plan.profile, isNull);

    online = true;
    await plan.load();
    expect(plan.avatar, 'art:panda');
    expect(plan.profile?.age, 32);
    expect(plan.profile?.weightKg, 75);
    expect(plan.profile?.heightCm, 183);
    final attemptsAfterRestore = attempts;
    await plan.load();
    expect(attempts, attemptsAfterRestore);
    // Flush the upload attempt before the temporary account directory is removed.
    await plan.syncToCloud();
  });

  test(
    'restores BMI measurements and the chosen avatar without a plan',
    () async {
      final dir = await Directory.systemTemp.createTemp('macrosnap-profile-');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      SharedPreferences.setMockInitialValues({'phone': 'first@example.com'});
      final prefs = await SharedPreferences.getInstance();
      final plan = DietPlanService.instance;
      expect(await plan.saveMeasurement(heightCm: 183), isTrue);
      expect(await plan.saveMeasurement(weightKg: 82), isTrue);
      expect(await plan.saveAvatar('art:panda'), isTrue);

      await prefs.setString('phone', 'second@example.com');
      await plan.load();
      expect(plan.avatar, isNull);
      expect(plan.heightCm, isNull);
      expect(plan.weightKg, isNull);

      await prefs.setString('phone', 'first@example.com');
      await plan.load();
      expect(plan.profile, isNull);
      expect(plan.heightCm, 183);
      expect(plan.weightKg, 82);
      expect(plan.avatar, 'art:panda');
    },
  );

  test('falls back to safe defaults for invalid persisted enum values', () {
    final profile = DietProfile.fromJson({
      'weightKg': 70,
      'heightCm': 175,
      'age': 28,
      'gender': 'unknown',
      'goal': 'unknown',
      'activity': 'unknown',
      'avatar': '😎',
    });

    expect(profile.gender, Gender.male);
    // Neutral default: a missing goal must never silently become a deficit.
    expect(profile.goal, Goal.maintain);
    expect(profile.activity, ActivityLevel.sedentary);
    // A profile saved before the food preference existed is vegetarian - the
    // plan those users were already being shown.
    expect(profile.diet, DietPreference.vegetarian);
  });

  test('an unknown food preference falls back to vegetarian', () {
    final profile = DietProfile.fromJson({'diet': 'pescatarian'});
    expect(profile.diet, DietPreference.vegetarian);
  });

  test('the food preference survives a save/load round trip', () {
    final original = DietProfile(
      weightKg: 80,
      heightCm: 180,
      age: 30,
      gender: Gender.male,
      goal: Goal.gainMuscle,
      activity: ActivityLevel.active,
      diet: DietPreference.nonVegetarian,
    );

    final restored = DietProfile.fromJson(original.toJson());

    expect(restored.diet, DietPreference.nonVegetarian);
    expect(original.toJson()['diet'], 'nonVegetarian');
  });

  test('vegan preference survives a save/load round trip', () {
    final profile = DietProfile(
      weightKg: 72,
      heightCm: 176,
      age: 25,
      gender: Gender.male,
      goal: Goal.maintain,
      activity: ActivityLevel.moderate,
      diet: DietPreference.vegan,
    );

    expect(DietProfile.fromJson(profile.toJson()).diet, DietPreference.vegan);
    expect(DietPlanService.dietLabel(DietPreference.vegan), 'Vegan');
  });

  group('protein target', () {
    DietProfile profile(double kg, Goal goal) => DietProfile(
      weightKg: kg,
      heightCm: 175,
      age: 30,
      gender: Gender.male,
      goal: goal,
      activity: ActivityLevel.moderate,
    );

    test('scales per kg, by goal', () {
      expect(profile(70, Goal.loseWeight).targetProtein, 70 * 1.8);
      expect(profile(70, Goal.maintain).targetProtein, 70 * 1.6);
      expect(profile(70, Goal.gainMuscle).targetProtein, 70 * 2.2);
    });

    test('is capped, however heavy the user is', () {
      // 2.2 g/kg on 110 kg used to be 242 g a day.
      expect(
        profile(110, Goal.gainMuscle).targetProtein,
        DietProfile.maxProteinGrams,
      );
      expect(profile(150, Goal.loseWeight).targetProtein, 180);
    });

    test('carbs never go negative under the cap', () {
      // A heavy, sedentary, female profile on the loss floor: the cap has to
      // leave something for carbohydrate.
      final p = DietProfile(
        weightKg: 150,
        heightCm: 150,
        age: 60,
        gender: Gender.female,
        goal: Goal.loseWeight,
        activity: ActivityLevel.sedentary,
      );
      expect(p.targetCarbs, greaterThan(0));
    });
  });
}
