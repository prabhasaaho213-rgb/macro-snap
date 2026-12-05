import 'dart:io';

import 'package:flutter/material.dart';

import '../models/meal_record.dart';
import '../services/meal_store.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import 'recent_foods_screen.dart';

/// Older scans have no explicit source field. Photo scans retain their item
/// breakdown when available; before that schema, photo scans used UUIDs.
/// Barcode scans have always used a barcode-prefixed ID.
final RegExp _photoScanId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  caseSensitive: false,
);
bool isScanHistoryMeal(MealRecord meal) =>
    meal.items.isNotEmpty ||
    meal.id.startsWith('barcode_') ||
    _photoScanId.hasMatch(meal.id);

class ScanHistoryScreen extends StatefulWidget {
  const ScanHistoryScreen({super.key});

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryState();
}

class _ScanHistoryState extends State<ScanHistoryScreen> {
  final _store = MealStore.instance;
  late final Future<void> _loaded = _store.load();
  bool _saving = false;

  Future<void> _relog(MealRecord meal) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await _store.add(
        MealRecord(
          id: now.microsecondsSinceEpoch.toString(),
          date: now,
          name: meal.name,
          category: meal.category,
          calories: meal.calories,
          protein: meal.protein,
          carbs: meal.carbs,
          fats: meal.fats,
          fiber: meal.fiber,
          serving: meal.serving,
          items: meal.items,
          servingGrams: meal.servingGrams,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${meal.name} logged for today')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save meal. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: StitchTokens.surface,
    appBar: AppBar(
      title: const Text('Scan history', style: StitchTokens.headlineMd),
      actions: [
        ListenableBuilder(
          listenable: _store.changeNotifier,
          builder: (context, _) => Center(
            child: Text(
              '${_store.allMeals.where(isScanHistoryMeal).length} scans',
              style: StitchTokens.numberSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Recent foods',
          icon: const Icon(Icons.star_outline),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const RecentFoodsScreen()),
          ),
        ),
      ],
    ),
    body: FutureBuilder<void>(
      future: _loaded,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load history'));
        }
        return ListenableBuilder(
          listenable: _store.changeNotifier,
          builder: (context, _) {
            final meals = _store.allMeals.where(isScanHistoryMeal).toList()
              ..sort((a, b) => b.date.compareTo(a.date));
            if (meals.isEmpty) {
              return const Center(
                child: Text('Your logged scans will appear here'),
              );
            }
            final today = DateUtils.dateOnly(DateTime.now());
            final yesterday = DateTime(today.year, today.month, today.day - 1);
            final labels = MaterialLocalizations.of(context);
            return ListView.separated(
              padding: const EdgeInsets.symmetric(
                horizontal: StitchTokens.pageMargin,
                vertical: StitchTokens.gutterMd,
              ),
              itemCount: meals.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: StitchTokens.gutterSm),
              itemBuilder: (context, index) {
                final meal = meals[index];
                final time = meal.date.toLocal();
                final day = DateUtils.dateOnly(time);
                final showDay =
                    index == 0 ||
                    !DateUtils.isSameDay(day, meals[index - 1].date.toLocal());
                final dateLabel = day == today
                    ? 'Today'
                    : (day == yesterday
                          ? 'Yesterday'
                          : labels.formatShortDate(day));
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showDay)
                      Padding(
                        padding: EdgeInsets.only(
                          top: index == 0 ? 0 : StitchTokens.gutterLg,
                          bottom: StitchTokens.gutterSm,
                        ),
                        child: Text(
                          dateLabel.toUpperCase(),
                          style: StitchTokens.labelSm.copyWith(
                            color: StitchTokens.onSurfaceVariant,
                          ),
                        ),
                      ),
                    StitchSurface(
                      color: day == today
                          ? StitchTokens.surfaceContainer
                          : StitchTokens.surfaceContainerLow,
                      radius: StitchTokens.radiusXl,
                      padding: const EdgeInsets.all(StitchTokens.gutterMd),
                      child: Row(
                        children: [
                          _thumbnail(meal.imagePath),
                          const SizedBox(width: StitchTokens.gutterMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(meal.name, style: StitchTokens.titleMd),
                                Text(
                                  '${labels.formatTimeOfDay(TimeOfDay.fromDateTime(time))} · ${meal.calories} kcal · ${meal.protein.round()}g P',
                                  style: StitchTokens.numberSm.copyWith(
                                    color: StitchTokens.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: StitchTokens.gutterXs),
                          FilledButton.tonal(
                            onPressed: _saving ? null : () => _relog(meal),
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  StitchTokens.surfaceContainerHigh,
                              foregroundColor: StitchTokens.primary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: StitchTokens.gutterSm,
                              ),
                              textStyle: StitchTokens.labelSm,
                            ),
                            child: const Text('Re-log'),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    ),
  );

  Widget _thumbnail(String? path) {
    const placeholder = ColoredBox(
      color: StitchTokens.surfaceContainerHigh,
      child: Icon(Icons.restaurant_rounded, color: StitchTokens.primary),
    );
    return ClipRRect(
      borderRadius: StitchTokens.borderLg,
      child: SizedBox.square(
        dimension: 48,
        child: path == null
            ? placeholder
            : Image.file(
                File(path),
                fit: BoxFit.cover,
                cacheWidth: 144,
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
