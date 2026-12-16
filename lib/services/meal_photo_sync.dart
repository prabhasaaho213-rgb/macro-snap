import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/meal_record.dart';
import 'account_partition.dart';
import 'auth_http.dart';
import 'crash_reporting.dart';
import 'firebase_identity.dart';
import 'gemini_service.dart';
import 'meal_image_store.dart';
import 'meal_sync_service.dart';
import 'sync_status_service.dart';

/// Account-owned meal photo backups. The app server validates meal ownership
/// and strips metadata before storing its copy.
class MealPhotoSyncService {
  MealPhotoSyncService._();

  static const String prefKey = 'meal_photo_cloud_sync';

  static Uri _photoUri(String mealId) =>
      Uri.parse('${GeminiService.serverUrl}/meals/$mealId/photo');

  static Future<bool> enabled({required String account}) async {
    final prefs = await SharedPreferences.getInstance();
    final suffix = AccountPartition.suffix(account);
    return suffix.isNotEmpty &&
        AccountPartition.activeFromPrefs(prefs) == account &&
        (prefs.getBool(AccountPartition.key(prefKey, suffix)) ?? false);
  }

  static Future<void> setEnabled(String account, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    final suffix = AccountPartition.suffix(account);
    if (suffix.isEmpty || AccountPartition.activeFromPrefs(prefs) != account) {
      return;
    }
    await prefs.setBool(AccountPartition.key(prefKey, suffix), value);
    await MealSyncService.syncPreferences({prefKey: value}, account: account);
  }

  /// Returns false for a retryable failure. The queue uploads the meal first
  /// so the server can confirm the caller owns it.
  static Future<bool> uploadForMeal(
    MealRecord meal, {
    required String account,
    required String uid,
  }) async {
    final path = meal.imagePath;
    if (path == null || path.isEmpty) return true;
    try {
      if (!await enabled(account: account) || !await File(path).exists()) {
        return true;
      }
      final res = await AuthHttp.multipart(
        _photoUri(meal.id),
        fileField: 'image',
        filePath: path,
        expectedUid: uid,
      ).timeout(const Duration(seconds: 25));
      if (res.statusCode ~/ 100 == 2) {
        SyncStatusService.instance.reportSuccess();
        return true;
      }
      if (res.statusCode == 400 || res.statusCode == 413) {
        logDiagnostic(
          'Meal photo backup rejected the image (${res.statusCode})',
        );
        return true;
      }
    } catch (e, st) {
      logError('MealPhotoSyncService.uploadForMeal', e, st);
    }
    return false;
  }

  /// Deletes the previously backed-up photo even after the user opts out.
  static Future<bool> removeForMeal(
    String mealId, {
    required String uid,
  }) async {
    try {
      final response = await AuthHttp.delete(
        _photoUri(mealId),
        expectedUid: uid,
      ).timeout(const Duration(seconds: 15));
      return response.statusCode ~/ 100 == 2;
    } catch (e, st) {
      logError('MealPhotoSyncService.removeForMeal', e, st);
      return false;
    }
  }

  /// Downloads the meal's cloud photo into local storage and returns the
  /// new path, or null when there is nothing to bring back. Only asked for
  /// meals whose local photo is gone or never existed; a photo restored
  /// here must still be inside the local retention window, or the launch
  /// sweep would erase it again minutes later.
  static Future<String?> downloadForMeal(
    MealRecord meal, {
    required String account,
    bool recentOnly = true,
  }) async {
    try {
      if (!await enabled(account: account)) return null;
      final uid = await FirebaseIdentity.currentUid(account: account);
      if (uid == null) return null;
      if (recentOnly &&
          DateTime.now().difference(meal.date) >= MealImageStore.retention) {
        return null;
      }
      final res = await AuthHttp.get(
        _photoUri(meal.id),
        expectedUid: uid,
      ).timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      final data = body is Map ? body['data'] : null;
      if (data is! String || data.isEmpty || !await enabled(account: account)) {
        return null;
      }
      // Awaited so a storage failure lands in the catch below (logged, then
      // null) instead of escaping the caller as an unhandled async error —
      // the whole point of this try block.
      return await MealImageStore.instance.saveBytes(
        mealId: meal.id,
        bytes: base64Decode(data),
        at: recentOnly ? meal.date : DateTime.now(),
      );
    } catch (e, st) {
      logError('MealPhotoSyncService.downloadForMeal', e, st);
      return null;
    }
  }
}
