import 'package:flutter/material.dart';
import '../models/habit.dart' show Habit, dateKey;
import '../ui/stitch/stitch_tokens.dart';

/// A monthly habit calendar styled to the Stitch consistency-map design.
///
/// Shows one month at a time with ◀ ▶ arrows to navigate; each day cell is
/// tinted by how many habits were completed that day (intensity scales with
/// the highest single-day count in the shown month).
class ConsistencyMap extends StatefulWidget {
  final List<Habit> habits;
  final void Function(DateTime date, int count, List<String> habitNames)?
  onCellTap;

  const ConsistencyMap({super.key, required this.habits, this.onCellTap});

  @override
  State<ConsistencyMap> createState() => _ConsistencyMapState();
}

class _ConsistencyMapState extends State<ConsistencyMap> {
  /// The month currently shown (day component is always 1).
  late DateTime _shownMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _shownMonth = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _shownMonth = DateTime(_shownMonth.year, _shownMonth.month + delta);
    });
  }

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _shownMonth.year == now.year && _shownMonth.month == now.month;
  }

  /// The oldest month worth showing: one before the first recorded
  /// completion, or a year back when nothing has been completed yet.
  ///
  /// The back arrow used to have no floor at all — one tap at a time you
  /// could walk the calendar into 1900 and never find the way home.
  DateTime get _earliestMonth {
    DateTime? earliest;
    for (final h in widget.habits) {
      for (final key in h.completedDates) {
        final d = DateTime.tryParse(key);
        if (d != null && (earliest == null || d.isBefore(earliest))) {
          earliest = d;
        }
      }
    }
    final now = DateTime.now();
    final anchor = earliest ?? DateTime(now.year, now.month - 12);
    return DateTime(anchor.year, anchor.month - 1);
  }

  bool get _isEarliestMonth => !_shownMonth.isAfter(_earliestMonth);

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final shownYear = _shownMonth.year;
    final shownMonth = _shownMonth.month;
    final daysInMonth = DateTime(shownYear, shownMonth + 1, 0).day;
    final firstWeekday = DateTime(shownYear, shownMonth, 1).weekday;

    // Leading empty cells so day 1 lands on the correct weekday column.
    final leading = (firstWeekday - 1) % 7;
    final trailing = (7 - ((leading + daysInMonth) % 7)) % 7;
    final totalCells = leading + daysInMonth + trailing;

    // Build a map of dateKey → completion count across all habits.
    final Map<String, int> dailyCount = {};
    int maxCount = 0;
    for (final h in widget.habits) {
      for (final key in h.completedDates) {
        dailyCount[key] = (dailyCount[key] ?? 0) + 1;
        if (dailyCount[key]! > maxCount) maxCount = dailyCount[key]!;
      }
    }
    if (maxCount < 1) maxCount = 1;

    const cellSize = 16.0;
    const cellGap = 4.0;
    final emptyCell = StitchTokens.surfaceContainerHighest;
    final activeDays = dailyCount.keys.where((key) {
      final date = DateTime.tryParse(key);
      return date != null && date.year == shownYear && date.month == shownMonth;
    }).length;

    Color cellColor(DateTime date) {
      final key = dateKey(date);
      final count = dailyCount[key] ?? 0;
      if (count == 0) return emptyCell;
      final intensity = count / maxCount;
      final alpha = intensity <= 1 / 3
          ? 0.3
          : intensity <= 2 / 3
          ? 0.6
          : 1.0;
      return StitchTokens.success.withValues(alpha: alpha);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title and month navigation match the Stitch card header.
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Consistency map',
              style: StitchTokens.titleLg.copyWith(
                color: StitchTokens.onSurface,
              ),
            ),
            Row(
              children: [
                _navButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Previous month',
                  onTap: _isEarliestMonth ? null : () => _shiftMonth(-1),
                ),
                const SizedBox(width: StitchTokens.gutterXs),
                _navButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: 'Next month',
                  onTap: _isCurrentMonth ? null : () => _shiftMonth(1),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterXs),
        Text(
          '${_monthName(shownMonth)} $shownYear',
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StitchTokens.gutterMd),
        if (widget.habits.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(
              vertical: StitchTokens.gutterXl,
            ),
            child: Center(
              child: Text(
                'Create habits to see your consistency map',
                style: StitchTokens.bodyMd.copyWith(
                  color: StitchTokens.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          Center(
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(7, (i) {
                    return SizedBox(
                      width: cellSize + cellGap,
                      child: Text(
                        _weekdayAbbr(i),
                        textAlign: TextAlign.center,
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: StitchTokens.gutterXs),
                ...List.generate(totalCells ~/ 7, (rowIndex) {
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: rowIndex == (totalCells ~/ 7) - 1 ? 0 : cellGap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(7, (colIndex) {
                        final cell = rowIndex * 7 + colIndex;
                        final day = cell - leading + 1;
                        final isThisMonth = day >= 1 && day <= daysInMonth;
                        final date = DateTime(shownYear, shownMonth, day);
                        final isToday =
                            isThisMonth &&
                            date.year == today.year &&
                            date.month == today.month &&
                            date.day == today.day;
                        final isFuture = date.isAfter(today);

                        if (!isThisMonth) {
                          return const SizedBox(
                            width: cellSize + cellGap,
                            height: cellSize,
                          );
                        }

                        final count = dailyCount[dateKey(date)] ?? 0;
                        final names = widget.habits
                            .where((h) => h.isCompleted(date))
                            .map((h) => h.emoji + h.name)
                            .toList();

                        return Padding(
                          padding: EdgeInsets.only(
                            right: colIndex == 6 ? 0 : cellGap,
                          ),
                          child: Tooltip(
                            message:
                                '${date.day}/${date.month}/${date.year}: $count/'
                                '${widget.habits.length} habit'
                                '${widget.habits.length == 1 ? '' : 's'}',
                            child: GestureDetector(
                              onTap: isFuture
                                  ? null
                                  : () => widget.onCellTap?.call(
                                      date,
                                      count,
                                      names,
                                    ),
                              child: Container(
                                width: cellSize,
                                height: cellSize,
                                decoration: BoxDecoration(
                                  color: cellColor(date),
                                  borderRadius: StitchTokens.borderSm,
                                  border: isToday
                                      ? Border.all(
                                          color: StitchTokens.emberOrange,
                                          width: 2,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  );
                }),
              ],
            ),
          ),
        const SizedBox(height: StitchTokens.gutterLg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$activeDays active days',
              style: StitchTokens.monoSm.copyWith(
                color: StitchTokens.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: StitchTokens.gutterSm),
            Flexible(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Less',
                    style: StitchTokens.labelSm.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: StitchTokens.gutterXs),
                  ...[
                    emptyCell,
                    StitchTokens.success.withValues(alpha: 0.3),
                    StitchTokens.success.withValues(alpha: 0.6),
                    StitchTokens.success,
                  ].asMap().entries.map((entry) {
                    final index = entry.key;
                    final color = entry.value;
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index == 3 ? 0 : StitchTokens.gutterXs,
                      ),
                      child: Container(
                        width: cellSize - 4,
                        height: cellSize - 4,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: StitchTokens.borderSm,
                        ),
                      ),
                    );
                  }),
                  const SizedBox(width: StitchTokens.gutterXs),
                  Text(
                    'More',
                    style: StitchTokens.labelSm.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _navButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(StitchTokens.radiusFull),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: StitchTokens.surfaceContainer,
            borderRadius: StitchTokens.borderMd,
          ),
          child: Icon(
            icon,
            size: 20,
            color: onTap == null
                ? StitchTokens.onSurfaceVariant
                : StitchTokens.onSurface,
          ),
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return months[(month - 1).clamp(0, 11)];
  }

  String _weekdayAbbr(int index) {
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return labels[index.clamp(0, 6)];
  }
}
