import 'package:shared_preferences/shared_preferences.dart';

import 'account_partition.dart';
import 'guru_service.dart';
import 'meal_image_store.dart';
import 'meal_photo_sync.dart';
import 'meal_sync_service.dart';
import 'step_goal_service.dart';

/// Restores explicit account preferences. Device settings and session tokens
/// are stored independently of the account backup.
Future<void> restoreAccountPreferences(
  SharedPreferences prefs,
  String account,
  Map<String, dynamic>? cloud,
) async {
  final suffix = AccountPartition.suffix(account);
  if (suffix.isEmpty || AccountPartition.activeFromPrefs(prefs) != account) {
    return;
  }
  final backfill = <String, dynamic>{};
  var stepSettingsChanged = false;
  for (final base in [
    MealImageStore.retentionPrefKey,
    MealPhotoSyncService.prefKey,
    ...StepGoalService.backupKeys,
  ]) {
    if (AccountPartition.activeFromPrefs(prefs) != account) return;
    final key = AccountPartition.key(base, suffix);
    final local = prefs.get(key);
    final remote = cloud?[base];
    if (local != null) {
      if (remote == null) backfill[base] = local;
      continue;
    }
    final saved = switch (base) {
      MealPhotoSyncService.prefKey when remote is bool => await prefs.setBool(
        key,
        remote,
      ),
      StepGoalService.streakDayKey when remote is String =>
        await prefs.setString(key, remote),
      StepGoalService.goalKey
          when remote is int &&
              remote >= StepGoalService.minGoal &&
              remote <= StepGoalService.maxGoal =>
        await prefs.setInt(key, remote),
      MealImageStore.retentionPrefKey when remote is int && remote >= 0 =>
        await prefs.setInt(key, remote),
      StepGoalService.streakCountKey || StepGoalService.streakBestKey
          when remote is int && remote >= 0 =>
        await prefs.setInt(key, remote),
      _ => false,
    };
    if (saved && StepGoalService.backupKeys.contains(base)) {
      stepSettingsChanged = true;
    }
  }
  if (AccountPartition.activeFromPrefs(prefs) != account) return;
  if (backfill.isNotEmpty) {
    await MealSyncService.syncPreferences(backfill, account: account);
  }
  await GuruService.restoreChatBackup(prefs, account, cloud);
  await MealImageStore.loadRetention();
  if (stepSettingsChanged) await StepGoalService.instance.reload();
}
