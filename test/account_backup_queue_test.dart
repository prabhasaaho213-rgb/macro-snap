import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/account_backup_queue.dart';
import 'package:macro_snap/services/account_partition.dart';
import 'package:macro_snap/services/guru_service.dart';
import 'package:macro_snap/services/meal_photo_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const account = 'first@example.com';
  const other = 'second@example.com';

  setUp(() => SharedPreferences.setMockInitialValues({'phone': account}));

  test(
    'offline preferences survive restart and retry for their own account',
    () async {
      final offline = AccountBackupQueue((_, _, _) async => false);
      await offline.save(account, BackupSection.preferences, {'name': 'Tom'});
      await offline.save(account, BackupSection.preferences, {
        'guruHistory': '[]',
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final sent = <Map<String, dynamic>>[];
      final restarted = AccountBackupQueue((owner, section, data) async {
        expect(owner, account);
        expect(section, BackupSection.preferences);
        sent.add(data);
        return true;
      });
      await prefs.setString('phone', other);
      await restarted.drain(other);
      expect(sent, isEmpty);
      await prefs.setString('phone', account);
      await restarted.drain(account);
      expect(sent, [
        {'name': 'Tom', 'guruHistory': '[]'},
      ]);
      expect(
        await restarted.contains(account, BackupSection.preferences),
        isFalse,
      );
    },
  );

  test(
    'acknowledging one write preserves changes queued during upload',
    () async {
      final uploadStarted = Completer<void>();
      final acknowledge = Completer<void>();
      final latestSent = Completer<void>();
      final sent = <Map<String, dynamic>>[];
      final queue = AccountBackupQueue((_, _, data) async {
        sent.add(data);
        if (sent.length == 1) {
          uploadStarted.complete();
          await acknowledge.future;
        } else {
          latestSent.complete();
        }
        return true;
      });
      await queue.save(account, BackupSection.habits, {'waterGoal': 8});
      await uploadStarted.future;
      await queue.save(account, BackupSection.habits, {'waterGoal': 9});
      acknowledge.complete();
      await latestSent.future;
      expect(sent, [
        {'waterGoal': 8},
        {'waterGoal': 9},
      ]);
    },
  );

  test('a fresh signed-in account restores its Guru transcript', () async {
    final prefs = await SharedPreferences.getInstance();
    await GuruService.restoreChatBackup(prefs, account, {
      'guruHistory': '[{"role":"user","text":"What did I eat?"}]',
      'guruHistoryUpdatedAt': 10,
    });
    expect(await GuruService.loadChatHistory(), [
      {'role': 'user', 'text': 'What did I eat?'},
    ]);
    await prefs.setString('phone', other);
    expect(await GuruService.loadChatHistory(), isEmpty);
  });

  test('meal photos require explicit backup opt-in', () async {
    expect(await MealPhotoSyncService.enabled(account: account), isFalse);
    final initialPrefs = await SharedPreferences.getInstance();
    await initialPrefs.setBool(AccountPartition.key(MealPhotoSyncService.prefKey, AccountPartition.suffix(account)), true);
    expect(await MealPhotoSyncService.enabled(account: account), isTrue);
    expect(await MealPhotoSyncService.enabled(account: other), isFalse);
    expect(await MealPhotoSyncService.enabled(account: 'guest_1'), isFalse);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(
      AccountPartition.key(
        MealPhotoSyncService.prefKey,
        AccountPartition.suffix(account),
      ),
      false,
    );
    expect(await MealPhotoSyncService.enabled(account: account), isFalse);
  });
}
