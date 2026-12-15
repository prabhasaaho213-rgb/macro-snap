import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User-facing measurement preferences. Stored profile and weight data stays
/// canonical (kg and cm); conversions happen only at input and display edges.
class MeasurementUnits extends ChangeNotifier {
  MeasurementUnits._();

  static final MeasurementUnits instance = MeasurementUnits._();

  static const _weightKey = 'measurement_weight_metric';
  static const _heightKey = 'measurement_height_metric';
  static const _kgPerPound = 0.45359237;
  static const _cmPerInch = 2.54;

  bool _weightMetric = true;
  bool _heightMetric = true;
  bool _loaded = false;

  bool get weightIsKg => _weightMetric;
  bool get heightIsCm => _heightMetric;

  String get weightUnit => _weightMetric ? 'kg' : 'lb';
  String get heightUnit => _heightMetric ? 'cm' : 'in';

  Future<void> load() async {
    if (_loaded) return;
    final prefs = await SharedPreferences.getInstance();
    _weightMetric = prefs.getBool(_weightKey) ?? true;
    _heightMetric = prefs.getBool(_heightKey) ?? true;
    _loaded = true;
  }

  Future<void> setWeightIsKg(bool value) async {
    if (_weightMetric == value) return;
    _weightMetric = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_weightKey, value);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'measurement units',
          context: ErrorDescription('while saving the weight unit preference'),
        ),
      );
    }
  }

  Future<void> setHeightIsCm(bool value) async {
    if (_heightMetric == value) return;
    _heightMetric = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_heightKey, value);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'measurement units',
          context: ErrorDescription('while saving the height unit preference'),
        ),
      );
    }
  }

  double weightForDisplay(double kg, {bool? metric}) =>
      (metric ?? _weightMetric) ? kg : kg / _kgPerPound;

  double weightToKg(double value, {bool? metric}) =>
      (metric ?? _weightMetric) ? value : value * _kgPerPound;

  double heightForDisplay(double cm, {bool? metric}) =>
      (metric ?? _heightMetric) ? cm : cm / _cmPerInch;

  double heightToCm(double value, {bool? metric}) =>
      (metric ?? _heightMetric) ? value : value * _cmPerInch;

  String formatWeight(double? kg, {int? decimals, bool includeUnit = true}) {
    if (kg == null) return '—';
    final value = weightForDisplay(kg);
    final places = decimals ?? (value % 1 == 0 ? 0 : 1);
    return '${value.toStringAsFixed(places)}${includeUnit ? ' $weightUnit' : ''}';
  }

  String formatWeightDelta(
    double kgDelta, {
    int decimals = 1,
    bool includeUnit = true,
  }) {
    final value = weightForDisplay(kgDelta);
    return '${value.toStringAsFixed(decimals)}${includeUnit ? ' $weightUnit' : ''}';
  }

  String formatHeight(double? cm, {int? decimals, bool includeUnit = true}) {
    if (cm == null) return '—';
    final value = heightForDisplay(cm);
    final places = decimals ?? 0;
    return '${value.toStringAsFixed(places)}${includeUnit ? ' $heightUnit' : ''}';
  }
}
