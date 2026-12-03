import 'dart:convert';

import 'package:flutter/services.dart';

typedef LocationOption = ({String key, String name});

/// GeoNames administrative divisions, adapted to the leaderboard picker.
/// https://www.geonames.org/ · CC BY 4.0.
class LeaderboardLocations {
  static Map<String, dynamic> _data = {};
  static Future<void>? _loading;

  static Future<void> load() =>
      _loading ??= _read().catchError((Object error, StackTrace stack) {
        _loading = null;
        Error.throwWithStackTrace(error, stack);
      });

  static Future<void> _read() async {
    _data =
        jsonDecode(
              await rootBundle.loadString(
                'assets/data/leaderboard_locations.json',
              ),
            )
            as Map<String, dynamic>;
  }

  static final _regionKey = RegExp(r'^geo-([a-z]{2})-(\d+)$');

  static String countryCode(String? region) =>
      _regionKey.firstMatch(region ?? '')?.group(1) ?? 'in';

  static String countryName(String code) =>
      _data[code]?[0] as String? ??
      (code == 'in' ? 'India' : code.toUpperCase());

  static List<LocationOption> get countries => _sorted([
    for (final country in _data.keys)
      (key: country, name: countryName(country)),
  ]);

  static List<LocationOption> regions(String country) => _sorted([
    for (final region in _regions(country).entries)
      (key: 'geo-$country-${region.key}', name: region.value[0] as String),
  ]);

  static String? regionName(String key) => _region(key)?[0] as String?;

  static List<LocationOption> districts(String? region) => _sorted([
    for (final district in _districts(region).entries)
      (key: 'geo-${district.key}', name: district.value as String),
  ]);

  static String? districtName(String? region, String district) =>
      district == 'whole-region'
      ? 'Whole region'
      : district.startsWith('geo-')
      ? _districts(region)[district.substring(4)] as String?
      : null;

  static Map<String, dynamic> _regions(String country) =>
      _data[country]?[1] as Map<String, dynamic>? ?? const {};

  static List<dynamic>? _region(String key) {
    final match = _regionKey.firstMatch(key);
    return match == null
        ? null
        : _regions(match.group(1)!)[match.group(2)] as List<dynamic>?;
  }

  static Map<String, dynamic> _districts(String? region) =>
      _region(region ?? '')?[1] as Map<String, dynamic>? ?? const {};

  static List<LocationOption> _sorted(List<LocationOption> options) =>
      options
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}
