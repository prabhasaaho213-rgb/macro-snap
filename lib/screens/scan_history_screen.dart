import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'package:flutter/material.dart';

import '../models/meal_record.dart';
import '../services/meal_store.dart';
import '../services/scan_history_store.dart';
import 'package:uuid/uuid.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_widgets.dart';
import '../widgets/meal_photo.dart';
import 'recent_foods_screen.dart';

/// Older scans have no explicit source field. Photo scans retain their item
/// breakdown when available; before that schema, photo scans used UUIDs.
/// Barcode scans have always used a barcode-prefixed ID.
final RegExp _photoScanId = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  caseSensitive: false,
);
bool isScanHistoryMeal(MealRecord meal) =>
    meal.category != 'recent' && meal.category != 'Text meal' && meal.category != 'manual' && (meal.category == 'scan_history' ||
    meal.items.isNotEmpty ||
    meal.id.startsWith('barcode_') ||
    _photoScanId.hasMatch(meal.id));

/// Prefer the logged version of a scan when both versions are present.
List<MealRecord> mergeScanHistory(
  Iterable<MealRecord> saved, Iterable<MealRecord> logged,
) {
  final byId = <String, MealRecord>{
    for (final meal in saved) meal.id: meal,
    for (final meal in logged.where(isScanHistoryMeal)) meal.id: meal,
  };
  return byId.values.toList()..sort((a, b) => b.date.compareTo(a.date));
}

class ScanHistoryScreen extends StatefulWidget {
  const ScanHistoryScreen({super.key});

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryState();
}

class _ScanHistoryState extends State<ScanHistoryScreen> {
  final _store = MealStore.instance;
  late final Future<List<MealRecord>> _loaded = _load();

  Future<List<MealRecord>> _load() async {
    await _store.load();
    return ScanHistoryStore.load();
  }
  bool _saving = false;

  Future<void> _relog(MealRecord meal) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      await _store.add(
        MealRecord(
          id: const Uuid().v4(),
          date: now,
          name: meal.name,
          category: 'recent',
          calories: meal.calories,
          protein: meal.protein,
          carbs: meal.carbs,
          fats: meal.fats,
          fiber: meal.fiber,
          serving: meal.serving,
          items: meal.items,
          servingGrams: meal.servingGrams,
          tastiness: meal.tastiness,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: LocalizedPhrase(AppPhrase.uiPhrasecda46eabe3b7, [meal.name.toString()])),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: LocalizedText(AppText.uiCouldNotSaveMealPleaseTryAgainbee054),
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
      title: const LocalizedText(AppText.uiScanHistoryfdd344, style: StitchTokens.headlineMd),
      actions: [
        FutureBuilder<List<MealRecord>>(
          future: _loaded,
          builder: (context, snapshot) => ListenableBuilder(
            listenable: _store.changeNotifier,
            builder: (context, _) => Center(
              child: LocalizedPhrase(AppPhrase.uiPhrase421c5425cb21,
                [mergeScanHistory(snapshot.data ?? [], _store.allMeals).length.toString()],
                style: StitchTokens.numberSm.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: appLabel(context, AppText.uiLabel3d6bd917e41a),
          icon: const Icon(Icons.star_outline),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const RecentFoodsScreen()),
          ),
        ),
      ],
    ),
    body: FutureBuilder<List<MealRecord>>(
      future: _loaded,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: LocalizedText(AppText.uiCouldNotLoadHistoryc4dfa2));
        }
        return ListenableBuilder(
          listenable: _store.changeNotifier,
          builder: (context, _) {
            // Saved scans take the same ID as their first log entry. Prefer
            // the logged record when present so the history shows final edits.
            final meals = mergeScanHistory(snapshot.data ?? [], _store.allMeals);
            if (meals.isEmpty) {
              return const Center(
                child: LocalizedText(AppText.uiYourLoggedScansWillAppearHere678b5e),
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
                      color: StitchTokens.cardSurface,
                      borderColor: day == today
                          ? StitchTokens.emberOrange
                          : StitchTokens.outlineVariant,
                      radius: StitchTokens.radiusXl,
                      padding: const EdgeInsets.all(StitchTokens.gutterMd),
                      child: Row(
                        children: [
                          _thumbnail(meal),
                          const SizedBox(width: StitchTokens.gutterMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(meal.name, style: StitchTokens.titleMd),
                                if (meal.items.length > 1)
                                  Text(
                                    meal.items.map((item) => item.name).join(', '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: StitchTokens.bodyMd.copyWith(
                                      color: StitchTokens.onSurfaceVariant,
                                    ),
                                  ),
                                LocalizedPhrase(AppPhrase.uiPhrasebb11f0797dcb, [(labels.formatTimeOfDay(TimeOfDay.fromDateTime(time))).toString(), meal.calories.toString(), (meal.protein.round()).toString()],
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
                            child: const LocalizedText(AppText.uiReLogc33535),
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

  Widget _thumbnail(MealRecord meal) {
    const placeholder = ColoredBox(
      color: StitchTokens.surfaceContainerHigh,
      child: Icon(Icons.restaurant_rounded, color: StitchTokens.primary),
    );
    return MealPhoto(
      meal: meal,
      size: 48,
      radius: StitchTokens.radiusLg,
      fallback: SizedBox.square(dimension: 48, child: placeholder),
    );
  }
}
