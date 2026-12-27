/// A local, user-confirmed choice for a hot milk drink that a photo cannot
/// reliably distinguish. Values are estimates per 100 ml; recipes and brands
/// vary. No extra AI request is needed when the user changes a choice.
enum MilkDrinkKind { tea, coffee, boost }

class MilkDrinkChoice {
  final MilkDrinkKind kind;
  final bool withSugar;
  final int volumeMl;

  const MilkDrinkChoice({
    this.kind = MilkDrinkKind.tea,
    this.withSugar = true,
    required this.volumeMl,
  });

  MilkDrinkChoice copyWith({
    MilkDrinkKind? kind,
    bool? withSugar,
    int? volumeMl,
  }) => MilkDrinkChoice(
    kind: kind ?? this.kind,
    withSugar: withSugar ?? this.withSugar,
    volumeMl: (volumeMl ?? this.volumeMl).clamp(10, 2000),
  );
}

class MilkDrinkNutrition {
  final int calories;
  final double protein;
  final double carbs;
  final double fats;
  final double fiber;
  final double sugar;

  const MilkDrinkNutrition({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    required this.fiber,
    required this.sugar,
  });
}

abstract final class MilkDrinkEstimate {
  static bool isAmbiguousCandidate(String name) {
    if (isSelectedName(name)) return false;
    final normalized = name.toLowerCase().replaceAll(RegExp(r'[^a-z]+'), ' ');
    final mentionsAllOptions =
        normalized.contains('milk') &&
        normalized.contains('tea') &&
        normalized.contains('coffee') &&
        normalized.contains('boost');
    return normalized.contains('milk drink') || mentionsAllOptions;
  }

  static bool isSelectedName(String name) {
    final normalized = name.trim().toLowerCase();
    return normalized.startsWith('milk tea') ||
        normalized.startsWith('milk coffee') ||
        normalized.startsWith('boost milk drink');
  }

  static int? volumeFromDescription(String description) {
    final match = RegExp(
      r'\b([0-9]{1,4})\s*ml\b',
      caseSensitive: false,
    ).firstMatch(description);
    final value = int.tryParse(match?.group(1) ?? '');
    if (value == null || value < 10 || value > 2000) return null;
    return value;
  }

  static String label(MilkDrinkKind kind) => switch (kind) {
    MilkDrinkKind.tea => 'Tea',
    MilkDrinkKind.coffee => 'Coffee',
    MilkDrinkKind.boost => 'Boost',
  };

  static String resultName(MilkDrinkKind kind) => switch (kind) {
    MilkDrinkKind.tea => 'Milk tea',
    MilkDrinkKind.coffee => 'Milk coffee',
    MilkDrinkKind.boost => 'Boost milk drink',
  };

  static MilkDrinkNutrition per100Ml(
    MilkDrinkKind kind, {
    required bool withSugar,
  }) {
    // Typical prepared drinks with milk, before optional added sugar. The
    // sugar toggle adds 4 g carbohydrate and 16 kcal per 100 ml.
    final base = switch (kind) {
      MilkDrinkKind.tea => const MilkDrinkNutrition(
        calories: 34,
        protein: 1.8,
        carbs: 3.0,
        fats: 1.6,
        fiber: 0,
        sugar: 2.4,
      ),
      MilkDrinkKind.coffee => const MilkDrinkNutrition(
        calories: 32,
        protein: 2.0,
        carbs: 2.6,
        fats: 1.4,
        fiber: 0,
        sugar: 2.0,
      ),
      MilkDrinkKind.boost => const MilkDrinkNutrition(
        calories: 82,
        protein: 3.6,
        carbs: 12.5,
        fats: 2.3,
        fiber: 0,
        sugar: 7.5,
      ),
    };
    if (!withSugar) return base;
    return MilkDrinkNutrition(
      calories: base.calories + 16,
      protein: base.protein,
      carbs: base.carbs + 4,
      fats: base.fats,
      fiber: base.fiber,
      sugar: base.sugar + 4,
    );
  }
}
