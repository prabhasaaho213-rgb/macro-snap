import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/local_preference_write.dart';
import 'account_partition.dart';
import 'crash_reporting.dart';
import 'meal_sync_service.dart';

/// A durable recovery journal for setup when legacy preferences cannot write.
///
/// Android stores one atomic private file per account. A single journal entry
/// keeps the selected profile, name and completion flag together.
/// Entries are scoped to the same account partition as the diet profile.
class OnboardingRecoveryStore {
  OnboardingRecoveryStore._();

  static const _timeout = Duration(seconds: 4);
  static const _native = MethodChannel('macrosnap/setup_journal');
  static bool get _useNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static String _key(String suffix) =>
      AccountPartition.key('onboarding_recovery_v1', suffix);

  @visibleForTesting
  static Future<String?> Function(String key)? testRead;
  @visibleForTesting
  static Future<void> Function(String key, String value)? testWrite;
  @visibleForTesting
  static Future<void> Function(String key)? testRemove;

  static Future<String> currentSuffix() async {
    try {
      final prefs = await SharedPreferences.getInstance().timeout(_timeout);
      final account = AccountPartition.activeFromPrefs(prefs);
      if (account.isNotEmpty) return AccountPartition.suffix(account);
    } catch (e, st) {
      logError('OnboardingRecoveryStore.accountPreferences', e, st);
    }
    try {
      return AccountPartition.suffix(
        FirebaseAuth.instance.currentUser?.email ?? '',
      );
    } catch (_) {
      // Firebase may not be initialized during pre-login setup.
      return '';
    }
  }

  static Future<String?> _readRaw(String suffix) async {
    final key = _key(suffix);
    if (testRead != null) return testRead!(key).timeout(_timeout);
    if (_useNative) {
      final value = await _native
          .invokeMethod<String>('read', {'key': key})
          .timeout(_timeout);
      if (value != null) return value;
      // Import journals written by the previous release, if any.
      final old = await SharedPreferencesAsync()
          .getString(key)
          .timeout(_timeout);
      if (old != null) {
        final imported = await _native
            .invokeMethod<String>('importIfAbsent', {'key': key, 'value': old})
            .timeout(_timeout);
        unawaited(_clearLegacy(key));
        return imported;
      }
      return old;
    }
    return SharedPreferencesAsync().getString(key).timeout(_timeout);
  }

  static Future<void> _writeRaw(String suffix, String value) async {
    final key = _key(suffix);
    if (testWrite != null) {
      await testWrite!(key, value).timeout(_timeout);
    } else if (_useNative) {
      await _native
          .invokeMethod<void>('write', {'key': key, 'value': value})
          .timeout(_timeout);
    } else {
      await SharedPreferencesAsync().setString(key, value).timeout(_timeout);
    }
  }

  static Future<void> _clearLegacy(String key) async {
    try {
      await SharedPreferencesAsync().remove(key).timeout(_timeout);
    } catch (e, st) {
      logError('OnboardingRecoveryStore.clearLegacy', e, st);
    }
  }

  static Future<void> _removeRaw(String suffix) async {
    final key = _key(suffix);
    if (testRemove != null) {
      await testRemove!(key).timeout(_timeout);
    } else if (_useNative) {
      await _native.invokeMethod<void>('clear', {'key': key}).timeout(_timeout);
      unawaited(_clearLegacy(key));
    } else {
      await SharedPreferencesAsync().remove(key).timeout(_timeout);
    }
  }

  static Future<void> clear(String suffix) => _removeRaw(suffix);

  // A replay can overlap a later edit. Only remove the exact record replayed.
  static Future<bool> _clearIfUnchanged(String suffix, String expected) async {
    final key = _key(suffix);
    if (testRead != null || testRemove != null) {
      if (await _readRaw(suffix) != expected) return false;
      await _removeRaw(suffix);
      return true;
    }
    if (_useNative) {
      final cleared = await _native.invokeMethod<bool>(
        'clearIfUnchanged', {'key': key, 'value': expected},
      ).timeout(_timeout);
      if (cleared == true) unawaited(_clearLegacy(key));
      return cleared == true;
    }
    if (await _readRaw(suffix) != expected) return false;
    await _removeRaw(suffix);
    return true;
  }

  static Future<Map<String, dynamic>?> read(String suffix) async {
    try {
      final raw = await _readRaw(suffix);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e, st) {
      logError('OnboardingRecoveryStore.read', e, st);
      return null;
    }
  }

  /// Returns true only after the independent store confirms the write.
  static Future<bool> save({
    required String suffix,
    required Map<String, dynamic> profile,
    required String name,
  }) async {
    try {
      await _writeRaw(
        suffix,
        jsonEncode({'profile': profile, 'name': name, 'completed': true}),
      );
      return true;
    } catch (e, st) {
      logError('OnboardingRecoveryStore.save', e, st);
      return false;
    }
  }

  static final Map<String, Future<Map<String, dynamic>?>> _recovering = {};

  /// Replay a journal into legacy preferences. Keep it until every write is
  /// acknowledged. The returned record is still usable if replay fails.
  static Future<Map<String, dynamic>?> recover(
    SharedPreferences prefs,
    String suffix,
  ) => _recovering[suffix] ??= _recover(prefs, suffix).whenComplete(() {
    _recovering.remove(suffix);
  });

  static Future<Map<String, dynamic>?> _recover(
    SharedPreferences prefs,
    String suffix,
  ) async {
    Map<String, dynamic>? record;
    try {
      final raw = await _readRaw(suffix);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      record = decoded;
      final rawProfile = record['profile'];
      if (rawProfile is Map<String, dynamic> && rawProfile.isNotEmpty) {
        final key = AccountPartition.key('diet_profile', suffix);
        Map<String, dynamic> stored = {};
        final raw = prefs.getString(key);
        if (raw != null) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) stored = decoded;
        }
        final oldPending = stored['pendingCloud'];
        final pending = <String, dynamic>{
          if (oldPending is Map<String, dynamic>) ...oldPending,
          if (suffix.isNotEmpty) ...rawProfile,
        };
        final merged = <String, dynamic>{
          ...stored,
          ...rawProfile,
          if (pending.isNotEmpty) 'pendingCloud': pending,
        };
        await writeLocalPreference(
          'recovered diet profile',
          () => prefs.setString(key, jsonEncode(merged)),
        );
      }
      final name = record['name'];
      if (name is String && name.isNotEmpty) {
        await writeLocalPreference(
          'recovered name',
          () => prefs.setString('name', name),
        );
      }
      await writeLocalPreference(
        'recovered onboarding completion',
        () => prefs.setBool('onboarding_v2_done', true),
      );
      if (!await _clearIfUnchanged(suffix, raw)) return record;
      final account = AccountPartition.activeFromPrefs(prefs);
      if (name is String &&
          name.isNotEmpty &&
          account.isNotEmpty &&
          AccountPartition.suffix(account) == suffix) {
        unawaited(
          MealSyncService.syncPreferences({'name': name}, account: account),
        );
      }
      return null;
    } catch (e, st) {
      logError('OnboardingRecoveryStore.recover', e, st);
      return record;
    }
  }

  /// Preserve a later profile edit if recovery is still waiting for storage.
  static Future<void> updateProfile(
    String suffix,
    Map<String, dynamic> fields,
  ) async {
    final record = await read(suffix);
    if (record == null) return;
    final profile = record['profile'];
    await _writeRaw(
      suffix,
      jsonEncode({
        ...record,
        'profile': {if (profile is Map<String, dynamic>) ...profile, ...fields},
      }),
    );
  }
}
