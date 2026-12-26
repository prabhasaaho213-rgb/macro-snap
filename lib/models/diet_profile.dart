import 'dart:async';

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import '../core/local_preference_write.dart';
import '../services/account_partition.dart';
import '../services/onboarding_recovery_store.dart';
import 'bmi.dart';
import '../services/meal_sync_service.dart';
import '../services/crash_reporting.dart';

enum Goal { loseWeight, maintain, gainMuscle }

enum ActivityLevel { sedentary, light, moderate, active, veryActive }

enum Gender { male, female }

/// Food preference for the suggested meal plan. Vegetarian is the default, so
/// a profile saved before this option existed keeps the plan it already had.
enum DietPreference { vegetarian, nonVegetarian, vegan }

class DietProfile {
  /// Absolute daily-intake floors. A "deficit" that lands below these stops
  /// being a diet: below roughly 1200 kcal (women) / 1500 kcal (men) it is very
  /// hard to meet basic nutrient needs without medical supervision. A 45 kg,
  /// 150 cm, 25-year-old woman on a plain TDEE − 500 deficit used to be given
  /// 822 kcal a day; the target is now floored at the larger of BMR and these.
  static const int safeMinimumCaloriesFemale = 1200;
  static const int safeMinimumCaloriesMale = 1500;

  /// Below this the "weight loss" goal is a health risk, not a plan.
  ///
  /// Taken from the BMI scale itself ([BmiCategory.normal] starts here) so the
  /// gate can never drift from the band the BMI screen prints.
  static double get underweightBmi => BmiCategory.normal.min;

  /// Grams of protein per kg of body weight, by goal.
  ///
  /// A deficit sits at the high end of the 1.6–2.0 g/kg range because protein
  /// is what keeps lean mass while calories are down; maintenance takes the
  /// RDA-plus floor for adults who train; a surplus takes the top of the
  /// evidence range.
  static const double proteinPerKgLoss = 1.8;
  static const double proteinPerKgMaintain = 1.6;
  static const double proteinPerKgGain = 2.2;

  /// Absolute ceiling for the daily target.
  ///
  /// Scaling grams by body weight alone gave a 110 kg user 242 g of protein a
  /// day — a number nobody needs, that no plan can make appetising, and that
  /// pushed carbohydrate out of the remaining calories. Above ~2 g/kg the
  /// extra grams stop buying anything.
  static const double maxProteinGrams = 180;

  final double weightKg;
  final double heightCm;
  final int age;
  final Gender gender;
  final Goal goal;
  final ActivityLevel activity;
  final DietPreference diet;
  final String avatar;

  DietProfile({
    required this.weightKg,
    required this.heightCm,
    required this.age,
    required this.gender,
    required this.goal,
    required this.activity,
    this.diet = DietPreference.vegetarian,
    this.avatar = '😎',
  });

  double get bmr {
    if (gender == Gender.male) {
      return 10 * weightKg + 6.25 * heightCm - 5 * age + 5;
    } else {
      return 10 * weightKg + 6.25 * heightCm - 5 * age - 161;
    }
  }

  double get tdee {
    final multipliers = {
      ActivityLevel.sedentary: 1.2,
      ActivityLevel.light: 1.375,
      ActivityLevel.moderate: 1.55,
      ActivityLevel.active: 1.725,
      ActivityLevel.veryActive: 1.9,
    };
    return bmr * (multipliers[activity] ?? 1.2);
  }

  /// Body-mass index for this profile, or null when the numbers are unusable.
  double? get bmi {
    if (weightKg <= 0 || heightCm <= 0) return null;
    final metres = heightCm / 100;
    final value = weightKg / (metres * metres);
    return value.isFinite ? value : null;
  }

  bool get isUnderweight {
    // Compare the number the UI shows (one decimal) rather than the raw value:
    // 18.47 prints as "18.5", and calling that underweight produced copy that
    // read "Your BMI is 18.5, below the healthy range (18.5–24.9)".
    final value = bmi;
    return value != null && BmiCalculator.isUnderweight(value);
  }

  int get safeMinimumCalories => gender == Gender.male
      ? safeMinimumCaloriesMale
      : safeMinimumCaloriesFemale;

  int get targetCalories {
    final raw = switch (goal) {
      Goal.loseWeight => (tdee - 500).round(),
      Goal.maintain => tdee.round(),
      Goal.gainMuscle => (tdee + 300).round(),
    };
    // The safety floor exists for DEFICITS: never prescribe below BMR or the
    // sex-specific safe minimum, whichever is higher.
    //
    // It is deliberately not applied to maintain/gain. For a small sedentary
    // user whose TDEE is under 1,500, the floor used to RAISE a maintain target
    // above maintenance — "Maintain" handing out a surplus is a worse error
    // than a low-but-truthful maintenance figure, and gain already adds its
    // own surplus on top.
    if (goal != Goal.loseWeight) return raw;
    final floor = math.max(bmr.round(), safeMinimumCalories);
    return raw < floor ? floor : raw;
  }

  /// Protein per kg for this goal, before the ceiling is applied.
  double get proteinPerKg => switch (goal) {
    Goal.loseWeight => proteinPerKgLoss,
    Goal.maintain => proteinPerKgMaintain,
    Goal.gainMuscle => proteinPerKgGain,
  };

  double get targetProtein =>
      math.min(weightKg * proteinPerKg, maxProteinGrams);

  double get targetFats => (targetCalories * 0.25 / 9);

  /// Whatever the protein and fat targets leave, never a negative number.
  ///
  /// The protein ceiling makes this real: without it a very heavy user on a
  /// small calorie budget could see a negative carbohydrate target.
  double get targetCarbs => math.max(
    0,
    (targetCalories - (targetProtein * 4) - (targetFats * 9)) / 4,
  );

  Map<String, dynamic> toJson() => {
    'weightKg': weightKg,
    'heightCm': heightCm,
    'age': age,
    'gender': gender.name,
    'goal': goal.name,
    'activity': activity.name,
    'diet': diet.name,
    'avatar': avatar,
  };

  factory DietProfile.fromJson(Map<String, dynamic> json) {
    final genderName = json['gender'] as String?;
    final goalName = json['goal'] as String?;
    final activityName = json['activity'] as String?;

    return DietProfile(
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 70,
      heightCm: (json['heightCm'] as num?)?.toDouble() ?? 170,
      age: (json['age'] as num?)?.toInt() ?? 28,
      gender: Gender.values.firstWhere(
        (g) => g.name == genderName,
        orElse: () => Gender.male,
      ),
      goal: Goal.values.firstWhere(
        (g) => g.name == goalName,
        // A profile with no saved goal must never inherit "weight loss" by
        // accident — maintain is the neutral default.
        orElse: () => Goal.maintain,
      ),
      activity: ActivityLevel.values.firstWhere(
        (a) => a.name == activityName,
        orElse: () => ActivityLevel.sedentary,
      ),
      // Missing on profiles saved before the option existed - orElse keeps
      // them on the vegetarian plan they were already being shown.
      diet: DietPreference.values.firstWhere(
        (d) => d.name == json['diet'],
        orElse: () => DietPreference.vegetarian,
      ),
      avatar: json['avatar'] as String? ?? '😎',
    );
  }
}

class DietPlanService extends ChangeNotifier {
  static final DietPlanService _instance = DietPlanService._();
  static DietPlanService get instance => _instance;
  DietPlanService._();

  @visibleForTesting
  static Future<({bool available, Map<String, dynamic>? data})> Function({
    required String account,
  })?
  testFetchCloudProfile;

  @visibleForTesting
  static Future<bool> Function(
    Map<String, dynamic> fields, {
    required String account,
  })?
  testSyncCloudProfile;

  Map<String, dynamic> _data = {};
  DietProfile? _profile;
  DietProfile? get profile => _profile;
  double? get weightKg => (_data['weightKg'] as num?)?.toDouble();
  double? get heightCm => (_data['heightCm'] as num?)?.toDouble();
  String? get avatar => _data['avatar'] as String?;
  double? get bmi {
    final weight = weightKg;
    final height = heightCm;
    if (weight == null || height == null) return null;
    return BmiCalculator.value(weightKg: weight, heightCm: height);
  }

  static const _profileKeys = {
    'weightKg',
    'heightCm',
    'age',
    'gender',
    'goal',
    'activity',
    'diet',
    'avatar',
    'aiMealPlan',
    'aiMealPlanProfileSignature',
  };

  static Map<String, dynamic> _profileData(Map<String, dynamic>? json) => {
    if (json != null)
      for (final key in _profileKeys)
        if (switch (key) {
          'weightKg' || 'heightCm' || 'age' => json[key] is num,
          'aiMealPlan' => json[key] is Map,
          _ => json[key] is String,
        })
          key: json[key],
  };

  static Map<String, int> _fieldTimes(Object? raw) => {
    if (raw is Map)
      for (final entry in raw.entries)
        if (entry.key is String && entry.value is num)
          entry.key as String: (entry.value as num).toInt(),
  };

  /// Returns the last generated plan only when it was made for this exact
  /// profile. Old plans remain harmlessly stored after a profile edit but are
  /// never shown for a different goal, diet, or set of body measurements.
  Map<String, dynamic>? aiMealPlanFor(DietProfile profile) {
    if (_data['aiMealPlanProfileSignature'] != _profileSignature(profile)) {
      return null;
    }
    final plan = _data['aiMealPlan'];
    if (plan is! Map || !plan.keys.every((key) => key is String)) return null;
    return Map<String, dynamic>.from(plan);
  }

  /// Saves a generated plan into the same account-scoped local/cloud profile
  /// record as the user's targets. This keeps reopening Diet Plan from
  /// spending another AI request while preventing one account's plan from
  /// appearing for another account on a shared device.
  Future<bool> saveAiMealPlan(
    Map<String, dynamic> plan, {
    required DietProfile profile,
  }) async {
    if (plan.isEmpty) return false;
    try {
      // Diet plans are small JSON responses. Reject pathological data before
      // placing it in SharedPreferences or the Firestore profile document.
      if (jsonEncode(plan).length > 200000) return false;
      return await _saveFields({
        'aiMealPlan': Map<String, dynamic>.from(plan),
        'aiMealPlanProfileSignature': _profileSignature(profile),
      });
    } catch (e, st) {
      logError('DietPlanService.saveAiMealPlan', e, st);
      return false;
    }
  }

  static String _profileSignature(DietProfile profile) => jsonEncode([
    profile.weightKg,
    profile.heightCm,
    profile.age,
    profile.gender.name,
    profile.goal.name,
    profile.activity.name,
    profile.diet.name,
  ]);

  void _apply(Map<String, dynamic> data) {
    final changed = !mapEquals(_data, data);
    _data = data;
    // BMI and avatar edits can exist before the user creates a diet plan.
    _profile = data['age'] is num ? DietProfile.fromJson(data) : null;
    if (changed) notifyListeners();
  }

  /// Reflect a durably journaled setup immediately, even if legacy preferences
  /// are still unavailable. Recovery replays it on the next local load.
  void applyRecoveredSetup(String suffix, Map<String, dynamic> fields) {
    final previous = _loadedSuffix == suffix ? _data : <String, dynamic>{};
    _loadedSuffix = suffix;
    _apply({...previous, ..._profileData(fields)});
  }

  Future<void>? _operations;
  Future<void>? _cloudOperations;
  String? _loadedSuffix;
  final Map<String, Future<void>> _restores = {};
  final Set<String> _deferredLegacyReads = {};
  static const _legacyReadTimeout = Duration(seconds: 1);

  // Legacy cleanup is optional once the new account-scoped copy is durable.
  // A stalled platform preference call must never hold the profile write lock.
  Future<void> _removeLegacyPreference(
    SharedPreferences prefs,
    String key,
  ) async {
    try {
      await prefs.remove(key).timeout(_legacyReadTimeout);
    } catch (e, st) {
      logError('DietPlanService.removeLegacyPreference', e, st);
    }
  }

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final previous = _operations;
    final result = previous == null
        ? Future<T>.sync(operation)
        : previous.then((_) => operation());
    final tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _operations = tail;
    unawaited(
      tail.then((_) {
        if (identical(_operations, tail)) _operations = null;
      }),
    );
    return result;
  }

  Future<File> _file(String suffix) async {
    final dir = await getApplicationDocumentsDirectory();
    return File(
      '${dir.path}/${AccountPartition.key('diet_profile', suffix)}.json',
    );
  }

  Future<void> _removeFileIfPresent(String suffix) async {
    try {
      final file = await _file(suffix).timeout(_legacyReadTimeout);
      if (await file.exists().timeout(_legacyReadTimeout)) {
        await file.delete().timeout(_legacyReadTimeout);
      }
    } catch (e, st) {
      logError('DietPlanService.removeLegacyFile', e, st);
    }
  }

  Future<Map<String, dynamic>> _read(
    SharedPreferences prefs,
    String suffix,
  ) async {
    final key = AccountPartition.key('diet_profile', suffix);
    Map<String, dynamic>? current;
    try {
      final cached = prefs.getString(key);
      if (cached != null) {
        final decoded = jsonDecode(cached);
        if (decoded is Map<String, dynamic> && decoded.isNotEmpty) {
          current = decoded;
          if (decoded['legacyProfilePending'] != true) {
            _deferredLegacyReads.remove(suffix);
            return decoded;
          }
        }
      }
    } catch (e, st) {
      logError('DietPlanService.preferencesRead', e, st);
    }

    // Legacy path-provider calls can stall on Android. Never let them block
    // a new profile save indefinitely. Keep the old file and retry migration
    // when it becomes available; newer local edits take precedence.
    try {
      final legacy = await (() async {
        final file = await _file(suffix);
        if (!await file.exists()) return <String, dynamic>{};
        final decoded = jsonDecode(await file.readAsString());
        return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
      })().timeout(_legacyReadTimeout);
      _deferredLegacyReads.remove(suffix);
      if (legacy.isEmpty) {
        final result = {...?current}..remove('legacyProfilePending');
        return result;
      }
      final decoded = {...legacy, ...?current}..remove('legacyProfilePending');
      try {
        await writeLocalPreference(
          'migrated diet profile',
          () => prefs.setString(key, jsonEncode(decoded)),
        );
      } catch (e, st) {
        logError('DietPlanService.preferencesMigration', e, st);
        _deferredLegacyReads.add(suffix);
      }
      return decoded;
    } catch (e, st) {
      logError('DietPlanService.fileRead', e, st);
      _deferredLegacyReads.add(suffix);
      return current ?? {};
    }
  }

  Future<void> _cache(
    SharedPreferences prefs,
    String suffix,
    Map<String, dynamic> data,
    Map<String, dynamic> pending, {
    required bool cloudChecked,
    Map<String, int>? fieldTimes,
  }) async {
    final key = AccountPartition.key('diet_profile', suffix);
    Map<String, int> existingTimes = {};
    try {
      final raw = prefs.getString(key);
      if (raw != null) {
        existingTimes = _fieldTimes(jsonDecode(raw)['fieldUpdatedAt']);
      }
    } catch (_) {
      // A legacy or malformed cache has no field timestamps.
    }
    final times = fieldTimes ?? existingTimes;
    final json = jsonEncode({
      ...data,
      if (times.isNotEmpty) 'fieldUpdatedAt': times,
      if (cloudChecked) 'cloudProfileChecked': true,
      if (pending.isNotEmpty) 'pendingCloud': pending,
      if (_deferredLegacyReads.contains(suffix)) 'legacyProfilePending': true,
    });

    // The profile is small and account-scoped. Persist it in preferences first
    // so path-provider or file-system failures cannot block onboarding saves.
    await writeLocalPreference(
      'diet profile',
      () => prefs.setString(key, json),
    );

    // The preferences write is the authoritative local save. Legacy files
    // are read for migration only; waiting for a mirror here can time out
    // after the profile has already been saved.
  }

  Future<void> load({
    bool preferCloud = false,
    bool restoreCloud = true,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 4),
      );
      final account = AccountPartition.activeFromPrefs(prefs);
      final suffix = AccountPartition.suffix(account);
      final recovery = await OnboardingRecoveryStore.recover(prefs, suffix);
      final shouldRestore = await _serialize(() async {
        if (AccountPartition.activeFromPrefs(prefs) != account) return false;
        if (_loadedSuffix != suffix) _apply({});
        _loadedSuffix = suffix;
        var stored = await _read(prefs, suffix);
        final legacySuffix = AccountPartition.legacySuffix(account);
        if (stored.isEmpty &&
            legacySuffix.isNotEmpty &&
            legacySuffix != suffix) {
          stored = await _read(prefs, legacySuffix);
          if (stored.isNotEmpty) {
            final rawPending = stored['pendingCloud'];
            await _cache(
              prefs,
              suffix,
              _profileData(stored),
              _profileData(
                rawPending is Map<String, dynamic> ? rawPending : null,
              ),
              cloudChecked: stored['cloudProfileChecked'] == true,
            );
            await _removeLegacyPreference(
              prefs,
              AccountPartition.key('diet_profile', legacySuffix),
            );
            await _removeFileIfPresent(legacySuffix);
          }
        }
        if (AccountPartition.activeFromPrefs(prefs) != account) return false;
        final recoveredProfile = recovery?['profile'];
        _apply({
          ..._profileData(stored),
          if (recoveredProfile is Map<String, dynamic>)
            ..._profileData(recoveredProfile),
        });
        // A cloud restore must not replace a newer journaled setup while
        // local replay is still failing.
        if (recovery != null) return false;
        if (!restoreCloud || suffix.isEmpty) return false;
        if (preferCloud || stored['cloudProfileChecked'] != true) return true;
        if (stored.containsKey('pendingCloud')) unawaited(syncToCloud());
        return false;
      });
      if (!shouldRestore) return;
      await (_restores[account] ??= _restoreProfile(prefs, account, suffix)
          .whenComplete(() {
            _restores.remove(account);
          })
          .then((pending) {
            if (pending && AccountPartition.activeFromPrefs(prefs) == account) {
              unawaited(syncToCloud());
            }
          }));
    } catch (e, st) {
      logError('DietPlanService.load', e, st);
    }
  }

  Future<bool> _restoreProfile(
    SharedPreferences prefs,
    String account,
    String suffix,
  ) async {
    final fetch = testFetchCloudProfile ?? MealSyncService.fetchDietProfile;
    final cloud = await fetch(account: account);
    return _serialize(() async {
      if (AccountPartition.activeFromPrefs(prefs) != account) return false;
      // A local edit can finish during the fetch. Merge the latest pending
      // fields so restoring an older server snapshot cannot undo that edit.
      final stored = await _read(prefs, suffix);
      var data = _profileData(stored);
      final rawPending = stored['pendingCloud'];
      var pending = _profileData(
        rawPending is Map<String, dynamic> ? rawPending : null,
      );
      if (!cloud.available) {
        if (stored['cloudProfileChecked'] == true) {
          await _cache(prefs, suffix, data, pending, cloudChecked: false);
        }
        return false;
      }
      final restored = _profileData(cloud.data);
      if (restored.isNotEmpty) {
        data = {...restored, ...pending};
      } else if (data.isEmpty) {
        data = _profileData(await _read(prefs, ''));
        if (data.isNotEmpty &&
            AccountPartition.activeFromPrefs(prefs) == account) {
          // Claim pre-login data once the server confirms no saved profile.
          await _cache(prefs, suffix, data, data, cloudChecked: true);
          await _removeLegacyPreference(
            prefs,
            AccountPartition.key('diet_profile', ''),
          );
          await _removeFileIfPresent('');
        }
        pending = data;
      } else {
        pending = data;
      }
      if (AccountPartition.activeFromPrefs(prefs) != account) return false;
      final localTimes = _fieldTimes(stored['fieldUpdatedAt']);
      final restoredTimes = _fieldTimes(cloud.data?['fieldUpdatedAt']);
      await _cache(
        prefs,
        suffix,
        data,
        pending,
        cloudChecked: true,
        fieldTimes: {
          ...restoredTimes,
          for (final key in pending.keys)
            if (localTimes.containsKey(key)) key: localTimes[key]!,
        },
      );
      if (AccountPartition.activeFromPrefs(prefs) != account) return false;
      _apply(data);
      return pending.isNotEmpty;
    });
  }

  Future<bool> save(DietProfile profile) => _saveFields(profile.toJson());

  Future<bool> saveMeasurement({double? weightKg, double? heightCm}) =>
      _saveFields({'weightKg': ?weightKg, 'heightCm': ?heightCm});

  Future<bool> saveAvatar(String avatar) => _saveFields({'avatar': avatar});

  Future<bool> _saveFields(Map<String, dynamic> fields) async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 4),
      );
      final account = AccountPartition.activeFromPrefs(prefs);
      final suffix = AccountPartition.suffix(account);
      final recovery = await OnboardingRecoveryStore.recover(prefs, suffix);
      if (recovery != null) {
        // Keep subsequent edits in the journal while the legacy store fails.
        await OnboardingRecoveryStore.updateProfile(suffix, fields);
      }
      return await _serialize(() async {
        if (AccountPartition.activeFromPrefs(prefs) != account) return false;
        final stored = await _read(prefs, suffix);
        final recoveredProfile = recovery?['profile'];
        final data = {
          ..._profileData(stored),
          if (recoveredProfile is Map<String, dynamic>)
            ..._profileData(recoveredProfile),
          ...fields,
        };
        final rawPending = stored['pendingCloud'];
        final pending = {
          ..._profileData(
            rawPending is Map<String, dynamic> ? rawPending : null,
          ),
          if (suffix.isNotEmpty) ...fields,
        };
        final cloudChecked = stored['cloudProfileChecked'] == true;
        final times = _fieldTimes(stored['fieldUpdatedAt']);
        final now = DateTime.now().microsecondsSinceEpoch;
        for (final key in fields.keys) {
          final previous = times[key] ?? 0;
          times[key] = now > previous ? now : previous + 1;
        }
        try {
          await _cache(
            prefs,
            suffix,
            data,
            pending,
            cloudChecked: cloudChecked,
            fieldTimes: times,
          );
        } catch (_) {
          if (recovery == null) rethrow;
          // updateProfile already durably saved these fields in the journal.
        }
        _loadedSuffix = suffix;
        _apply(data);
        if (pending.isNotEmpty && recovery == null) {
          if (cloudChecked) {
            unawaited(syncToCloud());
          } else {
            unawaited(load());
          }
        }
        return true;
      });
    } catch (e, st) {
      logError('DietPlanService.save', e, st);
      return false;
    }
  }

  Future<bool> syncToCloud() {
    // Serialize network uploads separately from local writes. A slow upload
    // must never hold the local profile lock during onboarding.
    final previous = _cloudOperations;
    final result = previous == null
        ? _syncToCloud()
        : previous.then((_) => _syncToCloud());
    final tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _cloudOperations = tail;
    unawaited(
      tail.then((_) {
        if (identical(_cloudOperations, tail)) _cloudOperations = null;
      }),
    );
    return result;
  }

  Future<bool> _syncToCloud() async {
    try {
      final snapshot = await _serialize(() async {
        final prefs = await SharedPreferences.getInstance().timeout(
          const Duration(seconds: 4),
        );
        final account = AccountPartition.activeFromPrefs(prefs);
        final suffix = AccountPartition.suffix(account);
        if (suffix.isEmpty || _restores.containsKey(account)) return null;
        final stored = await _read(prefs, suffix);
        if (stored['cloudProfileChecked'] != true) return null;
        final rawPending = stored['pendingCloud'];
        final pending = _profileData(
          rawPending is Map<String, dynamic> ? rawPending : null,
        );
        return (
          account: account,
          suffix: suffix,
          pending: pending,
          times: _fieldTimes(stored['fieldUpdatedAt']),
        );
      });
      if (snapshot == null) return false;
      final pending = snapshot.pending;
      if (pending.isEmpty) return true;
      final override = testSyncCloudProfile;
      final upload = override != null
          ? override(pending, account: snapshot.account)
          : MealSyncService.syncDietProfile(
              pending,
              account: snapshot.account,
              fieldTimes: snapshot.times,
            );
      final ok = await upload.timeout(const Duration(seconds: 10));
      if (ok) {
        await _serialize(() async {
          final prefs = await SharedPreferences.getInstance().timeout(
            const Duration(seconds: 4),
          );
          if (AccountPartition.activeFromPrefs(prefs) != snapshot.account) {
            return;
          }
          final stored = await _read(prefs, snapshot.suffix);
          final raw = stored['pendingCloud'];
          final remaining = _profileData(
            raw is Map<String, dynamic> ? raw : null,
          );
          for (final entry in pending.entries) {
            // A newer local edit made during the upload must remain pending.
            if (jsonEncode(remaining[entry.key]) == jsonEncode(entry.value)) {
              remaining.remove(entry.key);
            }
          }
          await _cache(
            prefs,
            snapshot.suffix,
            _profileData(stored),
            remaining,
            cloudChecked: true,
          );
        });
        // A remote field may have won the conflict. Refresh the local view
        // after clearing the uploaded pending fields.
        if (override == null) unawaited(load(preferCloud: true));
      }
      return ok;
    } catch (e, st) {
      logError('DietPlanService.syncToCloud', e, st);
      return false;
    }
  }

  static String goalLabel(Goal g) {
    switch (g) {
      case Goal.loseWeight:
        return 'Weight Loss';
      case Goal.maintain:
        return 'Maintain';
      case Goal.gainMuscle:
        return 'Muscle Gain';
    }
  }

  static String dietLabel(DietPreference d) {
    switch (d) {
      case DietPreference.vegetarian:
        return 'Vegetarian';
      case DietPreference.nonVegetarian:
        return 'Non-Vegetarian';
      case DietPreference.vegan:
        return 'Vegan';
    }
  }

  static String activityLabel(ActivityLevel a) {
    switch (a) {
      case ActivityLevel.sedentary:
        return 'Sedentary (desk job)';
      case ActivityLevel.light:
        return 'Light (1-2 days/week)';
      case ActivityLevel.moderate:
        return 'Moderate (3-5 days/week)';
      case ActivityLevel.active:
        return 'Active (6-7 days/week)';
      case ActivityLevel.veryActive:
        return 'Very Active (twice/day)';
    }
  }
}
