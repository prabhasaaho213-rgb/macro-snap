import 'dart:math';

/// A health record used only when the platform aggregate is unavailable.
class HealthInterval {
  final String source;
  final DateTime start;
  final DateTime end;
  final double value;
  const HealthInterval(this.source, this.start, this.end, this.value);
}

/// Sums non-overlapping activity across sources. During overlapping intervals
/// use the largest source rate to avoid counting the same activity twice.
/// Records without duration are treated as one-millisecond intervals.
double aggregateHealthIntervals(
  Iterable<HealthInterval> records, {
  required DateTime start,
  required DateTime end,
}) {
  final lower = start.millisecondsSinceEpoch;
  final upper = end.millisecondsSinceEpoch;
  if (upper <= lower) return 0;
  final events = <(int, String, double)>[];
  for (final record in records) {
    if (!record.value.isFinite || record.value <= 0) continue;
    final a = record.start.millisecondsSinceEpoch;
    final b = max(a + 1, record.end.millisecondsSinceEpoch);
    final left = max(a, lower);
    final right = min(b, upper);
    if (right <= left) continue;
    final rate = record.value / (b - a);
    events.add((left, record.source, rate));
    events.add((right, record.source, -rate));
  }
  events.sort((a, b) => a.$1.compareTo(b.$1));
  final rates = <String, double>{};
  var previous = lower;
  var total = 0.0;
  for (final event in events) {
    if (event.$1 > previous && rates.isNotEmpty) {
      total += (event.$1 - previous) * rates.values.reduce(max);
    }
    rates.update(
      event.$2,
      (v) => max(0.0, v + event.$3),
      ifAbsent: () => max(0.0, event.$3),
    );
    previous = event.$1;
  }
  return total;
}
