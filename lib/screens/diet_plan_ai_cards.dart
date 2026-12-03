part of 'diet_plan_screen.dart';

extension _DietPlanAiCards on _DietPlanScreenState {
  Widget _buildAiSection(bool isDark, _AiPlanState ai) {
    final plan = ai.plan;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      MacroSnapTheme.neonGreen,
                      MacroSnapTheme.neonGreen,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'AI',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Personalized Meal Plan',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (plan != null) ...[
            _buildAiMeals(isDark, plan),
            if (plan['plan'] is Map &&
                (plan['plan'] as Map)['tips'] != null) ...[
              const SizedBox(height: 12),
              ...((plan['plan'] as Map)['tips'] as List).map(
                (tip) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '💡 ',
                        style: TextStyle(
                          fontSize: 12,
                          color: MacroSnapTheme.textTertiary(context),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '$tip',
                          style: TextStyle(
                            fontSize: 12,
                            color: MacroSnapTheme.textTertiary(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (plan['plan'] is Map &&
                (plan['plan'] as Map)['water'] != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.water_drop,
                      size: 16,
                      color: MacroSnapTheme.accentText(
                        context,
                        MacroSnapTheme.macroFats,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${plan['plan']['water']}',
                      style: TextStyle(
                        fontSize: 12,
                        color: MacroSnapTheme.textTertiary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ] else ...[
            if (ai.error.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? MacroSnapTheme.macroProtein.withValues(alpha: 0.15)
                      : const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ai.error,
                  style: TextStyle(
                    color: MacroSnapTheme.accentText(
                      context,
                      isDark
                          ? MacroSnapTheme.macroProtein
                          : const Color(0xFFDC2626),
                    ),
                    fontSize: 12,
                  ),
                ),
              ),
            // The generated plan is refused server-side for a free account
            // (403 pro_required), so the button it comes from is marked Pro.
            const Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [ProBadge()],
            ),
            const SizedBox(height: 6),
            GradientButton(
              label: ai.generating
                  ? 'Generating...'
                  : _subscribed
                  ? 'Generate AI Meal Plan'
                  : 'Subscribe to Unlock AI Plan',
              icon: ai.generating
                  ? null
                  : _subscribed
                  ? Icons.auto_awesome_rounded
                  : Icons.lock_outline_rounded,
              onPressed: ai.generating ? null : _generateAiPlan,
              loading: ai.generating,
              height: 48,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAiMeals(bool isDark, Map<String, dynamic> plan) {
    if (plan['plan'] is! Map) return const SizedBox.shrink();
    final meals = (plan['plan'] as Map)['meals'] as List? ?? [];
    if (meals.isEmpty) return const SizedBox.shrink();
    return Column(
      children: meals.map((m) {
        final meal = m as Map<String, dynamic>;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        meal['time'] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: MacroSnapTheme.greenText(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${meal['calories'] ?? 0} kcal',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  meal['name'] ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  meal['description'] ?? '',
                  // 4 lines so the inline plain-English glosses the backend
                  // now appends to Indian dish names stay visible.
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: MacroSnapTheme.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _macroChip(
                      'P ${meal['protein_g'] ?? 0}g',
                      MacroSnapTheme.macroProtein,
                    ),
                    const SizedBox(width: 6),
                    _macroChip(
                      'C ${meal['carbs_g'] ?? 0}g',
                      MacroSnapTheme.macroCalories,
                    ),
                    const SizedBox(width: 6),
                    _macroChip(
                      'F ${meal['fats_g'] ?? 0}g',
                      MacroSnapTheme.macroFats,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _macroChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: MacroSnapTheme.accentText(context, color),
        ),
      ),
    );
  }
}
