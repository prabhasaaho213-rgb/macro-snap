import 'dart:convert';

/// Union badge timestamps, keeping the earliest valid award date.
String mergeBadgeJson(Object? cloud, Object? local) {
  final merged = <String, String>{};
  void add(Object? raw) {
    if (raw is! String) return;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return;
    }
    if (decoded is! Map) return;
    for (final entry in decoded.entries) {
      final value = entry.value;
      if (entry.key is! String || value is! String) continue;
      final date = DateTime.tryParse(value);
      if (date == null) continue;
      final old = merged[entry.key];
      if (old == null || date.isBefore(DateTime.parse(old))) {
        merged[entry.key as String] = value;
      }
    }
  }

  add(cloud);
  add(local);
  return jsonEncode(merged);
}
