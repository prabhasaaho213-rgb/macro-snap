import 'dart:convert';
import '../services/auth_http.dart';
import '../services/gemini_service.dart';
import 'barcode_db.dart';

class FoodCatalog {
  static Future<BarcodeFood?> lookup(String code) async {
    try {
      final res = await AuthHttp.get(Uri.parse('${GeminiService.serverUrl}/food/barcode/$code'))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final food = (jsonDecode(res.body) as Map<String, dynamic>)['food'];
      if (food is! Map<String, dynamic>) return null;
      double n(String key) => (food[key] as num?)?.toDouble() ?? 0;
      return BarcodeFood(barcode: code, name: food['name'] as String,
        brand: food['brand'] as String? ?? '', caloriesPer100g: n('calories').round(),
        proteinPer100g: n('protein'), carbsPer100g: n('carbs'), fatsPer100g: n('fat'),
        fiberPer100g: n('fiber'), sugarPer100g: n('sugar'));
    } catch (_) { return null; }
  }

  static Future<bool> submit(BarcodeFood food) async {
    try {
      final res = await AuthHttp.post(
        Uri.parse('${GeminiService.serverUrl}/food/submissions'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'barcode': food.barcode, 'name': food.name, 'brand': food.brand,
          'calories': food.caloriesPer100g, 'protein': food.proteinPer100g,
          'carbs': food.carbsPer100g, 'fat': food.fatsPer100g}),
      ).timeout(const Duration(seconds: 10));
      return res.statusCode == 201;
    } catch (_) { return false; }
  }
}
