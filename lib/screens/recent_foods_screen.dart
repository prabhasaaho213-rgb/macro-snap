import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../services/recent_food_service.dart';
import '../services/meal_store.dart';
import '../widgets/animations.dart';

/// Screen showing recently scanned foods for quick re-add.
///
/// Users can tap a food to instantly log it, or swipe to delete.
class RecentFoodsScreen extends StatefulWidget {
  const RecentFoodsScreen({super.key});

  @override
  State<RecentFoodsScreen> createState() => _RecentFoodsScreenState();
}

class _RecentFoodsScreenState extends State<RecentFoodsScreen> {
  String _searchQuery = '';

  /// The active tag chip, or null for "All". One chip at a time: the row is a
  /// quick way into a kind of food, not a saved view.
  String? _activeTag;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<RecentFood> get _filteredFoods {
    final base = _searchQuery.isEmpty
        ? RecentFoodService.instance.sortedFoods
        : RecentFoodService.instance.search(_searchQuery);
    if (_activeTag == null) return base;
    // '★' filters the starred foods; any other value is a [RecentFood.tag].
    if (_activeTag == '★') {
      return base.where((f) => f.favorite).toList();
    }
    return base.where((f) => f.tag == _activeTag).toList();
  }

  Future<void> _toggleFavorite(RecentFood food) async {
    await RecentFoodService.instance.toggleFavorite(food.id);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          food.favorite
              ? 'Removed "${food.name}" from favorites'
              : '"${food.name}" favorited — it now sits at the top',
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _logFood(RecentFood food) async {
    await MealStore.instance.add(food.toMealRecord());

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: LocalizedPhrase(AppPhrase.uiPhrasef37d7a67b7cc, [food.name.toString(), food.calories.toString()]),
          behavior: SnackBarBehavior.floating,
          backgroundColor: MacroSnapTheme.neonGreen,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _deleteFood(RecentFood food) async {
    await RecentFoodService.instance.remove(food.id);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: LocalizedPhrase(AppPhrase.uiPhrasec87b383232c9, [food.name.toString()]),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? MacroSnapTheme.cardDark
            : Colors.white,
        shape: RoundedRectangleBorder(
          side: StitchTokens.popupBorder,
          borderRadius: BorderRadius.circular(20),
        ),
        title: const LocalizedText(AppText.uiClearAllRecentFoods5cac91),
        content: const LocalizedText(AppText.uiThisWillRemoveAllSavedFoodsAre234a7b),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const LocalizedText(AppText.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: MacroSnapTheme.neonPink,
              foregroundColor: Colors.white,
            ),
            child: const LocalizedText(AppText.uiClear83b12c),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await RecentFoodService.instance.clear();
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foods = _filteredFoods;

    return Scaffold(
      backgroundColor: isDark
          ? MacroSnapTheme.surfaceDark
          : MacroSnapTheme.surfaceLight,
      appBar: AppBar(
        title: LocalizedText(AppText.uiRecentFoodsb2686b,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF1A1A1A),
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (foods.isNotEmpty)
            IconButton(
              onPressed: _clearAll,
              icon: const Icon(Icons.delete_sweep_rounded, size: 22),
              tooltip: appLabel(context, AppText.uiLabel29a390f9237e),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: appLabel(context, AppText.uiLabele455fd8ea084),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: appLabel(context, AppText.uiLabel3b7ea51793e9),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        icon: const Icon(Icons.clear_rounded, size: 18),
                      )
                    : null,
                filled: true,
                fillColor: isDark
                    ? StitchTokens.surfaceContainer
                    : const Color(0xFFF5F3FF),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),

          // Tag filter row: All · ★ · the derived categories. Only when there
          // is anything saved — an empty list gets nothing but the empty state.
          if (RecentFoodService.instance.foods.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _tagChip('All', null),
                    const SizedBox(width: 8),
                    _tagChip('★ Favorites', '★'),
                    for (final tag in RecentFood.tags) ...[
                      const SizedBox(width: 8),
                      _tagChip(tag, tag),
                    ],
                  ],
                ),
              ),
            ),

          // Food list
          Expanded(
            child: foods.isEmpty
                ? _buildEmptyState(isDark)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: foods.length,
                    itemBuilder: (context, index) {
                      final food = foods[index];
                      return AnimatedEntrance(
                        delayMs: index * 30,
                        child: _buildFoodCard(food),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    // The chip row is a filter too. With a tag (or Favorites) active and
    // nothing matching, "No recent foods yet — scan a food" was wrong: the
    // saved foods are still there, this view is just empty.
    final String title;
    final String body;
    if (_searchQuery.isNotEmpty) {
      title = 'No foods match your search';
      body = 'Try a different search term';
    } else if (_activeTag == '★') {
      title = 'No favorites yet';
      body = 'Long-press a food to star it\nand it will show up here';
    } else if (_activeTag != null) {
      title = 'Nothing tagged $_activeTag yet';
      body = 'Foods are tagged automatically when you log them';
    } else {
      title = 'No recent foods yet';
      body = 'Scan a food and it will appear here\nfor quick re-add';
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: MacroSnapTheme.neonGreen.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.restaurant_rounded,
              color: MacroSnapTheme.accentText(
                context,
                MacroSnapTheme.neonGreen,
              ),
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: MacroSnapTheme.textTertiary(context),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodCard(RecentFood food) {
    return Padding(
      padding: const EdgeInsets.only(bottom: StitchTokens.gutterSm),
      child: Dismissible(
        key: Key(food.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const LocalizedText(AppText.uiRemoveFood38f5f4),
            content: LocalizedPhrase(AppPhrase.uiPhrase48bed1f501ae, [food.name.toString()]),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const LocalizedText(AppText.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const LocalizedText(AppText.uiRemovec3812f),
              ),
            ],
          ),
        ),
        onDismissed: (_) => _deleteFood(food),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: StitchTokens.gutterLg),
          decoration: const BoxDecoration(
            color: StitchTokens.errorContainer,
            borderRadius: StitchTokens.borderLg,
          ),
          child: const Icon(
            Icons.delete_rounded,
            color: StitchTokens.onErrorContainer,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(StitchTokens.gutterMd),
          decoration: StitchTokens.cardDecoration(
            color: StitchTokens.surfaceContainer,
            borderRadius: StitchTokens.borderLg,
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: food.favorite ? 'Remove favorite' : 'Add favorite',
                onPressed: () => _toggleFavorite(food),
                icon: Icon(
                  food.favorite
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: StitchTokens.macroCarbs,
                ),
              ),
              const SizedBox(width: StitchTokens.gutterSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      style: StitchTokens.titleMd.copyWith(
                        color: StitchTokens.onSurface,
                      ),
                    ),
                    const SizedBox(height: StitchTokens.gutterXs),
                    Text(
                      '${food.protein.round()}g P · ${food.carbs.round()}g C · ${food.fats.round()}g F',
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: StitchTokens.gutterSm),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  LocalizedPhrase(AppPhrase.uiPhrasecadce213366e, [food.calories.toString()],
                    style: StitchTokens.monoSm.copyWith(
                      color: StitchTokens.primary,
                    ),
                  ),
                  const SizedBox(height: StitchTokens.gutterXs),
                  IconButton.filled(
                    tooltip: 'Log ${food.name}',
                    onPressed: () => _logFood(food),
                    style: IconButton.styleFrom(
                      backgroundColor: StitchTokens.primaryContainer,
                      foregroundColor: StitchTokens.onPrimaryContainer,
                      minimumSize: const Size(32, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One chip in the filter row. [value] null means "All"; '★' means the
  /// favorites filter, everything else is a derived [RecentFood.tag].
  Widget _tagChip(String label, String? value) {
    final selected = value == null ? _activeTag == null : (_activeTag == value);
    return GestureDetector(
      onTap: () => setState(() => _activeTag = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? StitchTokens.primaryContainer
              : StitchTokens.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: selected
                ? StitchTokens.onPrimaryContainer
                : StitchTokens.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
