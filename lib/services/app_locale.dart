import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocale {
  AppLocale._();
  static final instance = AppLocale._();
  final locale = ValueNotifier<Locale?>(null);
  static const choices = <String, String>{
    'en': 'English', 'es': 'Español', 'pt': 'Português', 'hi': 'हिन्दी',
    'fr': 'Français', 'de': 'Deutsch', 'ar': 'العربية',
  };

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString('app_language');
    if (choices.containsKey(code)) locale.value = Locale(code!);
  }

  Future<void> setLanguage(String? code) async {
    if (code != null && !choices.containsKey(code)) return;
    final prefs = await SharedPreferences.getInstance();
    if (code == null) {
      await prefs.remove('app_language');
    } else {
      await prefs.setString('app_language', code);
    }
    locale.value = code == null ? null : Locale(code);
  }
}
