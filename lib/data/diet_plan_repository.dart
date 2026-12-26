import 'dart:convert';

import '../models/diet_profile.dart';
import '../services/auth_http.dart';
import '../services/gemini_service.dart';

abstract interface class DietPlanRepository {
  Future<({int statusCode, String body})> generate(
    DietProfile profile,
    DietPreference diet,
  );
}

class BackendDietPlanRepository implements DietPlanRepository {
  const BackendDietPlanRepository();

  @override
  Future<({int statusCode, String body})> generate(
    DietProfile profile,
    DietPreference diet,
  ) async {
    final response = await AuthHttp.post(
      Uri.parse('${GeminiService.serverUrl}/generate-diet-plan'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'weight': profile.weightKg,
        'height': profile.heightCm,
        'age': profile.age,
        'gender': profile.gender.name,
        'goal': profile.goal.name,
        'activity': profile.activity.name,
        'diet': diet.name,
      }),
    ).timeout(const Duration(seconds: 45));
    return (statusCode: response.statusCode, body: response.body);
  }
}
