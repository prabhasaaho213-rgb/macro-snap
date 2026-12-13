part of 'diet_plan_screen.dart';

extension _DietPlanForm on _DietPlanScreenState {
  Widget _buildInputSection(bool isDark) {
    return StitchSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Details',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: StitchTokens.onSurface,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _unitChoices(
                  label: 'Weight unit',
                  options: const ['kg', 'lb'],
                  selected: MeasurementUnits.instance.weightIsKg ? 'kg' : 'lb',
                  onSelected: (unit) => _changeWeightUnit(unit == 'kg'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _unitChoices(
                  label: 'Height unit',
                  options: const ['cm', 'in'],
                  selected: MeasurementUnits.instance.heightIsCm ? 'cm' : 'in',
                  onSelected: (unit) => _changeHeightUnit(unit == 'cm'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Row 1: Weight + Height (related metrics, side by side)
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _weightCtrl,
                  label: 'Weight',
                  hint: MeasurementUnits.instance.weightUnit,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  controller: _heightCtrl,
                  label: 'Height',
                  hint: MeasurementUnits.instance.heightUnit,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Row 2: Age (full width for readability)
          AppTextField(
            controller: _ageCtrl,
            label: 'Age',
            hint: 'years',
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<Gender>(
            initialValue: _gender,
            decoration: InputDecoration(
              labelText: 'Gender',
              filled: true,
              fillColor: StitchTokens.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: StitchTokens.outlineVariant),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 18,
              ),
            ),
            // isExpanded: the selected label ellipsizes instead of overflowing
            // the form at large system font scales.
            isExpanded: true,
            items: const [
              DropdownMenuItem(value: Gender.male, child: Text('Male')),
              DropdownMenuItem(value: Gender.female, child: Text('Female')),
            ],
            onChanged: (v) => _updateForm(() => _gender = v!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<Goal>(
            initialValue: _goal,
            decoration: InputDecoration(
              labelText: 'Goal',
              filled: true,
              fillColor: StitchTokens.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: StitchTokens.outlineVariant),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 18,
              ),
            ),
            // isExpanded: the selected label ellipsizes instead of overflowing
            // the form at large system font scales.
            isExpanded: true,
            items: Goal.values
                .map(
                  (g) => DropdownMenuItem(
                    value: g,
                    child: Text(DietPlanService.goalLabel(g)),
                  ),
                )
                .toList(),
            onChanged: (v) => _updateForm(() => _goal = v!),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ActivityLevel>(
            initialValue: _activity,
            decoration: InputDecoration(
              labelText: 'Activity Level',
              filled: true,
              fillColor: StitchTokens.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: StitchTokens.outlineVariant),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 18,
              ),
            ),
            isExpanded: true,
            items: ActivityLevel.values
                .map(
                  (a) => DropdownMenuItem(
                    value: a,
                    child: Text(DietPlanService.activityLabel(a)),
                  ),
                )
                .toList(),
            onChanged: (v) => _updateForm(() => _activity = v!),
          ),
          const SizedBox(height: 12),
          // Food preference - saves to the profile instantly and drives
          // the suggested meal plan below. Flips on a single tap.
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Food Preference',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: StitchTokens.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: StitchTokens.outlineVariant),
                ),
                child: Row(
                  children: [
                    for (final d in DietPreference.values)
                      Expanded(child: _dietOption(d)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _calculate,
              style: FilledButton.styleFrom(
                backgroundColor: StitchTokens.emberOrange,
                foregroundColor: StitchTokens.onPrimaryContainer,
                shape: const StadiumBorder(),
                textStyle: StitchTokens.labelLg,
              ),
              child: const Text('Calculate & Save'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _unitChoices({
    required String label,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: StitchTokens.labelSm.copyWith(
          color: StitchTokens.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        children: [
          for (final option in options)
            ChoiceChip(
              label: Text(option),
              selected: selected == option,
              onSelected: (_) => onSelected(option),
              visualDensity: VisualDensity.compact,
              labelStyle: StitchTokens.labelSm.copyWith(
                color: selected == option
                    ? StitchTokens.onPrimaryContainer
                    : StitchTokens.onSurfaceVariant,
              ),
              selectedColor: StitchTokens.primaryContainer,
              backgroundColor: StitchTokens.surfaceContainer,
              side: BorderSide.none,
              showCheckmark: false,
            ),
        ],
      ),
    ],
  );

  Widget _buildTargetsCard(bool isDark) {
    final p = _profile!;
    return StitchSurface.hero(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DAILY TARGET',
            style: StitchTokens.labelSm.copyWith(
              letterSpacing: 1.1,
              color: StitchTokens.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: StitchTokens.gutterXs),
          Text(
            '${DietPlanService.goalLabel(p.goal)} · '
            '${DietPlanService.dietLabel(p.diet)}',
            softWrap: true,
            style: StitchTokens.labelSm.copyWith(color: StitchTokens.primary),
          ),
          const SizedBox(height: StitchTokens.gutterMd),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: RichText(
              text: TextSpan(
                style: StitchTokens.displayLgMobile.copyWith(
                  color: StitchTokens.onSurface,
                ),
                children: [
                  TextSpan(
                    text: p.targetCalories.toString().replaceAllMapped(
                      RegExp(r'\B(?=(\d{3})+(?!\d))'),
                      (_) => ',',
                    ),
                  ),
                  TextSpan(
                    text: ' kcal / day',
                    style: StitchTokens.titleMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: StitchTokens.gutterMd + StitchTokens.gutterXs),
          LayoutBuilder(
            builder: (context, constraints) {
              final gap = StitchTokens.gutterSm;
              final width = (constraints.maxWidth - gap * 2) / 3;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _macroTargetTile(
                    'Protein',
                    p.targetProtein.toInt(),
                    StitchTokens.macroProtein,
                    width,
                  ),
                  const SizedBox(width: StitchTokens.gutterSm),
                  _macroTargetTile(
                    'Carbs',
                    p.targetCarbs.toInt(),
                    StitchTokens.macroCarbs,
                    width,
                  ),
                  const SizedBox(width: StitchTokens.gutterSm),
                  _macroTargetTile(
                    'Fats',
                    p.targetFats.toInt(),
                    StitchTokens.macroFats,
                    width,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _macroTargetTile(String label, int value, Color color, double width) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(StitchTokens.gutterMd),
        decoration: const BoxDecoration(
          color: StitchTokens.macroTileSurface,
          borderRadius: StitchTokens.borderMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: StitchTokens.labelSm.copyWith(color: color)),
            const SizedBox(height: StitchTokens.gutterXs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${value}g',
                style: StitchTokens.monoLg.copyWith(
                  color: StitchTokens.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSummary() {
    final p = _profile!;
    final fields = <(String, String)>[
      ('Weight', MeasurementUnits.instance.formatWeight(p.weightKg)),
      ('Height', MeasurementUnits.instance.formatHeight(p.heightCm)),
      ('Age', '${p.age} yrs'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < fields.length; i++) ...[
          if (i > 0) const SizedBox(width: StitchTokens.gutterSm),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(StitchTokens.gutterMd),
              decoration: const BoxDecoration(
                color: StitchTokens.cardSurface,
                borderRadius: StitchTokens.borderMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fields[i].$1,
                    style: StitchTokens.labelSm.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: StitchTokens.gutterXs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      fields[i].$2,
                      style: StitchTokens.monoSm.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
