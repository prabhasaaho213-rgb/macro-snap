import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import '../core/app_limits.dart';
import 'auth_http.dart';

/// One component of a detected dish — "Grilled chicken breast 150 g".
///
/// The scan prompt asks the model to break a dish into its visible parts so
/// the result card can list ingredients the way a nutrition label does. Older
/// servers send no ingredient list at all, so [DishItem.ingredients] is
/// allowed to be empty and the card falls back to the dish itself.
class DishIngredient {
  final String name;

  /// Estimated edible weight of this component, in grams. 0 when unknown.
  final double grams;

  /// The server's own 0–5 judgment, if it sent one; the card derives a score
  /// from the parent dish's macros otherwise.
  final int? healthScore;

  const DishIngredient({required this.name, this.grams = 0, this.healthScore});

  factory DishIngredient.fromJson(Map<String, dynamic> json) => DishIngredient(
    name: (json['name'] as String? ?? '').trim(),
    grams: ((json['grams'] as num?)?.toDouble() ?? 0).clamp(0, 5000),
    healthScore: (json['health_score'] as num?)?.toInt().clamp(0, 5),
  );
}

class DishItem {
  final String name;
  final String portionDescription;
  final int caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;
  final double fiberPer100g;
  final double sugarPer100g;
  final String suitableFor;

  /// Weight of this dish alone, in grams. 0 when the server did not say (the
  /// result card then shows the whole-photo weight for a single dish, or an
  /// apportioned estimate for a multi-item photo).
  final double grams;

  /// Confirmed drink volume in millilitres. AI scans do not populate this;
  /// it is set locally after a user identifies an ambiguous milk drink.
  final int? volumeMl;

  /// Visible components, in the order the model listed them. Empty for a scan
  /// that did not break the dish down.
  final List<DishIngredient> ingredients;

  const DishItem({
    required this.name,
    this.portionDescription = '',
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
    this.fiberPer100g = 0,
    this.sugarPer100g = 0,
    this.suitableFor = 'both',
    this.grams = 0,
    this.volumeMl,
    this.ingredients = const [],
  });

  factory DishItem.fromJson(Map<String, dynamic> json) => DishItem(
    name: json['name'] as String? ?? 'Unknown',
    portionDescription: json['portion_description'] as String? ?? '',
    caloriesPer100g: (json['calories_per_100g'] as num?)?.toInt() ?? 0,
    proteinPer100g: (json['protein_g_per_100g'] as num?)?.toDouble() ?? 0,
    carbsPer100g: (json['carbs_g_per_100g'] as num?)?.toDouble() ?? 0,
    fatsPer100g: (json['fats_g_per_100g'] as num?)?.toDouble() ?? 0,
    fiberPer100g: (json['fiber_g_per_100g'] as num?)?.toDouble() ?? 0,
    sugarPer100g: (json['sugar_g_per_100g'] as num?)?.toDouble() ?? 0,
    suitableFor: json['suitable_for'] as String? ?? 'both',
    grams: ((json['grams'] as num?)?.toDouble() ?? 0).clamp(0, 5000),
    // Tolerant parse: one malformed ingredient must not discard the dish.
    ingredients:
        (json['ingredients'] as List<dynamic>?)
            ?.whereType<Map>()
            .map((i) => DishIngredient.fromJson(Map<String, dynamic>.from(i)))
            .where((i) => i.name.isNotEmpty)
            .toList() ??
        const [],
  );

  DishItem copyWith({
    String? name,
    String? portionDescription,
    int? caloriesPer100g,
    double? proteinPer100g,
    double? carbsPer100g,
    double? fatsPer100g,
    double? fiberPer100g,
    double? sugarPer100g,
    String? suitableFor,
    double? grams,
    int? volumeMl,
    List<DishIngredient>? ingredients,
  }) => DishItem(
    name: name ?? this.name,
    portionDescription: portionDescription ?? this.portionDescription,
    caloriesPer100g: caloriesPer100g ?? this.caloriesPer100g,
    proteinPer100g: proteinPer100g ?? this.proteinPer100g,
    carbsPer100g: carbsPer100g ?? this.carbsPer100g,
    fatsPer100g: fatsPer100g ?? this.fatsPer100g,
    fiberPer100g: fiberPer100g ?? this.fiberPer100g,
    sugarPer100g: sugarPer100g ?? this.sugarPer100g,
    suitableFor: suitableFor ?? this.suitableFor,
    grams: grams ?? this.grams,
    volumeMl: volumeMl ?? this.volumeMl,
    ingredients: ingredients ?? this.ingredients,
  );

  DishItem withGrams(int g) => DishItem(
    name: name,
    portionDescription: portionDescription,
    caloriesPer100g: (caloriesPer100g * g / 100).round(),
    proteinPer100g: proteinPer100g * g / 100,
    carbsPer100g: carbsPer100g * g / 100,
    fatsPer100g: fatsPer100g * g / 100,
    fiberPer100g: fiberPer100g * g / 100,
    sugarPer100g: sugarPer100g * g / 100,
    suitableFor: suitableFor,
    grams: grams * g / 100,
    volumeMl: volumeMl == null ? null : (volumeMl! * g / 100).round(),
    ingredients: ingredients
        .map(
          (i) => DishIngredient(
            name: i.name,
            grams: i.grams * g / 100,
            healthScore: i.healthScore,
          ),
        )
        .toList(),
  );

  /// Keep per-100 g nutrition unchanged while scaling component weights.
  DishItem withPortion(double amount) {
    final scale = grams > 0 ? amount / grams : 1.0;
    return copyWith(
      grams: amount,
      volumeMl: volumeMl == null ? null : amount.round(),
      ingredients: [
        for (final i in ingredients)
          DishIngredient(
            name: i.name,
            grams: i.grams * scale,
            healthScore: i.healthScore,
          ),
      ],
    );
  }
}

// Total weight of all dishes, used when the server did not send one at the
// top level. Each dish weight is already clamped 0–5000; the sum is then
// clamped to the card's serving range, or 100 g when nothing was usable.
int _dishSum(List<DishItem> dishes) {
  final sum = dishes.fold<double>(0, (s, d) => s + d.grams);
  if (sum <= 0) return 100;
  return sum.clamp(5, 3000).toInt();
}

class RecheckUnavailableException implements Exception {
  const RecheckUnavailableException();
}

class NutritionResult {
  final List<DishItem> dishes;
  final String description;
  final double confidence;
  final int scansUsed;
  final int scansLimit;
  final int grams;

  /// True when [scansUsed]/[scansLimit] came from the SERVER (rather than
  /// being the local defaults). The server is the authority on the Pro-scan
  /// allowance, so only a server-sent count may be trusted — see ScanGate.
  final bool serverScansKnown;
  final bool correctionTargetOnly;
  final String? scanReceipt;

  /// When the free allowance resets (next IST midnight, UTC), as sent by the
  /// server; null when the server did not send one.
  final DateTime? serverResetAt;

  const NutritionResult({
    required this.dishes,
    this.description = '',
    this.confidence = 0.7,
    this.scansUsed = 0,
    this.scansLimit = AppLimits.proScansPerDay,
    this.grams = 100,
    this.serverScansKnown = false,
    this.correctionTargetOnly = false,
    this.scanReceipt,
    this.serverResetAt,
  });

  // Distribute the selected total serving across dishes using their estimated
  // weights. Unknown weights share the remainder, or use the known mean when
  // the estimates already exceed the total.
  double amountFor(int index) {
    if (index < 0 || index >= dishes.length || grams <= 0) return 0;
    final weights = [
      for (final d in dishes)
        (d.grams > 0 ? d.grams : d.volumeMl?.toDouble() ?? 0).clamp(
          0.0,
          5000.0,
        ),
    ];
    final known = weights.where((w) => w > 0).toList();
    final sum = known.fold<double>(0, (a, b) => a + b);
    final missing = weights.length - known.length;
    final fallback = known.isEmpty
        ? grams / weights.length
        : (missing > 0 && grams > sum
              ? (grams - sum) / missing
              : sum / known.length);
    final filled = [for (final w in weights) w > 0 ? w : fallback];
    final total = filled.fold<double>(0, (a, b) => a + b);
    return total > 0 ? grams * filled[index] / total : 0;
  }

  double _totalFor(double Function(DishItem) valuePer100) {
    var total = 0.0;
    for (var i = 0; i < dishes.length; i++) {
      total += valuePer100(dishes[i]) * amountFor(i) / 100;
    }
    return total;
  }

  double _per100(double Function(DishItem) value) =>
      grams > 0 ? _totalFor(value) * 100 / grams : 0;
  int get caloriesPer100g =>
      _per100((d) => d.caloriesPer100g.toDouble()).round();
  double get proteinPer100g => _per100((d) => d.proteinPer100g);
  double get carbsPer100g => _per100((d) => d.carbsPer100g);
  double get fatsPer100g => _per100((d) => d.fatsPer100g);
  double get fiberPer100g => _per100((d) => d.fiberPer100g);
  double get sugarPer100g => _per100((d) => d.sugarPer100g);

  String get suitableFor {
    final bulk = dishes.where((d) => d.suitableFor == 'bulk').length;
    final diet = dishes.where((d) => d.suitableFor == 'diet').length;
    if (bulk > diet) return 'bulk';
    if (diet > bulk) return 'diet';
    return 'both';
  }

  int get calories => _totalFor((d) => d.caloriesPer100g.toDouble()).round();
  double get protein => _totalFor((d) => d.proteinPer100g);
  double get carbs => _totalFor((d) => d.carbsPer100g);
  double get fats => _totalFor((d) => d.fatsPer100g);
  double get fiber => _totalFor((d) => d.fiberPer100g);
  double get sugar => _totalFor((d) => d.sugarPer100g);

  NutritionResult withGrams(int g) {
    return NutritionResult(
      dishes: dishes.indexed.map((entry) {
        final (index, d) = entry;
        final amount = grams > 0 ? amountFor(index) * g / grams : 0.0;
        final original = d.grams > 0 ? d.grams : amountFor(index);
        final scale = original > 0 ? amount / original : 1.0;
        return DishItem(
          name: d.name,
          portionDescription: d.portionDescription,
          caloriesPer100g: d.caloriesPer100g,
          proteinPer100g: d.proteinPer100g,
          carbsPer100g: d.carbsPer100g,
          fatsPer100g: d.fatsPer100g,
          fiberPer100g: d.fiberPer100g,
          sugarPer100g: d.sugarPer100g,
          suitableFor: d.suitableFor,
          grams: amount,
          volumeMl: d.volumeMl == null ? null : amount.round(),
          ingredients: [
            for (final i in d.ingredients)
              DishIngredient(
                name: i.name,
                grams: i.grams * scale,
                healthScore: i.healthScore,
              ),
          ],
        );
      }).toList(),
      description: description,
      confidence: confidence,
      scansUsed: scansUsed,
      scansLimit: scansLimit,
      grams: g,
      serverScansKnown: serverScansKnown,
      correctionTargetOnly: correctionTargetOnly,
      scanReceipt: scanReceipt,
      serverResetAt: serverResetAt,
    );
  }

  factory NutritionResult.fromJson(Map<String, dynamic> json) {
    final dishesList =
        (json['dishes'] as List<dynamic>?)
            ?.map((d) => DishItem.fromJson(d as Map<String, dynamic>))
            .toList() ??
        [];
    final rawGrams = (json['grams'] as num?)?.toInt();
    return NutritionResult(
      dishes: dishesList,
      description: json['description'] as String? ?? '',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.7,
      scansUsed: (json['scans_used'] as num?)?.toInt() ?? 0,
      scansLimit:
          (json['scans_limit'] as num?)?.toInt() ?? AppLimits.proScansPerDay,
      // The server always sends both on a successful /analyze; only then may
      // the numbers it reports be trusted over the local estimate.
      serverScansKnown:
          json.containsKey('scans_used') && json.containsKey('scans_limit'),
      correctionTargetOnly: json['correction_target_only'] == true,
      scanReceipt: json['scan_receipt'] as String?,
      serverResetAt: DateTime.tryParse(json['reset_at'] as String? ?? ''),
      // Total weight of everything visible, estimated by the server and
      // clamped there to 5–3000 g. When the server did not send one (an older
      // server build), the per-dish weights it did send are summed before
      // anything falls back to 100 g — a single egg must not open at 100 g
      // just because the total was missing.
      grams: rawGrams == null || rawGrams <= 0
          ? _dishSum(dishesList)
          : rawGrams.clamp(5, 3000).toInt(),
    );
  }
}

class GeminiService {
  /// The backend URL is a build-time constant.
  ///
  /// This used to be overridable through a `server_url` preference, but no
  /// screen ever wrote that key — the error message it implied ("enter your
  /// server URL in Settings") pointed at a setting that does not exist.
  static const String _serverUrl = 'https://macro-snap-backend.vercel.app';

  /// Kept as a no-op so startup ordering does not change: nothing needs to be
  /// read before the first request.
  static Future<void> init() async {}

  static String get serverUrl => _serverUrl;
  static bool get hasServerUrl => _serverUrl.isNotEmpty;

  /// The response body as a JSON map, or null when it is not one.
  ///
  /// Error responses are not always JSON: Cloudflare/Vercel gateways answer
  /// 502/504 with an HTML page, and a serverless timeout returns the platform's
  /// own text. Casting `jsonDecode(...)` to a Map there throws a
  /// FormatException, which reached the user as "unexpected response" even
  /// though the real story was "the server is unavailable".
  static Map<String, dynamic>? _jsonBody(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  /// Integration-test hook: when set, [analyzeFoodImage] returns this mock
  /// instead of calling the backend. Used by integration_test/flow_test.dart
  /// so on-device flows run without a live server.
  @visibleForTesting
  static NutritionResult? mockResult;

  @visibleForTesting
  static Future<NutritionResult> Function(
    String imagePath,
    Map<String, dynamic>? correction,
  )?
  mockAnalyze;

  static Future<NutritionResult> analyzeFoodImage(
    String imagePath, {
    Map<String, dynamic>? itemNameCorrection,
  }) async {
    final analyze = mockAnalyze;
    if (analyze != null) return analyze(imagePath, itemNameCorrection);
    final mock = mockResult;
    if (mock != null) return mock;
    if (!hasServerUrl) {
      // There is no in-app setting for this — it can only be missing if the
      // build itself is misconfigured, so never send the user looking for one.
      throw Exception(
        'The scan service is not configured in this build. '
        'Please update MacroSnap.',
      );
    }

    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        throw Exception('Image file not found at: $imagePath');
      }

      // AuthHttp identifies the user with their Firebase ID token — no phone
      // is sent (the backend ignores client identifiers entirely).
      final response = await AuthHttp.multipart(
        Uri.parse('$_serverUrl/analyze${itemNameCorrection == null ? '' : '/recheck'}'),
        fileField: 'image',
        filePath: imagePath,
        fields: itemNameCorrection == null
            ? const {}
            : {'item_name_correction': jsonEncode(itemNameCorrection)},
      ).timeout(const Duration(seconds: 50));

      // Status first, body second. A gateway 502/504 and a Vercel function
      // timeout both answer with HTML, so decoding before looking at the code
      // turned "the server is down" into a FormatException the user saw as
      // "unexpected response". Nothing here decodes a body it has not
      // type-checked.
      if (response.statusCode == 403) {
        final body = _jsonBody(response.body);
        if (body?['error'] == 'pro_required') {
          throw Exception('MacroSnap Pro is required to scan meals.');
        }
        if (body?['error'] == 'scan_limit_reached') {
          final used = (body?['scans_used'] as num?)?.toInt();
          final limit =
              (body?['scans_limit'] as num?)?.toInt() ??
              AppLimits.proScansPerDay;
          throw Exception('Daily Pro scan limit reached ($used/$limit).');
        }
        throw Exception(body?['error'] as String? ?? 'Server error (403)');
      }

      if (response.statusCode == 401) {
        throw Exception('Please sign in again to use AI scans.');
      }

      if (response.statusCode == 409) {
        throw const RecheckUnavailableException();
      }

      if (response.statusCode == 429) {
        final body = _jsonBody(response.body);
        if (body?['error'] == 'ai_budget_reached') {
          throw Exception('Your monthly AI allowance has been reached.');
        }
        // Rate limiting is temporary and the user's action is different from
        // "check your connection": just wait.
        throw Exception('Too many scans at once. Wait a minute and try again.');
      }

      if (response.statusCode == 413) {
        throw Exception(
          'This photo is too large to scan. Choose a smaller photo or crop it.',
        );
      }

      if (response.statusCode >= 500) {
        throw Exception(
          'The scan service is down right now. Try again in a few minutes.',
        );
      }

      if (response.statusCode != 200) {
        final body = _jsonBody(response.body);
        throw Exception(
          body?['error'] as String? ?? 'Server error (${response.statusCode})',
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      if (itemNameCorrection != null && json['correction_applied'] != true) {
        throw Exception('The scan service could not apply the correction.');
      }
      return NutritionResult.fromJson(json);
    } on TimeoutException {
      // Leave enough time for a compressed photo to upload over mobile data
      // and for the backend's 25 s Gemini deadline, including network delay.
      throw Exception(
        'The scan took too long. Check your connection and try again.',
      );
    } on SocketException {
      // No server addresses, WiFi instructions or stack details in user copy.
      throw Exception(
        'Cannot reach MacroSnap right now. Check your internet connection and '
        'try again.',
      );
    } on http.ClientException {
      throw Exception(
        'The connection dropped while scanning. Please try again.',
      );
    } on FormatException {
      throw Exception(
        'The server sent an unexpected response. Please try again.',
      );
    }
  }
}
