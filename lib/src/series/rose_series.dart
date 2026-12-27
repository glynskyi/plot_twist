import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Bars that stand around the centre of a polar chart: a rose chart, or a
/// column chart bent into a circle.
///
/// ```dart
/// PolarChart(
///   angle: const ChartScale.band(labels: ['N', 'E', 'S', 'W']),
///   children: [const ChartPolarGrid(), RoseSeries(data: ChartData.fromValues([4, 9, 6, 2]))],
/// )
/// ```
///
/// The x of a row is on the angle scale: its bar is centred there and
/// [widthFactor] × [step] wide. The value of a row is on the radius scale:
/// the bar reaches from [baseline], or from the value in [baseColumn], out
/// to it. A value beyond the radius scale stops at its end. On a band scale
/// the first bar is centred on the start angle of the chart.
///
/// Stacked: give the upper series a [baseColumn] holding the top of the
/// series below (see `ChartData.stacked`). `ChartDataLabels` writes beyond
/// the end of each bar, and `ChartCrosshair.point()` with a `ChartTooltip`
/// follows the pointer.
class RoseSeries extends StatelessWidget {
  /// Creates a rose series.
  const RoseSeries({
    super.key,
    required this.data,
    this.column = 0,
    this.baseColumn,
    this.baseline = 0,
    this.id,
    this.label,
    this.color,
    this.colorOf,
    this.widthFactor = 1,
    this.step,
    this.gap = 0,
    this.cornerRadius = 0,
    this.visible = true,
    this.isolate = true,
  });

  /// The data to plot: one bar per row.
  final ChartData data;

  /// The value column holding the end of each bar.
  final int column;

  /// The value column holding the start of each bar; null uses [baseline].
  final int? baseColumn;

  /// The value bars start from when [baseColumn] is null.
  final double baseline;

  /// Identifier of the series.
  final Object? id;

  /// Name of the series, for legends and tooltips.
  final String? label;

  /// Bar colour. Defaults to the colour the palette of the chart theme has
  /// for the place of the series in the chart.
  final Color? color;

  /// Per-bar colour; return null to use [color].
  final ChartBarColor? colorOf;

  /// Width of a bar as a fraction of [step]. The default of 1 lets
  /// neighbours touch; a [gap] then separates them.
  final double widthFactor;

  /// Distance between two bars in data units. Defaults to the distance
  /// between the first two rows, or to 1.
  final double? step;

  /// Space between two bars that touch, in logical pixels. It is the same at
  /// every distance from the centre.
  final double gap;

  /// Radius of the corners of each bar, in logical pixels.
  final double cornerRadius;

  /// Whether the series is shown; a hidden series stays listed for legends.
  final bool visible;

  /// Whether the series paints into its own compositing layer.
  final bool isolate;

  @override
  Widget build(BuildContext context) {
    return ChartPaint(
      id: id,
      label: label,
      color: color,
      visible: visible,
      clip: false,
      isolate: isolate,
      painter: RoseSeriesPainter(
        data: data,
        polar: ChartPolarScope.of(context),
        column: column,
        baseColumn: baseColumn,
        baseline: baseline,
        color: color,
        colorOf: colorOf,
        widthFactor: widthFactor,
        step: step,
        gap: gap,
        cornerRadius: cornerRadius,
      ),
    );
  }
}

/// Paints a [RoseSeries]. Built entirely on the public [ChartSeriesPainter]
/// contract.
class RoseSeriesPainter extends ChartSeriesPainter {
  /// Creates a rose painter.
  RoseSeriesPainter({
    required this.data,
    required ChartPolar polar,
    this.column = 0,
    this.baseColumn,
    this.baseline = 0,
    this.color,
    this.colorOf,
    this.widthFactor = 1,
    this.step,
    this.gap = 0,
    this.cornerRadius = 0,
  }) : _polar = polar,
       super(data: data, xScale: polar.angleScale, yScale: polar.radiusScale);

  /// The data to plot.
  final ChartData data;

  final ChartPolar _polar;

  @override
  ChartPolar get polar => _polar;

  /// The value column holding the end of each bar.
  final int column;

  /// The value column holding the start of each bar.
  final int? baseColumn;

  /// The value bars start from.
  final double baseline;

  /// Bar colour; null uses `ChartPaintContext.seriesColor`.
  final Color? color;

  /// Per-bar colour.
  final ChartBarColor? colorOf;

  /// Width of a bar as a fraction of the step.
  final double widthFactor;

  /// Distance between two bars in data units.
  final double? step;

  /// Space between two bars that touch, in logical pixels.
  final double gap;

  /// Corner radius in logical pixels.
  final double cornerRadius;

  double get _step {
    final double? s = step;
    if (s != null) return s;
    if (data.length >= 2 && data.isSorted) {
      final double d = data.x(1) - data.x(0);
      if (d > 0) return d;
    }
    return 1;
  }

  double get _half => _step * widthFactor / 2;

  double _base(int i) {
    final int? c = baseColumn;
    return c == null ? baseline : data.value(i, c);
  }

  @override
  bool shouldRepaint(RoseSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate._polar != _polar ||
      oldDelegate.column != column ||
      oldDelegate.baseColumn != baseColumn ||
      oldDelegate.baseline != baseline ||
      oldDelegate.color != color ||
      oldDelegate.colorOf != colorOf ||
      oldDelegate.widthFactor != widthFactor ||
      oldDelegate.step != step ||
      oldDelegate.gap != gap ||
      oldDelegate.cornerRadius != cornerRadius;

  @override
  bool shouldRescale(RoseSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      oldDelegate.baseColumn != baseColumn ||
      oldDelegate.baseline != baseline ||
      oldDelegate.widthFactor != widthFactor ||
      oldDelegate.step != step;

  /// The rows are on the angle scale, as wide as their bars, and the values
  /// on the radius scale.
  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) {
    if (data.isEmpty) return null;
    ChartRange? value = data.valueExtent(column: column, within: yWindow);
    final int? base = baseColumn;
    if (base == null) {
      if (yWindow?.contains(baseline) ?? true) value = value?.include(baseline);
    } else {
      value = ChartRange.merge(value, data.valueExtent(column: base, within: yWindow));
    }
    final ChartRange? rows = data.xExtent;
    final double half = _half;
    return ChartDataBounds(
      x: rows == null ? null : ChartRange(rows.min - half, rows.max + half),
      y: value,
    );
  }

  bool _has(ChartView view) =>
      data.isNotEmpty && view.scales.containsKey(xScale) && view.scales.containsKey(yScale);

  // Calls [visit] with the bar of every row that has one, until it returns
  // false.
  void _bars(ChartView view, bool Function(int index, ChartSector sector) visit) {
    if (!_has(view)) return;
    final ChartPolarView circle = _polar.resolve(view);
    if (!(circle.radius > 0)) return;
    final double half = _half;
    final double length = circle.radius - circle.innerRadius;
    for (int i = 0; i < data.length; i++) {
      final double value = data.value(i, column);
      final double base = _base(i);
      if (!value.isFinite || !base.isFinite) continue;
      // What lies beyond the radius scale is cut off at its ends.
      final double r0 = circle.innerRadius + length * circle.radiusFraction(base).clamp(0.0, 1.0);
      final double r1 = circle.innerRadius + length * circle.radiusFraction(value).clamp(0.0, 1.0);
      if (r0 == r1) continue;
      final double start = circle.angleOf(data.x(i) - half);
      final ChartSector sector = ChartSector(
        center: circle.center,
        innerRadius: math.min(r0, r1),
        outerRadius: math.max(r0, r1),
        startAngle: start,
        sweepAngle: circle.angleOf(data.x(i) + half) - start,
      );
      if (sector.sweepAngle == 0) continue;
      if (!visit(i, sector)) return;
    }
  }

  ChartHit _hitOf(int i, ChartSector sector, double distance) {
    final double value = data.value(i, column);
    final double base = _base(i);
    return ChartHit(
      x: data.x(i),
      y: value,
      // Where the value is drawn: the middle of the end of the bar, which is
      // its inner edge for a value below its base.
      position: sector.pointAt(
        sector.middleAngle,
        value >= base ? sector.outerRadius : sector.innerRadius,
      ),
      distance: distance,
      index: i,
      sector: sector,
      base: base,
      share: data.shareAt(i, column: column),
      color: colorOf?.call(i, data.x(i), value),
    );
  }

  /// Finds the bar at the position of a query, or the nearest one within its
  /// `maxDistance`. A rose answers `ChartHitMode.nearest` only.
  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    if (query.mode != ChartHitMode.nearest) return;
    ChartHit? best;
    _bars(query.view, (int i, ChartSector sector) {
      final double distance = sector.distanceTo(query.position);
      if (distance <= query.maxDistance && (best == null || distance < best!.distance)) {
        best = _hitOf(i, sector, distance);
      }
      return true;
    });
    if (best != null) hits.add(best!);
  }

  @override
  void visitMarks(ChartView view, bool Function(ChartHit mark) visit) {
    _bars(view, (int i, ChartSector sector) => visit(_hitOf(i, sector, 0)));
  }

  @override
  void paint(ChartPaintContext context) {
    final Paint paint = Paint()..style = PaintingStyle.fill;
    final Color color = this.color ?? context.seriesColor;
    _bars(context.view, (int i, ChartSector sector) {
      paint.color = colorOf?.call(i, data.x(i), data.value(i, column)) ?? color;
      context.canvas.drawPath(
        sector.toPath(gap: gap, cornerRadius: math.max(0, cornerRadius)),
        paint,
      );
      return true;
    });
  }
}
