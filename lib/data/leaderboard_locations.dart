import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef LocationOption = ({String key, String name});

// Decode the location assets away from the UI isolate on Android.
List<Map<String, dynamic>> _decodeLeaderboardAssets(List<String> source) => [
  for (final json in source) jsonDecode(json) as Map<String, dynamic>,
];

/// GeoNames administrative divisions, adapted to the leaderboard picker.
/// https://www.geonames.org/ · CC BY 4.0.
class LeaderboardLocations {
  static Map<String, dynamic> _data = {};
  static Future<void>? _loading;
  static Map<String, dynamic> _cities = {};
  static Map<String, dynamic> _fallbackRegions = {};

  static Future<void> load() =>
      _loading ??= _read().catchError((Object error, StackTrace stack) {
        _loading = null;
        Error.throwWithStackTrace(error, stack);
      });

  static Future<void> _read() async {
    final source = await Future.wait([
      rootBundle.loadString(
        'assets/data/leaderboard_locations.json',
        cache: false,
      ),
      rootBundle.loadString(
        'assets/data/leaderboard_cities.json',
        cache: false,
      ),
    ]);
    final decoded = await compute(_decodeLeaderboardAssets, source);
    _data = decoded[0];
    final cityData = decoded[1];
    _cities = cityData['cities'] as Map<String, dynamic>;
    _fallbackRegions = cityData['fallbackRegions'] as Map<String, dynamic>;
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
    if (_fallbackRegions.containsKey('geo-$country-0'))
      (key: 'geo-$country-0', name: '${countryName(country)} · Other region'),
  ]);

  static String? regionName(String key) => _fallbackRegions.containsKey(key)
      ? '${_fallbackRegions[key]} · Other region'
      : _region(key)?[0] as String?;

  /// Stable GeoNames IDs keep equally named cities on separate boards.
  static List<LocationOption> cities(String? region) => _sorted([
    for (final city in _cities[region] as List<dynamic>? ?? const [])
      (key: 'city-${city[0]}', name: city[1] as String),
  ]);

  static List<LocationOption> districts(String? region) => _sorted([
    for (final district in _districts(region).entries)
      (key: 'geo-${district.key}', name: district.value as String),
  ]);

  static String? districtName(String? region, String district) {
    if (district == 'whole-region') return 'Whole region';
    if (district.startsWith('city-')) {
      for (final city in _cities[region] as List<dynamic>? ?? const []) {
        if (city[0] == district.substring(5)) return city[1] as String;
      }
      return null;
    }
    return district.startsWith('geo-')
        ? _districts(region)[district.substring(4)] as String?
        : null;
  }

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
