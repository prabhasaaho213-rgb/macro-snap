import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_snap/services/weight_store.dart';
import 'package:macro_snap/widgets/weight_trend_chart.dart';

void main() {
  final points = [
    WeightEntry(date: DateTime(2026, 1, 1), kg: 70),
    WeightEntry(date: DateTime(2026, 1, 3), kg: 70),
  ];
  final canvas = find.descendant(
    of: find.byType(WeightTrendChart),
    matching: find.byType(CustomPaint),
  );

  Widget chart(List<WeightEntry> readings, {bool reduceMotion = false}) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Center(
            child: SizedBox(
              width: 120,
              child: WeightTrendChart(points: readings),
            ),
          ),
        ),
      );

  PaintPattern markerAt(double x) => paints
    ..circle(x: x, y: 32, radius: 6)
    ..circle(x: x, y: 32, radius: 3.5);

  testWidgets('the marker advances using the same painter across frames', (
    tester,
  ) async {
    await tester.pumpWidget(chart(points));
    final painter = tester.widget<CustomPaint>(canvas).painter;
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.widget<CustomPaint>(canvas).painter, same(painter));
    expect(
      canvas,
      paints
        ..path(
          includes: [const Offset(20, 32)],
          excludes: [const Offset(108, 32)],
        )
        ..circle(radius: 6)
        ..circle(radius: 3.5),
    );

    await tester.pumpWidget(chart([...points]));
    await tester.pump(const Duration(milliseconds: 367));
    expect(tester.widget<CustomPaint>(canvas).painter, same(painter));
    expect(canvas, markerAt(100));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion shows the complete trend on its first frame', (
    tester,
  ) async {
    await tester.pumpWidget(chart(points, reduceMotion: true));
    expect(canvas, markerAt(100));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
