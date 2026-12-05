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
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 16),
          // Row 1: Weight + Height (related metrics, side by side)
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _weightCtrl,
                  label: 'Weight',
                  hint: 'kg',
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  controller: _heightCtrl,
                  label: 'Height',
                  hint: 'cm',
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
              fillColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: MacroSnapTheme.borderSubtle(context),
                ),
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
              fillColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: MacroSnapTheme.borderSubtle(context),
                ),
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
              fillColor: isDark ? MacroSnapTheme.cardDark : Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(
                  color: MacroSnapTheme.borderSubtle(context),
                ),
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
                  color: MacroSnapTheme.textSecondary(context),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? MacroSnapTheme.cardDark : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: MacroSnapTheme.borderSubtle(context),
                  ),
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
          GradientButton(
            label: 'Calculate & Save',
            onPressed: _calculate,
            height: 52,
          ),
        ],
      ),
    );
  }

  Widget _buildTargetsCard(bool isDark) {
    final p = _profile!;
    final bmi = p.weightKg / ((p.heightCm / 100) * (p.heightCm / 100));
    return StitchSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonGreen.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  DietPlanService.goalLabel(p.goal),
                  style: TextStyle(
                    color: MacroSnapTheme.greenText(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '${p.targetCalories} kcal',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'BMI ${bmi.toStringAsFixed(1)} | BMR ${p.bmr.round()} kcal | TDEE ${p.tdee.round()} kcal',
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              color: MacroSnapTheme.textTertiary(context),
            ),
          ),
          const Divider(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _targetItem(
                'Protein',
                p.targetProtein.toInt(),
                'g',
                MacroSnapTheme.macroProtein,
                isDark,
              ),
              _targetItem(
                'Carbs',
                p.targetCarbs.toInt(),
                'g',
                MacroSnapTheme.macroCalories,
                isDark,
              ),
              _targetItem(
                'Fats',
                p.targetFats.toInt(),
                'g',
                MacroSnapTheme.macroFats,
                isDark,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _targetItem(
    String label,
    int value,
    String unit,
    Color color,
    bool isDark,
  ) {
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.1),
          ),
          child: Center(
            child: Text(
              '$value',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: MacroSnapTheme.accentText(context, color),
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$label ($unit)',
          style: TextStyle(
            fontSize: 12,
            color: MacroSnapTheme.textTertiary(context),
          ),
        ),
      ],
    );
  }
}
