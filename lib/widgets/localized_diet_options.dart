import 'package:flutter/widgets.dart';

import '../models/diet_profile.dart';
import 'localized_text.dart';

/// Display labels stay separate from the stable values sent to the backend.
String localizedGoal(BuildContext context, Goal goal) {
  final s = appStrings(context);
  return switch (goal) {
    Goal.loseWeight => s.dietGoalLoss,
    Goal.maintain => s.dietGoalMaintain,
    Goal.gainMuscle => s.dietGoalMuscle,
  };
}

String localizedDiet(BuildContext context, DietPreference diet) {
  final s = appStrings(context);
  return switch (diet) {
    DietPreference.vegetarian => s.dietVegetarian,
    DietPreference.nonVegetarian => s.dietNonVegetarian,
    DietPreference.vegan => s.dietVegan,
  };
}

String localizedActivity(BuildContext context, ActivityLevel activity) {
  final s = appStrings(context);
  return switch (activity) {
    ActivityLevel.sedentary => s.activitySedentary,
    ActivityLevel.light => s.activityLight,
    ActivityLevel.moderate => s.activityModerate,
    ActivityLevel.active => s.activityActive,
    ActivityLevel.veryActive => s.activityVeryActive,
  };
}
