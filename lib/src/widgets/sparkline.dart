import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Which values of a [Sparkline] have a dot.
enum SparklinePoints {
  /// No value has a dot.
  none,

  /// The last value has a dot: where the line has got to.
  last,

  /// The lowest and the highest value have a dot each.
  extremes,

  /// Every value has a dot.
  all,
}

/// A small chart of a list of values, without axes: a sparkline.
///
/// It is for a cell of a table, a row of a list or a tile of a dashboard,
/// where a chart says how a number got to where it is:
///
/// ```dart
/// SizedBox(
///   width: 96,
///   height: 28,
///   child: Sparkline(lastWeek, fill: true, points: SparklinePoints.last),
/// )
/// ```
///
/// A sparkline fills the box it is given. Where it is given none it is 80
/// logical pixels wide and 24 high. The values stand at equal distances from
/// the left edge to the right one, and a value of NaN leaves a gap. Under a
/// right-to-left `Directionality` the first value is at the right edge, as
/// a `Chart` is mirrored there.
///
/// It is a `Chart` with one series and nothing else: no gesture recognizer,
/// no ticker and no compositing layer of its own, so hundreds of them in a
/// list scroll cheaply. For a tooltip, a second series or anything else a
/// chart can have, write the `Chart` yourself.
///
/// [Sparkline.bars] draws a bar for each value instead of a line.
class Sparkline extends StatefulWidget {
  /// Creates a sparkline that joins [values] with a line.
  const Sparkline(
    this.values, {
    super.key,
    this.color,
    this.width = 1.5,
    this.fill = false,
    this.fillColor,
    this.curve = LineCurve.linear,
    this.points = SparklinePoints.none,
    this.pointRadius = 2,
    this.baseline,
    this.range = const FitDataRange(padding: 0.1),
    this.semanticLabel,
  }) : assert(width >= 0, 'The width of a line is not negative'),
       assert(pointRadius >= 0, 'The radius of a dot is not negative'),
       negativeColor = null,
       _bars = false;

  /// Creates a sparkline with a bar for each of [values]. The bars grow from
  /// [baseline], or from zero without one.
  const Sparkline.bars(
    this.values, {
    super.key,
    this.color,
    this.negativeColor,
    this.baseline,
    this.range = const FitDataRange(padding: 0.1, includeZero: true),
    this.semanticLabel,
  }) : width = 0,
       fill = false,
       fillColor = null,
       curve = LineCurve.linear,
       points = SparklinePoints.none,
       pointRadius = 0,
       _bars = true;

  /// The values, from the first on the left to the last on the right, or
  /// from the right to the left in a right-to-left app. A value of NaN is a
  /// gap in the line, or a missing bar.
  final List<double> values;

  /// The colour of the line, of its dots and of the bars. Defaults to the
  /// first colour of the palette of the chart theme.
  final Color? color;

  /// The colour of the bars of [Sparkline.bars] whose value is below the
  /// [baseline]: the losses among the wins. Defaults to [color].
  final Color? negativeColor;

  /// The width of the line in logical pixels.
  final double width;

  /// Whether the area below the line is filled, with [color] at an opacity
  /// of 12% unless there is a [fillColor]. With a [baseline] the area
  /// between the line and the baseline is filled instead.
  final bool fill;

  /// The colour the area below the line is filled with. Giving one fills the
  /// area, whatever [fill] says.
  final Color? fillColor;

  /// How the values are joined.
  final LineCurve curve;

  /// Which values have a dot.
  final SparklinePoints points;

  /// The radius of a dot in logical pixels. A sparkline with dots keeps
  /// this much room free at its edges, so that a dot on the last value is
  /// whole.
  final double pointRadius;

  /// A value to compare the others with, such as zero or a target. A thin
  /// level line is drawn at it and the range makes room for it. The bars of
  /// [Sparkline.bars] grow from it.
  final double? baseline;

  /// The range of values the height of the sparkline stands for. Defaults to
  /// the range of [values] with a tenth of it free above and below; the
  /// default of [Sparkline.bars] reaches to zero as well. Sparklines that
  /// are to be compared need one range, such as a `FixedRange`.
  final ChartRangePolicy range;

  /// A description of the sparkline for assistive technologies.
  final String? semanticLabel;

  final bool _bars;

  @override
  State<Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<Sparkline> {
  // The size of a sparkline that is given no box.
  static const Size _size = Size(80, 24);

  late final ChartData _data;

  // The values that have a dot.
  late final ChartData _dots;

  @override
  void initState() {
    super.initState();
    _data = ChartData.fromValues(widget.values);
    final (List<double> xs, List<double> ys) = _dotted();
    _dots = ChartData.fromXY(xs, ys);
  }

  @override
  void didUpdateWidget(Sparkline oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Compared with what is drawn, so that a list which was changed in place
    // is noticed as well.
    final bool changed = !_shows(widget.values);
    if (changed) {
      _data.replaceAll(<double>[
        for (int i = 0; i < widget.values.length; i++) i.toDouble(),
      ], widget.values);
    }
    if (changed || oldWidget.points != widget.points || oldWidget._bars != widget._bars) {
      final (List<double> xs, List<double> ys) = _dotted();
      _dots.replaceAll(xs, ys);
    }
  }

  @override
  void dispose() {
    _data.dispose();
    _dots.dispose();
    super.dispose();
  }

  // Whether [values] are what the data holds. Two missing values are equal.
  bool _shows(List<double> values) {
    if (values.length != _data.length) return false;
    for (int i = 0; i < values.length; i++) {
      final double shown = _data.y(i);
      if (values[i] != shown && !(values[i].isNaN && shown.isNaN)) return false;
    }
    return true;
  }

  // The positions and the values of the dots, from left to right.
  (List<double>, List<double>) _dotted() {
    final List<double> values = widget.values;
    final List<int> rows = <int>[];
    if (!widget._bars) {
      switch (widget.points) {
        case SparklinePoints.none:
          break;
        case SparklinePoints.all:
          for (int i = 0; i < values.length; i++) {
            if (values[i].isFinite) rows.add(i);
          }
        case SparklinePoints.last:
          final int last = values.lastIndexWhere((double v) => v.isFinite);
          if (last >= 0) rows.add(last);
        case SparklinePoints.extremes:
          int lowest = -1;
          int highest = -1;
          for (int i = 0; i < values.length; i++) {
            if (!values[i].isFinite) continue;
            if (lowest < 0 || values[i] < values[lowest]) lowest = i;
            if (highest < 0 || values[i] > values[highest]) highest = i;
          }
          if (lowest >= 0) rows.add(lowest);
          if (highest >= 0 && highest != lowest) rows.add(highest);
          rows.sort();
      }
    }
    return (
      <double>[for (final int i in rows) i.toDouble()],
      <double>[for (final int i in rows) values[i]],
    );
  }

  // A method, so that every build passes the same function on and the bars
  // are not painted again for it.
  Color? _barColor(int index, double x, double y) =>
      y < (widget.baseline ?? 0) ? widget.negativeColor : null;

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    final Color color =
        widget.color ??
        (theme.palette.isEmpty ? ChartThemeData.defaultPalette.first : theme.palette.first);
    final double? baseline = widget.baseline;
    final bool dotted = !widget._bars && widget.points != SparklinePoints.none;
    // The room a dot at an edge needs to be whole.
    final double room = dotted ? widget.pointRadius : 0;
    final Widget chart = Chart(
      isolate: false,
      fallbackSize: Size(math.max(0, _size.width - room * 2), math.max(0, _size.height - room * 2)),
      y: LinearScale(range: widget.range),
      semanticLabel: widget.semanticLabel,
      children: <Widget>[
        if (baseline != null && baseline.isFinite)
          ChartPaint(
            listed: false,
            isolate: false,
            painter: _LevelPainter(value: baseline, color: theme.axisColor),
          ),
        if (widget._bars)
          BarSeries(
            data: _data,
            baseline: baseline ?? 0,
            color: color,
            colorOf: widget.negativeColor == null ? null : _barColor,
            widthFactor: 0.8,
            isolate: false,
          )
        else
          LineSeries(
            data: _data,
            color: color,
            width: widget.width,
            curve: widget.curve,
            fillColor:
                widget.fillColor ?? (widget.fill ? color.withValues(alpha: color.a * 0.12) : null),
            baseline: baseline,
            isolate: false,
          ),
        if (dotted)
          ScatterSeries(
            data: _dots,
            color: color,
            pointRadius: widget.pointRadius,
            // A dot on the first or the last value reaches over the edge of
            // the plot, into the room that is kept for it.
            clip: false,
            isolate: false,
          ),
      ],
    );
    return room > 0 ? Padding(padding: EdgeInsets.all(room), child: chart) : chart;
  }
}

// A level line at one value. It is a series painter, so that automatic
// ranges make room for the value; its layer is not listed.
class _LevelPainter extends ChartSeriesPainter {
  const _LevelPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) {
    if (yWindow != null && !yWindow.contains(value)) return null;
    return ChartDataBounds(y: ChartRange(value, value));
  }

  @override
  void paint(ChartPaintContext context) {
    final ChartScaleView? y = context.view.scales[yScale];
    if (y == null) return;
    final double at = y.toPixel(value);
    if (!at.isFinite || at < -0.5 || at > y.extent + 0.5 || y.extent < 1) return;
    // In the middle of a pixel row, so that the line is one pixel wide and
    // not two, and on the plot also when the value is at its edge.
    final double pixel = (at.floorToDouble() + 0.5).clamp(0.5, y.extent - 0.5);
    context.canvas.drawLine(
      Offset(0, pixel),
      Offset(context.size.width, pixel),
      Paint()
        ..color = color
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_LevelPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;

  @override
  bool shouldRescale(_LevelPainter oldDelegate) => oldDelegate.value != value;
}
