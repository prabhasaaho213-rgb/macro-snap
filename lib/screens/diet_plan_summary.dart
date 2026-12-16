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
        LocalizedText(AppText.suggestedDay,
          style: StitchTokens.titleLg.copyWith(color: StitchTokens.onSurface),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        Container(
          decoration: StitchTokens.cardDecoration(
            color: StitchTokens.cardSurface,
            borderRadius: StitchTokens.borderLg,
          ),
          child: Column(
            children: [
              _mealItem(
                appLabel(context, AppText.uiLabel913d33c7fd39),
                _breakfastSuggestion(p),
                breakfastCalories,
                StitchTokens.emberOrange,
              ),
              _mealItem(
                appLabel(context, AppText.uiLabel74b7de10d879),
                _lunchSuggestion(p),
                lunchCalories,
                StitchTokens.macroCarbs,
              ),
              _mealItem(
                appLabel(context, AppText.uiLabel92b105b5c8d9),
                _snackSuggestion(p),
                snackCalories,
                StitchTokens.macroProtein,
              ),
              _mealItem(
                appLabel(context, AppText.uiLabel216713d08860),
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
          LocalizedPhrase(AppPhrase.uiPhrasecadce213366e, [calories.toString()],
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
          ? appLabel(context, AppText.uiLabel27feb6873e6f)
          : appLabel(context, AppText.uiLabel9b61b7d3ac93);
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? appLabel(context, AppText.uiLabel1803786bc1ee)
          : appLabel(context, AppText.uiLabel7d8019ba63cf);
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? appLabel(context, AppText.uiLabel48de044cf51a)
          : appLabel(context, AppText.uiLabela4f6a5c0caca);
    }
    return nonVeg
        ? appLabel(context, AppText.uiLabelf7ae470b23df)
        : appLabel(context, AppText.uiLabeld2741f1cd353);
  }

  String _lunchSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? appLabel(context, AppText.uiLabel254a823ceded)
          : appLabel(context, AppText.uiLabelaf02fc61f857);
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? appLabel(context, AppText.uiLabelfc48f66e6c6e)
          : appLabel(context, AppText.uiLabel254a823ceded);
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? appLabel(context, AppText.uiLabelf6fb0365a02c)
          : appLabel(context, AppText.uiLabel5d0dd5cb4186);
    }
    return nonVeg
        ? appLabel(context, AppText.uiLabel054a56c447f9)
        : appLabel(context, AppText.uiLabel55a14cf361ec);
  }

  String _dinnerSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return p.goal == Goal.loseWeight
          ? appLabel(context, AppText.uiLabel767a60c9f8c1)
          : appLabel(context, AppText.uiLabela658f22ce3d6);
    }
    final nonVeg = p.diet == DietPreference.nonVegetarian;
    if (p.goal == Goal.loseWeight) {
      return nonVeg
          ? appLabel(context, AppText.uiLabel0f382f87683f)
          : appLabel(context, AppText.uiLabel777a4432ce61);
    }
    if (p.goal == Goal.gainMuscle) {
      return nonVeg
          ? appLabel(context, AppText.uiLabela9adfc6b3218)
          : appLabel(context, AppText.uiLabel37bd0af3494e);
    }
    return nonVeg
        ? appLabel(context, AppText.uiLabelb2c35f95ab2c)
        : 'Tofu stir-fry with quinoa';
  }

  String _snackSuggestion(DietProfile p) {
    if (p.diet == DietPreference.vegan) {
      return appLabel(context, AppText.uiLabele36b89daa68a);
    }
    if (p.diet == DietPreference.nonVegetarian && p.goal == Goal.gainMuscle) {
      return appLabel(context, AppText.uiLabel568bf59cd9b0);
    }
    return p.goal == Goal.gainMuscle
        ? appLabel(context, AppText.uiLabel900d2cf637d8)
        : appLabel(context, AppText.uiLabel6567e3f7f458);
  }
}
