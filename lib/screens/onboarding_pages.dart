part of 'onboarding_screen.dart';

extension _OnboardingPages on _OnboardingScreenState {
  Widget _buildPage(int page) {
    final content = switch (page) {
      0 => _welcome(),
      1 => _bodyAndGoal(),
      _ => _activityAndDiet(),
    };
    return FadeTransition(
      opacity: _entranceOpacity,
      child: SlideTransition(position: _entranceSlide, child: content),
    );
  }

  Widget _welcome() => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Padding(
          padding: const EdgeInsets.all(StitchTokens.pageMargin),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: SizedBox.square(
                  dimension: 48,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: StitchTokens.surfaceContainer,
                      borderRadius: StitchTokens.borderLg,
                    ),
                    child: Icon(
                      Icons.local_fire_department_rounded,
                      color: StitchTokens.emberOrange,
                      size: 28,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: StitchTokens.gutterXl),
              const Text(
                'What should we call you?',
                style: StitchTokens.displayLgMobile,
              ),
              const SizedBox(height: StitchTokens.gutterSm),
              Text(
                'We use your name for daily check-ins and your personalized calorie targets.',
                style: StitchTokens.bodyMd.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: StitchTokens.gutterXl),
              const Text('First name or nickname', style: StitchTokens.labelLg),
              const SizedBox(height: StitchTokens.gutterSm),
              TextField(
                controller: _nameController,
                focusNode: _nameFocus,
                textCapitalization: TextCapitalization.words,
                maxLength: kNicknameMaxLength,
                textInputAction: TextInputAction.next,
                onSubmitted: (_) => _next(),
                onTapOutside: (_) => _dismissKeyboard(),
                decoration: const InputDecoration(
                  hintText: 'Enter your name',
                  counterText: '',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: StitchTokens.gutterLg,
                    vertical: StitchTokens.gutterMd,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _editMetric({required bool weight}) async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    var metric = weight ? _weight : _height;
    var metricUnits = weight ? _isKg : _isCm;
    final selected = await showDialog<({double value, bool metricUnits})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, update) {
          final units = MeasurementUnits.instance;
          final min = weight
              ? (metricUnits ? 30 : 66)
              : (metricUnits ? 100 : 48);
          final max = weight
              ? (metricUnits ? 200 : 440)
              : (metricUnits ? 220 : 84);
          return AlertDialog(
            scrollable: true,
            backgroundColor: StitchTokens.surfaceContainer,
            shape: const RoundedRectangleBorder(
              borderRadius: StitchTokens.borderXl,
              side: BorderSide(color: StitchTokens.outlineVariant),
            ),
            title: Text(
              weight ? 'Weight' : 'Height',
              style: StitchTokens.titleLg,
            ),
            content: _metricDial(
              key: ValueKey(metricUnits),
              unit: weight
                  ? (metricUnits ? 'kg' : 'lb')
                  : (metricUnits ? 'cm' : 'in'),
              min: min,
              max: max,
              value: (metricUnits
                      ? metric
                      : weight
                          ? units.weightForDisplay(metric, metric: false)
                          : units.heightForDisplay(metric, metric: false))
                  .round(),
              onToggle: () => update(() => metricUnits = !metricUnits),
              onSelected: (value) => update(
                () => metric = metricUnits
                    ? value.toDouble()
                    : weight
                        ? units.weightToKg(value.toDouble(), metric: false)
                        : units.heightToCm(value.toDouble(), metric: false),
              ),
            ),
            actions: [
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: StitchTokens.surfaceContainerHigh,
                  foregroundColor: StitchTokens.onSurface,
                ),
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: StitchTokens.primaryContainer,
                  foregroundColor: StitchTokens.onPrimaryContainer,
                ),
                onPressed: () => Navigator.pop(dialogContext, (
                  value: metric,
                  metricUnits: metricUnits,
                )),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || selected == null) return;
    if (weight) {
      await MeasurementUnits.instance.setWeightIsKg(selected.metricUnits);
    } else {
      await MeasurementUnits.instance.setHeightIsCm(selected.metricUnits);
    }
    if (!mounted) return;
    _editDraft(() {
      if (weight) {
        _weight = selected.value;
        _isKg = selected.metricUnits;
      } else {
        _height = selected.value;
        _isCm = selected.metricUnits;
      }
    });
  }

  Widget _bodyAndGoal() {
    return ListView(
      padding: const EdgeInsets.all(StitchTokens.pageMargin),
      children: [
        const Text('Your body & goal', style: StitchTokens.headlineLg),
        const SizedBox(height: StitchTokens.gutterXs),
        Text(
          'Used to calculate your daily calorie and protein targets.',
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _measurementCard(
                label: 'Weight',
                value: (_isKg
                        ? _weight
                        : MeasurementUnits.instance.weightForDisplay(
                            _weight,
                            metric: false,
                          ))
                    .round(),
                unit: _isKg ? 'kg' : 'lb',
                accent: StitchTokens.primary,
                onTap: () => _editMetric(weight: true),
              ),
            ),
            const SizedBox(width: StitchTokens.gutterMd),
            Expanded(
              child: _measurementCard(
                label: 'Height',
                value: (_isCm
                        ? _height
                        : MeasurementUnits.instance.heightForDisplay(
                            _height,
                            metric: false,
                          ))
                    .round(),
                unit: _isCm ? 'cm' : 'in',
                accent: StitchTokens.secondary,
                onTap: () => _editMetric(weight: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        const Text('Primary goal', style: StitchTokens.titleLg),
        const SizedBox(height: StitchTokens.gutterSm),
        _goalCard(
          Goal.loseWeight,
          'Lose weight',
          'Steady calorie deficit with high protein',
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _goalCard(
          Goal.maintain,
          'Maintain weight',
          'Balanced macros for daily energy',
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _goalCard(
          Goal.gainMuscle,
          'Build muscle',
          'Lean surplus focused on recovery',
        ),
      ],
    );
  }

  Widget _measurementCard({
    required String label,
    required int value,
    required String unit,
    required Color accent,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    label: 'Edit $label',
    child: StitchSurface(
      color: StitchTokens.surfaceContainer,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
              Text(unit, style: StitchTokens.numberSm.copyWith(color: accent)),
            ],
          ),
          const SizedBox(height: StitchTokens.gutterSm),
          Text('$value', style: StitchTokens.displayLgMobile),
        ],
      ),
    ),
  );

  Widget _goalCard(Goal goal, String title, String description) {
    final selected = _goal == goal;
    return Semantics(
      selected: selected,
      button: true,
      child: StitchSurface(
        color: StitchTokens.cardSurface,
        borderColor: selected ? StitchTokens.emberOrange : Colors.transparent,
        onTap: () => _editDraft(() => _goal = goal),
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
        const Text('Activity & diet', style: StitchTokens.headlineLg),
        const SizedBox(height: StitchTokens.gutterXs),
        Text(
          'Final step to tailor your daily calorie and macro targets.',
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Row(
          children: [
            const Expanded(
              child: Text('Activity level', style: StitchTokens.titleLg),
            ),
            TextButton(
              onPressed: _showOnboardingDetails,
              style: TextButton.styleFrom(
                foregroundColor: StitchTokens.secondary,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
              ),
              child: const Text('More options', style: StitchTokens.labelLg),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.light,
          'Lightly active',
          'Desk job with 1–2 light workouts a week',
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.moderate,
          'Moderately active',
          'Training 3–5 days a week or 8k+ steps',
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.veryActive,
          'Very active',
          'Daily intense training or physical work',
        ),
        if (_activity == ActivityLevel.sedentary ||
            _activity == ActivityLevel.active) ...[
          const SizedBox(height: StitchTokens.gutterSm),
          _activityCard(
            _activity,
            _activity == ActivityLevel.sedentary
                ? 'Mostly seated'
                : 'Active job or training',
            _activity == ActivityLevel.sedentary
                ? 'Mostly seated with little exercise'
                : 'Regular training or an active job',
          ),
        ],
        const SizedBox(height: StitchTokens.gutterXl),
        const Text('Diet preference', style: StitchTokens.titleLg),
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
          label: 'Edit age and sex for calorie estimates',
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
                      Text(
                        'YOUR DAILY TARGET',
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      Text(
                        '$calories kcal',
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
                const Text('More details', style: StitchTokens.headlineLg),
                const SizedBox(height: StitchTokens.gutterXl),
                const Text('Activity level', style: StitchTokens.titleLg),
                const SizedBox(height: StitchTokens.gutterSm),
                for (final level in ActivityLevel.values) ...[
                  _activityCard(
                    level,
                    switch (level) {
                      ActivityLevel.sedentary => 'Mostly seated',
                      ActivityLevel.light => 'Lightly active',
                      ActivityLevel.moderate => 'Moderately active',
                      ActivityLevel.active => 'Active job or training',
                      ActivityLevel.veryActive => 'Very active',
                    },
                    switch (level) {
                      ActivityLevel.sedentary =>
                        'Mostly seated with little exercise',
                      ActivityLevel.light =>
                        'Desk job with 1–2 light workouts a week',
                      ActivityLevel.moderate =>
                        'Training 3–5 days a week or 8k+ steps',
                      ActivityLevel.active =>
                        'Regular training or an active job',
                      ActivityLevel.veryActive =>
                        'Daily intense training or physical work',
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
                  decoration: const InputDecoration(labelText: 'Age'),
                  items: [
                    for (var age = 18; age <= 100; age++)
                      DropdownMenuItem(value: age, child: Text('$age years')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _editDraft(() => _age = value);
                    updateSheet(() {});
                  },
                ),
                const SizedBox(height: StitchTokens.gutterLg),
                const Text(
                  'Sex for calorie estimates',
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
                    child: const Text('Done'),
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
      TextButton(onPressed: onToggle, child: Text('Change unit ($unit)')),
    ],
  );
}
