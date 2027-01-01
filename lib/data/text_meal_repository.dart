import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/meal_record.dart';
import '../services/auth_http.dart';
import '../services/gemini_service.dart';
import '../services/meal_store.dart';

/// Data boundary for typed meal estimates and local meal logging.
abstract interface class TextMealRepository {
  Future<TextMealEstimate> estimate(String description);
  Future<void> save(MealRecord meal);
}

class TextMealEstimate {
  const TextMealEstimate({
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.grams,
    this.scansUsed,
    this.scansLimit,
    this.resetAt,
  });

  final String name;
  final double calories, protein, carbs, fat, grams;
  final int? scansUsed, scansLimit;
  final DateTime? resetAt;
}

class TextMealEstimateException implements Exception {
  const TextMealEstimateException(this.statusCode, [this.code]);
  final int statusCode;
  final String? code;
}

class BackendTextMealRepository implements TextMealRepository {
  const BackendTextMealRepository({this.sendEstimate, this.saveMeal});

  final Future<http.Response> Function(String)? sendEstimate;
  final Future<void> Function(MealRecord)? saveMeal;

  static Future<http.Response> _send(String description) => AuthHttp.post(
    Uri.parse('${GeminiService.serverUrl}/analyze/text'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'description': description}),
  );

  @override
  Future<TextMealEstimate> estimate(String description) async {
    final response = await (sendEstimate ?? _send)(
      description,
    ).timeout(const Duration(seconds: 40));
    if (response.statusCode != 200) {
      String? code;
      try {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic>) code = data['error'] as String?;
      } on FormatException {
        // Non-JSON error responses still carry a useful HTTP status.
      } on TypeError {
        // Ignore an unexpected error payload.
      }
      throw TextMealEstimateException(response.statusCode, code);
    }
    final responseData = jsonDecode(response.body) as Map<String, dynamic>;
    final data = responseData['estimate'] as Map<String, dynamic>;
    return TextMealEstimate(
      name: data['name'] as String,
      calories: (data['calories'] as num).toDouble(),
      protein: (data['protein'] as num).toDouble(),
      carbs: (data['carbs'] as num).toDouble(),
      fat: (data['fat'] as num).toDouble(),
      grams: (data['grams'] as num).toDouble(),
      scansUsed: (responseData['scans_used'] as num?)?.toInt(),
      scansLimit: (responseData['scans_limit'] as num?)?.toInt(),
      resetAt: DateTime.tryParse(responseData['reset_at'] as String? ?? ''),
    );
  }

  @override
  Future<void> save(MealRecord meal) =>
      (saveMeal ?? MealStore.instance.add)(meal);
}
