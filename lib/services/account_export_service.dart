import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_partition.dart';

enum AccountExportFormat { csv, json }

/// Exports the locally available records for the active account.
Future<void> shareAccountExport(AccountExportFormat format) async {
  final prefs = await SharedPreferences.getInstance();
  final account = AccountPartition.activeFromPrefs(prefs);
  final suffix = AccountPartition.suffix(account);
  final directory = await getApplicationDocumentsDirectory();

  Future<Object?> readFile(String base) async {
    final name = AccountPartition.key(base, suffix);
    final file = File('${directory.path}/$name.json');
    return await file.exists() ? jsonDecode(await file.readAsString()) : null;
  }

  Object? readPreference(String base) {
    final value = prefs.getString(AccountPartition.key(base, suffix));
    return value == null || value.isEmpty ? null : jsonDecode(value);
  }

  final savedMeals = await readFile('meals');
  final meals = [
    if (savedMeals is List)
      for (final entry in savedMeals.whereType<Map<String, dynamic>>())
        Map<String, dynamic>.from(entry)..remove('imagePath'),
  ];
  Object? profile = readPreference('diet_profile');
  // Older installations may still have a profile in the legacy file.
  profile ??= await readFile('diet_profile');
  if (profile is Map) {
    profile = Map<String, dynamic>.from(profile)
      ..remove('pendingCloud')
      ..remove('cloudProfileChecked')
      ..remove('legacyProfilePending');
  }
  final records = {
    'meals': meals,
    'habits': readPreference('habits') ?? [],
    'waterLog': readPreference('water_log') ?? {},
    'waterGoal': prefs.getInt(AccountPartition.key('water_goal', suffix)),
    'weightLog': readPreference('weight_log') ?? [],
    'dietProfile': profile,
  };
  await prefs.reload();
  if (AccountPartition.activeFromPrefs(prefs) != account) {
    throw StateError('The account changed during export.');
  }

  final csv = format == AccountExportFormat.csv;
  final content = csv
      ? encodeMealExportCsv(meals)
      : const JsonEncoder.withIndent('  ').convert(records);
  final name = csv ? 'MacroSnap-meals.csv' : 'MacroSnap-data.json';
  await Share.shareXFiles(
    [
      XFile.fromData(
        utf8.encode(content),
        mimeType: csv ? 'text/csv' : 'application/json',
      ),
    ],
    fileNameOverrides: [name],
  );
}

String encodeMealExportCsv(List<Map<String, dynamic>> meals) {
  const fields = [
    'date',
    'name',
    'category',
    'serving',
    'calories',
    'protein',
    'carbs',
    'fats',
    'fiber',
  ];
  final output = StringBuffer('${fields.join(',')}\r\n');
  for (final meal in meals) {
    output.write(fields.map((field) => _csvCell(meal[field])).join(','));
    output.write('\r\n');
  }
  return output.toString();
}

String _csvCell(Object? value) {
  if (value == null) return '';
  if (value is num) return value.toString();
  final text = value.toString();
  final escaped = RegExp(r'^\s*[=+@-]|^[\t\r\n]').hasMatch(text)
      ? "'$text"
      : text;
  return '"${escaped.replaceAll('"', '""')}"';
}
