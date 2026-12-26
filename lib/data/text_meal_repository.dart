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
  });

  final String name;
  final double calories, protein, carbs, fat, grams;
}

class TextMealEstimateException implements Exception {
  const TextMealEstimateException(this.statusCode);
  final int statusCode;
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
      throw TextMealEstimateException(response.statusCode);
    }
    final data =
        (jsonDecode(response.body) as Map<String, dynamic>)['estimate']
            as Map<String, dynamic>;
    return TextMealEstimate(
      name: data['name'] as String,
      calories: (data['calories'] as num).toDouble(),
      protein: (data['protein'] as num).toDouble(),
      carbs: (data['carbs'] as num).toDouble(),
      fat: (data['fat'] as num).toDouble(),
      grams: (data['grams'] as num).toDouble(),
    );
  }

  @override
  Future<void> save(MealRecord meal) =>
      (saveMeal ?? MealStore.instance.add)(meal);
}
