import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'account_partition.dart';
import 'crash_reporting.dart';

enum BackupSection { habits, recentFoods, preferences }

/// Persists the latest pending snapshot per account and section. Preference
/// writes patch individual fields so an offline edit cannot erase another.
class AccountBackupQueue {
  AccountBackupQueue(this._write);

  static const prefsBase = 'pending_account_backup';
  final Future<bool> Function(
    String account,
    BackupSection section,
    Map<String, dynamic> data,
  )
  _write;
  final Map<String, Completer<void>> _inFlight = {};
  final Set<String> _dirty = {};

  static String _key(String suffix, BackupSection section) =>
      AccountPartition.key('${prefsBase}_${section.name}', suffix);

  Future<bool> save(
    String account,
    BackupSection section,
    Map<String, dynamic> data,
  ) async {
    final suffix = AccountPartition.suffix(account);
    if (suffix.isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (AccountPartition.activeFromPrefs(prefs) != account) return false;
      final key = _key(suffix, section);
      final previous = section == BackupSection.preferences
          ? _decode(prefs.getString(key))
          : const <String, dynamic>{};
      final saved = await prefs.setString(
        key,
        jsonEncode({...previous, ...data}),
      );
      if (saved) unawaited(drain(account));
      return saved;
    } catch (e, st) {
      logError('AccountBackupQueue.save', e, st);
      return false;
    }
  }

  Future<bool> contains(String account, BackupSection section) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_key(AccountPartition.suffix(account), section));
  }

  Future<void> drain(String account) async {
    final suffix = AccountPartition.suffix(account);
    if (suffix.isEmpty) return;
    final running = _inFlight[suffix];
    if (running != null) {
      _dirty.add(suffix);
      await running.future;
      return;
    }
    final completed = Completer<void>();
    _inFlight[suffix] = completed;
    try {
      final prefs = await SharedPreferences.getInstance();
      do {
        _dirty.remove(suffix);
        for (final section in BackupSection.values) {
          if (AccountPartition.activeFromPrefs(prefs) != account) return;
          final key = _key(suffix, section);
          final snapshot = prefs.getString(key);
          if (snapshot == null) continue;
          final data = _decode(snapshot);
          if (data.isEmpty) continue;
          final uploaded = await _write(account, section, data);
          // A save while the request was in flight belongs to the next drain.
          if (uploaded && prefs.getString(key) == snapshot) {
            await prefs.remove(key);
          }
        }
      } while (_dirty.contains(suffix));
    } catch (e, st) {
      logError('AccountBackupQueue.drain', e, st);
    } finally {
      _inFlight.remove(suffix);
      _dirty.remove(suffix);
      completed.complete();
    }
  }

  static Map<String, dynamic> _decode(String? raw) {
    if (raw == null) return {};
    try {
      final value = jsonDecode(raw);
      return value is Map<String, dynamic> ? value : {};
    } on FormatException {
      return {};
    }
  }
}
