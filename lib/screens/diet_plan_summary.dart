part of 'diet_plan_screen.dart';

extension _DietPlanSummary on _DietPlanScreenState {
  Widget _buildMealPlan() {
    final p = _profile!;
    final breakfastCalories = (p.targetCalories * 0.24).round();
    final lunchCalories = (p.targetCalories * 0.36).round();
    final snackCalories = (p.targetCalories * 0.12).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Suggested day',
          style: StitchTokens.titleLg.copyWith(color: StitchTokens.onSurface),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        Container(
          decoration: const BoxDecoration(
            color: StitchTokens.cardSurface,
            borderRadius: StitchTokens.borderLg,
          ),
          child: Column(
            children: [
              _mealItem(
                'Breakfast',
                _breakfastSuggestion(p),
                breakfastCalories,
                StitchTokens.emberOrange,
              ),
              _mealItem(
                'Lunch',
                _lunchSuggestion(p),
                lunchCalories,
                StitchTokens.macroCarbs,
              ),
              _mealItem(
                'Evening snack',
                _snackSuggestion(p),
                snackCalories,
                StitchTokens.macroProtein,
              ),
              _mealItem(
                'Dinner',
                _dinnerSuggestion(p),
                p.targetCalories -
                    breakfastCalories -
                    lunchCalories -
                    snackCalories,
                StitchTokens.secondary,
                last: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mealItem(
    String title,
    String suggestion,
    int calories,
    Color color, {
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(
                bottom: BorderSide(color: StitchTokens.outlineVariant),
              ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: StitchTokens.labelSm.copyWith(color: color)),
                const SizedBox(height: StitchTokens.gutterXs),
                Text(
                  suggestion,
                  style: StitchTokens.titleMd.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Text(
            '$calories kcal',
            style: StitchTokens.monoSm.copyWith(
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  String _breakfastSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? 'Tofu scramble & mixed vegetables'
          : 'Tofu scramble, roti & fruit';
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? 'Egg whites, roti & curd'
          : 'Roti, curd & mixed vegetables';
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? 'Eggs, roti, sprouts & banana'
          : 'Paneer, sprouts & banana';
    }
    return nonVeg
        ? 'Eggs, multigrain toast & fruit'
        : 'Paneer bhurji & multigrain toast';
  }

  String _lunchSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? 'Dal, roti, green vegetables & salad'
          : 'Lentil dal, tofu, rice & salad';
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? 'Grilled chicken, roti & greens'
          : 'Dal, roti, green vegetables & salad';
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? 'Chicken curry, rice, curd & salad'
          : 'Paneer bhurji, dal & rice';
    }
    return nonVeg
        ? 'Fish curry, brown rice & salad'
        : 'Rajma, brown rice & cucumber raita';
  }

  String _dinnerSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? 'Tofu, vegetables & lentil soup'
          : 'Tofu, rice & vegetables';
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? 'Grilled chicken, vegetables & soup'
          : 'Paneer & stir-fried vegetables';
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? 'Chicken, rice & roasted vegetables'
          : 'Paneer, dal & rice';
    }
    return nonVeg
        ? 'Grilled fish, quinoa & vegetables'
        : 'Tofu stir-fry with quinoa';
  }

  String _snackSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return 'Roasted chickpeas & green tea';
    }
    if (p.diet == DietPreference.nonVegetarian && p.goal == Goal.gainMuscle) {
      return 'Boiled eggs & fruit';
    }
    return p.goal == Goal.gainMuscle
        ? 'Greek yogurt, nuts & fruit'
        : 'Roasted makhana & green tea';
  }
}
