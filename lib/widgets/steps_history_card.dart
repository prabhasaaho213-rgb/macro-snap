import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../services/calorie_estimate.dart';
import '../ui/stitch/stitch_tokens.dart';

/// The seven-day activity chart and day details from the Stitch Health design.
/// Missing days remain unknown; they are never presented as zero-step days.
class StepsHistoryCard extends StatefulWidget {
  const StepsHistoryCard({
    super.key,
    required this.days,
    required this.goal,
    required this.todaySteps,
    this.weightKg,
    this.now,
  });

  final Map<String, int> days;
  final int goal;
  final int? todaySteps;
  final double? weightKg;
  final DateTime? now;

  @override
  State<StepsHistoryCard> createState() => _StepsHistoryCardState();
}

class _StepsHistoryCardState extends State<StepsHistoryCard> {
  int _week = 0;
  int? _selected;

  DateTime get _today {
    final now = widget.now ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime _day(int index) =>
      DateTime(_today.year, _today.month, _today.day - _week * 7 - 6 + index);

  String _key(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  int? _steps(DateTime date) {
    final stored = widget.days[_key(date)];
    if (_key(date) == _key(_today) && widget.todaySteps != null) {
      return math.max(widget.todaySteps!, stored ?? 0);
    }
    return stored;
  }

  bool _hasEarlierWeek() {
    final end = _day(0);
    return _week < 4 &&
        widget.days.keys.any((key) => key.compareTo(_key(end)) < 0);
  }

  void _move(int direction) {
    setState(() {
      _week += direction;
      _selected = _week == 0 ? null : 6;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final locale = Localizations.localeOf(context).toLanguageTag();
    final number = NumberFormat.decimalPattern(locale);
    final weekday = DateFormat.E(locale);
    final dateFormat = DateFormat.MMMEd(locale);
    final values = [for (var i = 0; i < 7; i++) _steps(_day(i))];
    final recorded = values.whereType<int>().toList();
    final average = recorded.isEmpty
        ? null
        : (recorded.reduce((a, b) => a + b) / recorded.length).round();
    final maxSteps = math.max(widget.goal, recorded.fold<int>(0, math.max));
    final selected = _selected ?? (_week == 0 && values[5] != null ? 5 : 6);
    final selectedDate = _day(selected);
    final selectedSteps = values[selected];
    final isToday = _key(selectedDate) == _key(_today);
    final yesterday = DateTime(_today.year, _today.month, _today.day - 1);
    final datePrefix = isToday
        ? '${l10n.stepsHistoryToday} · '
        : _key(selectedDate) == _key(yesterday)
        ? '${l10n.stepsHistoryYesterday} · '
        : '';
    final kcal = selectedSteps == null
        ? null
        : selectedSteps == 0
        ? 0
        : CalorieEstimate.activeKcal(
            steps: selectedSteps,
            weightKg: widget.weightKg,
          );
    final weekLabel = _week == 0
        ? l10n.stepsHistoryLastSevenDays
        : '${DateFormat.MMMd(locale).format(_day(0))} – '
              '${DateFormat.MMMd(locale).format(_day(6))}';
    final listIndices = [
      for (var i = 4; i >= 0; i--)
        if (values[i] != null) i,
    ].take(3).toList();

    return Container(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      decoration: BoxDecoration(
        color: StitchTokens.surfaceContainerLow,
        borderRadius: StitchTokens.borderXl,
        border: Border.all(color: StitchTokens.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.stepsHistoryTitle, style: StitchTokens.titleLg),
                  const SizedBox(height: 4),
                  Text(
                    average == null
                        ? l10n.stepsHistoryNoRecordedDays
                        : l10n.stepsHistoryAverage(number.format(average)),
                    style: StitchTokens.monoSm.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Container(
                decoration: const BoxDecoration(
                  color: StitchTokens.surfaceContainerHigh,
                  borderRadius: BorderRadius.all(Radius.circular(32)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: l10n.stepsHistoryPreviousWeek,
                      onPressed: _hasEarlierWeek() ? () => _move(1) : null,
                      icon: const Icon(Icons.chevron_left_rounded, size: 20),
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                    Flexible(
                      child: Text(
                        weekLabel,
                        textAlign: TextAlign.center,
                        style: StitchTokens.labelSm,
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.stepsHistoryNextWeek,
                      onPressed: _week > 0 ? () => _move(-1) : null,
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 40,
                      ),
                      padding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Semantics(
                    selected: selected == i,
                    label:
                        '${dateFormat.format(_day(i))}, '
                        '${values[i] == null ? l10n.stepsHistoryNoRecordedSteps : l10n.stepsHistoryCount(number.format(values[i]))}',
                    button: true,
                    child: InkWell(
                      key: ValueKey('steps-day-${_key(_day(i))}'),
                      onTap: () => setState(() => _selected = i),
                      borderRadius: StitchTokens.borderMd,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 88,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                widthFactor: 0.65,
                                heightFactor:
                                    values[i] == null || values[i] == 0
                                    ? 0
                                    : (values[i]! / math.max(1, maxSteps))
                                          .clamp(0.18, 1.0),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: selected == i
                                        ? StitchTokens.emberOrange
                                        : (values[i] ?? 0) >= widget.goal
                                        ? StitchTokens.success
                                        : StitchTokens.secondary.withValues(
                                            alpha: 0.7,
                                          ),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(8),
                                    ),
                                    border: selected == i
                                        ? Border.all(
                                            color: StitchTokens.onSurface,
                                            width: 1.5,
                                          )
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ExcludeSemantics(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                weekday.format(_day(i)),
                                style: StitchTokens.labelSm.copyWith(
                                  color: selected == i
                                      ? StitchTokens.onSurface
                                      : StitchTokens.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: StitchTokens.cardSurface,
              borderRadius: StitchTokens.borderLg,
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 4,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$datePrefix${dateFormat.format(selectedDate)}',
                      style: StitchTokens.titleMd,
                    ),
                    Text(
                      selectedSteps == null
                          ? l10n.stepsHistoryNoRecordedSteps
                          : l10n.stepsHistorySummary(
                              number.format(
                                (selectedSteps / math.max(1, widget.goal) * 100)
                                    .round(),
                              ),
                              number.format(widget.goal),
                              number.format(kcal ?? 0),
                            ),
                      style: StitchTokens.bodyMd.copyWith(
                        color: StitchTokens.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                Text(
                  selectedSteps == null ? '—' : number.format(selectedSteps),
                  style: StitchTokens.monoLg.copyWith(
                    color: StitchTokens.emberOrange,
                  ),
                ),
              ],
            ),
          ),
          if (listIndices.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (var n = 0; n < listIndices.length; n++) ...[
              if (n > 0)
                const Divider(height: 1, color: StitchTokens.outlineVariant),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      dateFormat.format(_day(listIndices[n])),
                      style: StitchTokens.bodyMd,
                    ),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (values[listIndices[n]]! >= widget.goal)
                          Text(
                            l10n.stepsHistoryGoalHit,
                            style: StitchTokens.labelSm.copyWith(
                              color: StitchTokens.success,
                            ),
                          ),
                        Text(
                          l10n.stepsHistoryCount(
                            number.format(values[listIndices[n]]),
                          ),
                          style: StitchTokens.monoSm.copyWith(
                            color: values[listIndices[n]]! >= widget.goal
                                ? StitchTokens.success
                                : StitchTokens.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
