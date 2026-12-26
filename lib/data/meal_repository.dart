import '../models/meal_record.dart';
import '../services/meal_store.dart';

/// Meal writes and photo restoration used by the result screen.
abstract interface class MealRepository {
  Future<void> add(MealRecord meal);
  Future<void> remove(String id);
  Future<MealRecord?> restorePhoto(String id, {bool recentOnly = false});
}

class LocalMealRepository implements MealRepository {
  const LocalMealRepository();

  @override
  Future<void> add(MealRecord meal) => MealStore.instance.add(meal);

  @override
  Future<void> remove(String id) => MealStore.instance.remove(id);

  @override
  Future<MealRecord?> restorePhoto(String id, {bool recentOnly = false}) =>
      MealStore.instance.restorePhoto(id, recentOnly: recentOnly);
}
