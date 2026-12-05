part of 'diet_plan_screen.dart';

extension _DietPlanSummary on _DietPlanScreenState {
  Widget _buildProgressCard(bool isDark) {
    final p = _profile!;
    final cal = MealStore.instance.todayCalories;
    final protein = MealStore.instance.todayProtein;
    // A profile written by an older build can carry a 0 target; dividing by
    // it hands NaN to AnimatedProgressBar and breaks the paint.
    final ratio = p.targetCalories <= 0
        ? 0.0
        : (cal / p.targetCalories).clamp(0.0, 1.0);
    final protRatio = p.targetProtein <= 0
        ? 0.0
        : (protein / p.targetProtein).clamp(0.0, 1.0);
    return StitchSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Today's Progress",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 16),
          _progressRow(
            'Calories',
            cal,
            p.targetCalories,
            ratio,
            MacroSnapTheme.macroCalories,
            isDark,
          ),
          const SizedBox(height: 12),
          _progressRow(
            'Protein',
            protein.toInt(),
            p.targetProtein.toInt(),
            protRatio,
            MacroSnapTheme.macroProtein,
            isDark,
          ),
        ],
      ),
    );
  }

  Widget _progressRow(
    String label,
    int current,
    int target,
    double ratio,
    Color color,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: MacroSnapTheme.textSecondary(context),
              ),
            ),
            Text(
              '$current / $target',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedProgressBar(value: ratio, color: color, height: 8),
      ],
    );
  }

  Widget _buildMealPlan(bool isDark) {
    final p = _profile!;
    return StitchSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Suggested Meal Plan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${DietPlanService.dietLabel(p.diet)} plan - '
            'change it under Food Preference above.',
            style: TextStyle(
              fontSize: 12,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
          const SizedBox(height: 16),
          _mealItem(
            Icons.wb_sunny_rounded,
            'Breakfast (~${(p.targetCalories * 0.25).round()} kcal)',
            _breakfastSuggestion(p),
            MacroSnapTheme.macroCalories,
            isDark,
          ),
          _mealItem(
            Icons.free_breakfast_rounded,
            'Morning Snack (~${(p.targetCalories * 0.1).round()} kcal)',
            _snackSuggestion(p),
            MacroSnapTheme.neonGreen,
            isDark,
          ),
          _mealItem(
            Icons.wb_cloudy_rounded,
            'Lunch (~${(p.targetCalories * 0.3).round()} kcal)',
            _lunchSuggestion(p),
            MacroSnapTheme.macroFats,
            isDark,
          ),
          _mealItem(
            Icons.nightlight_round,
            'Evening Snack (~${(p.targetCalories * 0.1).round()} kcal)',
            _snackSuggestion(p),
            MacroSnapTheme.neonGreen,
            isDark,
          ),
          _mealItem(
            Icons.nights_stay_rounded,
            'Dinner (~${(p.targetCalories * 0.25).round()} kcal)',
            _dinnerSuggestion(p),
            MacroSnapTheme.macroProtein,
            isDark,
          ),
          const SizedBox(height: 16),
          Text(
            'Portion sizes are approximate. Adjust based on your appetite and progress.',
            style: TextStyle(
              fontSize: 12,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Indian food terms: roti = whole-wheat flatbread · dal = lentil stew · '
            'sabzi = cooked vegetable curry · curd = yogurt · '
            'paneer = cottage cheese · khichdi = soft rice & lentil dish · '
            'chana = chickpeas',
            style: TextStyle(
              fontSize: 11,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mealItem(
    IconData icon,
    String title,
    String suggestion,
    Color color,
    bool isDark,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  suggestion,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: MacroSnapTheme.textTertiary(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _breakfastSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? 'Tofu scramble + 1 multigrain roti + mixed vegetables'
          : 'Tofu scramble + 2 multigrain rotis + fruit + roasted chickpeas';
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? '3 boiled egg whites + 1 multigrain roti + curd + mixed veggies'
          : '1 multigrain roti + 1 bowl curd + mixed veggies + 5 almonds';
    }
    return nonVeg
        ? '3 whole eggs + 2 multigrain roti + sprouts salad + 1 banana'
        : '2 multigrain roti + 1 bowl sprouts salad + 1 banana + milk';
  }

  String _lunchSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? '1 roti + lentil dal + green vegetables + salad'
          : '2 rotis + lentil dal + tofu + rice + salad';
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? '1 roti + grilled chicken (150g) + green veg sabzi + salad'
          : '1 roti + dal + green veg sabzi + salad + buttermilk';
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? '2 roti + chicken curry (200g) + rice + curd + salad'
          : '2 roti + dal + paneer bhurji + rice + curd + salad';
    }
    return nonVeg
        ? '2 roti + fish/chicken curry (150g) + seasonal veg + salad'
        : '2 roti + dal + seasonal veg + salad + curd';
  }

  String _dinnerSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? 'Grilled tofu + stir-fried vegetables + lentil soup'
          : 'Tofu and soya chunks + rice + vegetables';
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? 'Grilled chicken/fish + stir-fried veggies + soup'
          : 'Paneer tikka + stir-fried veggies + soup';
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? 'Grilled chicken/fish + rice + veggies + 1 glass milk'
          : 'Paneer/soya chunks + rice + veggies + 1 glass milk';
    }
    return nonVeg
        ? 'Grilled chicken/fish + roti + salad'
        : 'Light roti/khichdi (soft rice & lentil dish) + veg curry + salad';
  }

  // Snacks are the same for both preferences - none of these contain meat.
  String _snackSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.gainMuscle
          ? 'Roasted chickpeas + banana + almonds'
          : 'Fruit + almonds or roasted chickpeas';
    }
    if (p.goal == Goal.loseWeight) {
      return '1 apple + 5 almonds or green tea / black coffee';
    }
    if (p.goal == Goal.gainMuscle) {
      return 'Handful dry fruits + 1 glass milk + 1 banana';
    }
    return '1 fruit + buttermilk or handful of roasted chana';
  }
}
