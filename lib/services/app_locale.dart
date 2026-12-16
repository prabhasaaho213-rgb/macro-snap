import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'crash_reporting.dart';

class AppLocale {
  AppLocale._();
  static final instance = AppLocale._();
  final locale = ValueNotifier<Locale?>(null);
  int _revision = 0;
  Future<void>? _pendingWrite;
  static const choices = <String, String>{
    'en': 'English', 'es': 'Español', 'pt': 'Português', 'hi': 'हिन्दी',
    'fr': 'Français', 'de': 'Deutsch', 'ar': 'العربية',
  };

  Future<void> load() async {
    final revision = _revision;
    final pending = _pendingWrite;
    if (pending != null) await pending;
    final prefs = await SharedPreferences.getInstance();
    if (revision != _revision) return;
    final code = prefs.getString('app_language');
    locale.value = choices.containsKey(code) ? Locale(code!) : null;
  }

  Future<void> setLanguage(String? code) async {
    if (code != null && !choices.containsKey(code)) return;
    _revision++;
    // Update the whole app immediately. Preference writes are serialized so
    // rapid changes cannot leave an older language saved on disk.
    locale.value = code == null ? null : Locale(code);
    final previous = _pendingWrite;
    Future<void> save() async {
      if (previous != null) await previous;
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = code == null
            ? await prefs.remove('app_language')
            : await prefs.setString('app_language', code);
        if (!saved) throw StateError('Could not save language preference');
      } catch (error, stack) {
        CrashReporting.record(error, stack, reason: 'Save language preference');
      }
    }
    final write = save();
    _pendingWrite = write;
    await write;
    if (identical(_pendingWrite, write)) _pendingWrite = null;
  }
}
