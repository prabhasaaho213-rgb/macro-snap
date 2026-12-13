import 'dart:math' as math;
import 'dart:ui' show BlurStyle, MaskFilter, PathMetric;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/weight_store.dart';

/// A small sparkline showing the trend and the latest weigh-in.
class WeightTrendChart extends StatefulWidget {
  const WeightTrendChart({
    super.key,
    required this.points,
    this.height = 64,
    this.color,
    this.animate = true,
  });

  final List<WeightEntry> points;
  final double height;
  final Color? color;

  /// Draws the line in when a trend first becomes available.
  final bool animate;

  @override
  State<WeightTrendChart> createState() => _WeightTrendChartState();
}

class _WeightTrendChartState extends State<WeightTrendChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _reveal = _controller.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );
  late _SparkPainter _painter = _createPainter();
  bool _hasTrend = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  _SparkPainter _createPainter() => _SparkPainter(
    points: widget.points,
    color: widget.color ?? MacroSnapTheme.neonCyan,
    reveal: _reveal,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _updateReveal();
  }

  @override
  void didUpdateWidget(WeightTrendChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.color != oldWidget.color ||
        !_sameVisiblePoints(oldWidget.points, widget.points)) {
      _painter = _createPainter();
    }
    _updateReveal();
  }

  void _updateReveal() {
    final hadTrend = _hasTrend;
    _hasTrend = widget.points.length >= 2;
    if (!_hasTrend) {
      if (hadTrend) _controller.reset();
    } else if (!widget.animate || _reduceMotion) {
      if (!_controller.isCompleted) _controller.value = 1;
    } else if (!hadTrend) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasTrend) return const SizedBox.shrink();
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, widget.height),
        painter: _painter,
      ),
    );
  }

  static bool _sameVisiblePoints(
    List<WeightEntry> first,
    List<WeightEntry> second,
  ) {
    if (identical(first, second)) return true;
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index].date != second[index].date ||
          first[index].kg != second[index].kg) {
        return false;
      }
    }
    return true;
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.points,
    required this.color,
    required this.reveal,
  }) : super(repaint: reveal);

  final List<WeightEntry> points;
  final Color color;
  final Animation<double> reveal;

  static const double _haloRadius = 6;
  static const double _glowExtent = 14;
  late final Paint _stroke = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  late final Paint _glow = Paint()
    ..color = color.withValues(alpha: 0.42)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5);
  late final Paint _halo = Paint()..color = color.withValues(alpha: 0.25);
  late final Paint _marker = Paint()..color = color;

  Size? _size;
  Path? _line;
  PathMetric? _metric;
  Offset _first = Offset.zero;
  Offset _last = Offset.zero;

  // The painter is kept across Home rebuilds and only lays out a new path
  // when the measurements or chart size change.
  void _layout(Size size) {
    _size = size;
    _line = null;
    _metric = null;
    if (size.isEmpty) return;

    final firstMs = points.first.date.millisecondsSinceEpoch;
    final spanMs = points.last.date.millisecondsSinceEpoch - firstMs;
    if (spanMs <= 0) return;

    // Give the moving marker room at both ends of the repaint boundary.
    final padX = math.min(_haloRadius + _glowExtent, size.width / 4);
    final padY = math.min(
      math.max(_glowExtent, size.height * 0.18),
      size.height / 3,
    );
    var minKg = points.first.kg;
    var maxKg = points.first.kg;
    for (final point in points) {
      minKg = math.min(minKg, point.kg);
      maxKg = math.max(maxKg, point.kg);
    }
    if (maxKg - minKg < 0.2) {
      minKg -= 0.5;
      maxKg += 0.5;
    }

    Offset at(WeightEntry point) {
      final time = (point.date.millisecondsSinceEpoch - firstMs) / spanMs;
      final ratio = (point.kg - minKg) / (maxKg - minKg);
      return Offset(
        padX + time * (size.width - 2 * padX),
        size.height - padY - ratio * (size.height - 2 * padY),
      );
    }

    _first = at(points.first);
    final line = Path()..moveTo(_first.dx, _first.dy);
    for (var index = 1; index < points.length; index++) {
      _last = at(points[index]);
      line.lineTo(_last.dx, _last.dy);
    }
    _line = line;
    _metric = line.computeMetrics().first;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final progress = reveal.value;
    if (progress <= 0) return;
    if (_size != size) _layout(size);
    final line = _line;
    final metric = _metric;
    if (line == null || metric == null) return;

    // Reveal by distance along the line, including unevenly spaced weigh-ins.
    final distance = metric.length * progress;
    final finished = progress >= 1;
    final visibleLine = finished ? line : metric.extractPath(0, distance);
    final endpoint = finished
        ? _last
        : metric.getTangentForOffset(distance)?.position ?? _first;

    // Paint a symmetric, blurred stroke so the blue line glows above and
    // below itself. A closed area fill made the old effect appear only below.
    canvas.drawPath(visibleLine, _glow);
    canvas.drawPath(visibleLine, _stroke);
    canvas.drawCircle(endpoint, _haloRadius, _halo);
    canvas.drawCircle(endpoint, 3.5, _marker);
  }

  @override
  bool shouldRepaint(_SparkPainter oldDelegate) => true;
}
