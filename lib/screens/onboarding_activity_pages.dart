part of 'onboarding_screen.dart';

extension _OnboardingActivityPages on _OnboardingScreenState {
  Widget _activityAndDiet() {
    final preview = DietProfile(
      weightKg: _weight,
      heightCm: _height,
      age: _age,
      gender: _gender,
      goal: _goal,
      activity: _activity,
      diet: _diet,
    );
    final calories = preview.targetCalories.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return ListView(
      padding: const EdgeInsets.all(StitchTokens.pageMargin),
      children: [
        const LocalizedText(AppText.uiActivityDiet, style: StitchTokens.headlineLg),
        const SizedBox(height: StitchTokens.gutterXs),
        LocalizedText(AppText.uiFinalStepToTailorYourDailyCaloriee2bcc5,
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Row(
          children: [
            const Expanded(
              child: LocalizedText(AppText.activityLevel, style: StitchTokens.titleLg),
            ),
            TextButton(
              onPressed: _showOnboardingDetails,
              style: TextButton.styleFrom(
                foregroundColor: StitchTokens.secondary,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
              ),
              child: const LocalizedText(AppText.uiMoreOptions, style: StitchTokens.labelLg),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.light,
          appLabel(context, AppText.uiLabelc95965cac6c5),
          appLabel(context, AppText.uiLabel67c6ef3f6182),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.moderate,
          appLabel(context, AppText.uiLabela6dd2e93f0b1),
          appLabel(context, AppText.uiLabelcc36b8d00739),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.veryActive,
          appLabel(context, AppText.uiLabel57c2aae3372d),
          appLabel(context, AppText.uiLabela751bf1de34d),
        ),
        if (_activity == ActivityLevel.sedentary ||
            _activity == ActivityLevel.active) ...[
          const SizedBox(height: StitchTokens.gutterSm),
          _activityCard(
            _activity,
            _activity == ActivityLevel.sedentary
                ? appLabel(context, AppText.uiLabel44caab438353)
                : appLabel(context, AppText.uiLabel29fdf7711d40),
            _activity == ActivityLevel.sedentary
                ? appLabel(context, AppText.uiLabelf0c23d4373c2)
                : appLabel(context, AppText.uiLabel549ef76ed167),
          ),
        ],
        const SizedBox(height: StitchTokens.gutterXl),
        const LocalizedText(AppText.uiDietPreference, style: StitchTokens.titleLg),
        const SizedBox(height: StitchTokens.gutterSm),
        Row(
          children: [
            for (final diet in DietPreference.values) ...[
              if (diet != DietPreference.vegetarian)
                const SizedBox(width: StitchTokens.gutterSm),
              Expanded(child: _dietSegment(diet)),
            ],
          ],
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Semantics(
          button: true,
          label: appLabel(context, AppText.uiLabel5caef3292fa5),
          child: StitchSurface(
            color: StitchTokens.surfaceContainer,
            radius: StitchTokens.radiusXl,
            onTap: _showOnboardingDetails,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LocalizedText(AppText.uiYOURDAILYTARGET089b55,
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      LocalizedPhrase(AppPhrase.uiPhrasecadce213366e, [calories.toString()],
                        style: StitchTokens.numberLg.copyWith(
                          color: StitchTokens.emberOrange,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${preview.targetProtein.round()}P · ${preview.targetCarbs.round()}C · ${preview.targetFats.round()}F',
                  style: StitchTokens.numberSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _activityCard(
    ActivityLevel level,
    String title,
    String description, {
    VoidCallback? onTap,
  }) {
    final selected = _activity == level;
    return Semantics(
      selected: selected,
      button: true,
      child: StitchSurface(
        color: StitchTokens.cardSurface,
        borderColor: selected ? StitchTokens.emberOrange : Colors.transparent,
        onTap: onTap ?? () => _editDraft(() => _activity = level),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: StitchTokens.titleMd),
                  const SizedBox(height: StitchTokens.gutterXs),
                  Text(
                    description,
                    style: StitchTokens.bodyMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: StitchTokens.gutterMd),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected
                  ? StitchTokens.emberOrange
                  : StitchTokens.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dietSegment(DietPreference diet) {
    final selected = _diet == diet;
    final label = switch (diet) {
      DietPreference.vegetarian => 'Vegetarian',
      DietPreference.nonVegetarian => 'Non-veg',
      DietPreference.vegan => 'Vegan',
    };
    return Semantics(
      selected: selected,
      button: true,
      child: StitchSurface(
        color: StitchTokens.cardSurface,
        borderColor: selected ? StitchTokens.emberOrange : Colors.transparent,
        radius: StitchTokens.radiusLg,
        padding: const EdgeInsets.symmetric(
          horizontal: StitchTokens.gutterSm,
          vertical: StitchTokens.gutterMd,
        ),
        onTap: () => _editDraft(() => _diet = diet),
        child: Center(
          child: Text(
            label,
            style: StitchTokens.labelLg.copyWith(
              color: selected
                  ? StitchTokens.onSurface
                  : StitchTokens.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showOnboardingDetails() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: StitchTokens.surface,
    shape: const RoundedRectangleBorder(
      side: StitchTokens.popupBorder,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(StitchTokens.radiusXl),
      ),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, updateSheet) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            StitchTokens.pageMargin,
            StitchTokens.gutterXl,
            StitchTokens.pageMargin,
            MediaQuery.viewInsetsOf(sheetContext).bottom +
                StitchTokens.gutterXl,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LocalizedText(AppText.uiMoreDetails, style: StitchTokens.headlineLg),
                const SizedBox(height: StitchTokens.gutterXl),
                const LocalizedText(AppText.activityLevel, style: StitchTokens.titleLg),
                const SizedBox(height: StitchTokens.gutterSm),
                for (final level in ActivityLevel.values) ...[
                  _activityCard(
                    level,
                    switch (level) {
                      ActivityLevel.sedentary => appLabel(context, AppText.uiLabel44caab438353),
                      ActivityLevel.light => appLabel(context, AppText.uiLabelc95965cac6c5),
                      ActivityLevel.moderate => appLabel(context, AppText.uiLabela6dd2e93f0b1),
                      ActivityLevel.active => appLabel(context, AppText.uiLabel29fdf7711d40),
                      ActivityLevel.veryActive => appLabel(context, AppText.uiLabel57c2aae3372d),
                    },
                    switch (level) {
                      ActivityLevel.sedentary =>
                        appLabel(context, AppText.uiLabelf0c23d4373c2),
                      ActivityLevel.light =>
                        appLabel(context, AppText.uiLabel67c6ef3f6182),
                      ActivityLevel.moderate =>
                        appLabel(context, AppText.uiLabelcc36b8d00739),
                      ActivityLevel.active =>
                        appLabel(context, AppText.uiLabel549ef76ed167),
                      ActivityLevel.veryActive =>
                        appLabel(context, AppText.uiLabela751bf1de34d),
                    },
                    onTap: () {
                      _editDraft(() => _activity = level);
                      updateSheet(() {});
                    },
                  ),
                  const SizedBox(height: StitchTokens.gutterSm),
                ],
                const SizedBox(height: StitchTokens.gutterLg),
                DropdownButtonFormField<int>(
                  initialValue: _age,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: appLabel(context, AppText.age)),
                  items: [
                    for (var age = 18; age <= 100; age++)
                      DropdownMenuItem(value: age, child: LocalizedPhrase(AppPhrase.uiPhrase22825b28ba3c, [age.toString()])),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _editDraft(() => _age = value);
                    updateSheet(() {});
                  },
                ),
                const SizedBox(height: StitchTokens.gutterLg),
                const LocalizedText(AppText.uiSexForCalorieEstimates,
                  style: StitchTokens.titleLg,
                ),
                const SizedBox(height: StitchTokens.gutterSm),
                Row(
                  children: [
                    for (final gender in Gender.values) ...[
                      if (gender != Gender.values.first)
                        const SizedBox(width: StitchTokens.gutterSm),
                      Expanded(
                        child: StitchSurface(
                          color: StitchTokens.cardSurface,
                          borderColor: _gender == gender
                              ? StitchTokens.emberOrange
                              : Colors.transparent,
                          onTap: () {
                            _editDraft(() => _gender = gender);
                            updateSheet(() {});
                          },
                          child: Center(
                            child: Text(
                              gender == Gender.male ? 'Male' : 'Female',
                              style: StitchTokens.labelLg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: StitchTokens.gutterXl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const LocalizedText(AppText.done),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _metricDial({
    required Key key,
    required String unit,
    required int min,
    required int max,
    required int value,
    required VoidCallback onToggle,
    required ValueChanged<int> onSelected,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _DialPicker(
        key: key,
        currentIndex: value.clamp(min, max) - min,
        itemCount: max - min + 1,
        onSelected: (index) => onSelected(index + min),
        labelBuilder: (index) => '${index + min} $unit',
      ),
      const SizedBox(height: StitchTokens.gutterSm),
      TextButton(onPressed: onToggle, child: LocalizedPhrase(AppPhrase.uiPhrase1e4158c6b01c, [unit.toString()])),
    ],
  );
}

class _SetupFeature extends StatelessWidget {
  const _SetupFeature({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: StitchTokens.labelSm.copyWith(color: StitchTokens.onSurface),
          ),
        ],
      ),
    ),
  );
}
