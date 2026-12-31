import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// How consecutive points of a [LineSeries] are joined.
enum LineCurve {
  /// Straight segments.
  linear,

  /// Horizontal then vertical: the value holds until the next point.
  step,

  /// A smooth curve that never overshoots the data (monotone cubic).
  smooth,
}

/// Creates a shader for a series from the current view — for example a
/// gradient whose stops sit at data values.
typedef ChartShaderBuilder = ui.Shader Function(ChartView view);

/// A line (and optionally an area under it) through the rows of a [ChartData].
///
/// When painting a dense line, the visible samples can be reduced to the
/// minimum and maximum in each pixel column. [ChartHitMode.nearest] still
/// picks the closest original sample by distance on screen. Keep the rows
/// sorted by x to let the search skip ranges of distant points.
class LineSeries extends StatefulWidget {
  /// Creates a line series.
  const LineSeries({
    super.key,
    required this.data,
    this.column = 0,
    this.movingAverage,
    this.exponentialMovingAverage,
    this.id,
    this.label,
    this.color,
    this.width = 2,
    this.curve = LineCurve.linear,
    this.dash,
    this.shader,
    this.fillColor,
    this.fillGradient,
    this.baseline,
    this.baseColumn,
    this.pointRadius = 0,
    this.visible = true,
    this.xScale = kChartX,
    this.yScale = kChartY,
    this.decimate = true,
    this.clip = true,
    this.isolate = true,
  }) : assert(
         movingAverage == null || exponentialMovingAverage == null,
         'Use either movingAverage or exponentialMovingAverage on a line.',
       );

  /// The data to plot.
  final ChartData data;

  /// Which value column of [data] to plot.
  final int column;

  /// Draws a trailing simple moving average over this many rows.
  ///
  /// For example, `LineSeries(data: candles, column: 3, movingAverage: 20)`
  /// follows the last 20 closing prices as the candles change. Each point
  /// needs a full window of finite samples, including the current row. A
  /// gap starts the count again. The same rule applies to [baseColumn].
  ///
  /// Use either this or [exponentialMovingAverage] on a line. To use the
  /// averages outside this line, see [ChartData.movingAverage].
  final int? movingAverage;

  /// Draws an exponential moving average (EMA) with this period in rows.
  ///
  /// `LineSeries(data: candles, column: 3, exponentialMovingAverage: 12)`
  /// starts with the mean of the first 12 closes. Each new close gets
  /// weight 2/13. A gap restarts the average. A [baseColumn] is averaged
  /// independently. See [ChartData.exponentialMovingAverage].
  ///
  /// Leave this and [movingAverage] null to plot the original values.
  final int? exponentialMovingAverage;

  /// Identifier of the series.
  final Object? id;

  /// Name of the series, for legends and tooltips.
  final String? label;

  /// Stroke colour. Defaults to the colour the palette of the chart theme
  /// has for the place of the series in the chart.
  final Color? color;

  /// Stroke width in logical pixels. `0` draws no line.
  final double width;

  /// How points are joined.
  final LineCurve curve;

  /// Dash pattern: lengths of alternating dashes and gaps.
  final List<double>? dash;

  /// Builds a shader for the stroke, replacing [color].
  final ChartShaderBuilder? shader;

  /// Fills the area between the line and [baseline] with a colour.
  final Color? fillColor;

  /// Fills the area between the line and [baseline] with a gradient spanning
  /// the plot.
  final Gradient? fillGradient;

  /// The data value the fill extends to. Null fills to the bottom of the plot.
  final double? baseline;

  /// A value column holding the lower edge of the area, instead of
  /// [baseline]: the area between two lines. With the layers of
  /// `ChartData.stacked` this draws a stacked area chart.
  ///
  /// The area is then filled also without a [fillColor] or [fillGradient],
  /// with the colour of the line at half its opacity. A row with a missing
  /// value in either column is a gap. Such a series is never reduced to the
  /// extremes of each pixel column, so it draws every visible row.
  final int? baseColumn;

  /// Radius of the dots drawn on data points when they are far enough apart.
  /// `0` draws none.
  final double pointRadius;

  /// Whether the series is shown; a hidden series stays listed for legends.
  final bool visible;

  /// Id of the horizontal scale.
  final Object xScale;

  /// Id of the vertical scale.
  final Object yScale;

  /// Whether dense data is reduced to per-pixel-column extremes.
  final bool decimate;

  /// Whether the line and its area are clipped to the plot area. A dot on
  /// the edge of the plot is drawn whole either way.
  final bool clip;

  /// Whether the series paints into its own compositing layer.
  final bool isolate;

  @override
  State<LineSeries> createState() => _LineSeriesState();
}

class _LineSeriesState extends State<LineSeries> {
  // Every build makes a new painter. What a dense line was reduced to is kept
  // here, so that a rebuild in the middle of a pan does not throw it away.
  _Slivers _slivers = _Slivers();
  ChartData? _average;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  void _listen() {
    final int? window = widget.exponentialMovingAverage ?? widget.movingAverage;
    if (window == null) {
      _average = null;
      return;
    }
    if (widget.exponentialMovingAverage != null && widget.movingAverage != null) {
      throw ArgumentError('Use either movingAverage or exponentialMovingAverage on a line.');
    }
    final List<int> columns = <int>[widget.column, ?widget.baseColumn];
    _average = widget.exponentialMovingAverage != null
        ? ChartData.exponentialMovingAverage(widget.data, window: window, columns: columns)
        : ChartData.movingAverage(widget.data, window: window, columns: columns);
  }

  @override
  void didUpdateWidget(LineSeries oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data) ||
        oldWidget.movingAverage != widget.movingAverage ||
        oldWidget.exponentialMovingAverage != widget.exponentialMovingAverage ||
        oldWidget.column != widget.column ||
        oldWidget.baseColumn != widget.baseColumn) {
      _average?.dispose();
      _listen();
      _slivers = _Slivers();
    }
  }

  @override
  void dispose() {
    _average?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A clip at the edge of the plot would cut the dots there in half, so a
    // line with dots is clipped by its painter.
    final bool dots = widget.pointRadius > 0;
    return ChartPaint(
      id: widget.id,
      label: widget.label,
      color: widget.color,
      visible: widget.visible,
      clip: widget.clip && !dots,
      isolate: widget.isolate,
      painter: LineSeriesPainter(
        data: _average ?? widget.data,
        column: _average == null ? widget.column : 0,
        color: widget.color,
        width: widget.width,
        curve: widget.curve,
        dash: widget.dash,
        shader: widget.shader,
        fillColor: widget.fillColor,
        fillGradient: widget.fillGradient,
        baseline: widget.baseline,
        baseColumn: _average != null && widget.baseColumn != null ? 1 : widget.baseColumn,
        pointRadius: widget.pointRadius,
        xScale: widget.xScale,
        yScale: widget.yScale,
        decimate: widget.decimate,
      ).._keep(_slivers, clips: widget.clip && dots),
    );
  }
}

/// Paints a [LineSeries]. Built entirely on the public [ChartSeriesPainter]
/// contract.
class LineSeriesPainter extends ChartSeriesPainter {
  /// Creates a line painter.
  LineSeriesPainter({
    required this.data,
    this.column = 0,
    this.color,
    this.width = 2,
    this.curve = LineCurve.linear,
    this.dash,
    this.shader,
    this.fillColor,
    this.fillGradient,
    this.baseline,
    this.baseColumn,
    this.pointRadius = 0,
    this.decimate = true,
    super.xScale,
    super.yScale,
  }) : super(data: data);

  /// The data to plot.
  final ChartData data;

  /// Which value column to plot.
  final int column;

  /// Stroke colour; null uses `ChartPaintContext.seriesColor`.
  final Color? color;

  /// Stroke width.
  final double width;

  /// How points are joined.
  final LineCurve curve;

  /// Dash pattern.
  final List<double>? dash;

  /// Stroke shader builder.
  final ChartShaderBuilder? shader;

  /// Area fill colour.
  final Color? fillColor;

  /// Area fill gradient.
  final Gradient? fillGradient;

  /// Data value the fill extends to.
  final double? baseline;

  /// Radius of point dots.
  final double pointRadius;

  /// Whether dense data is decimated.
  final bool decimate;

  /// The value column holding the lower edge of the area, instead of
  /// [baseline].
  final int? baseColumn;

  _Slivers _slivers = _Slivers();

  // Whether the painter clips what it draws: the line and its area at the
  // edge of the plot, and the dots as far outside it as a dot on the edge
  // reaches.
  bool _clips = false;

  void _keep(_Slivers slivers, {required bool clips}) {
    _slivers = slivers;
    _clips = clips;
  }

  bool get _hasFill => fillColor != null || fillGradient != null || baseColumn != null;

  @override
  bool shouldRepaint(LineSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      oldDelegate.color != color ||
      oldDelegate.width != width ||
      oldDelegate.curve != curve ||
      !listEquals(oldDelegate.dash, dash) ||
      oldDelegate.shader != shader ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.fillGradient != fillGradient ||
      oldDelegate.baseline != baseline ||
      oldDelegate.baseColumn != baseColumn ||
      oldDelegate.pointRadius != pointRadius ||
      oldDelegate.decimate != decimate ||
      oldDelegate._clips != _clips;

  @override
  bool shouldRescale(LineSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      oldDelegate.baseline != baseline ||
      oldDelegate.baseColumn != baseColumn ||
      oldDelegate._hasFill != _hasFill;

  // ---------------------------------------------------------------- data

  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) {
    if (data.isEmpty) return null;
    ChartRange? y;
    if (xWindow != null && data.isSorted) {
      final (int start, int end) = data.indexRange(xWindow.min, xWindow.max, overscan: 0);
      y = data.valueExtent(column: column, start: start, end: end, within: yWindow);
      // The line also shows where it crosses the edges of the window.
      for (final double edge in <double>[xWindow.min, xWindow.max]) {
        final double? v = valueAt(edge);
        if (v != null && v.isFinite && (yWindow?.contains(v) ?? true)) {
          y = y == null ? ChartRange(v, v) : y.include(v);
        }
      }
    } else {
      y = data.valueExtent(column: column, within: yWindow);
    }
    final int? lower = baseColumn;
    final double? base = baseline;
    if (lower != null) {
      // The area reaches down to its base column, whatever the baseline is.
      int start = 0;
      int end = data.length;
      if (xWindow != null && data.isSorted) {
        (start, end) = data.indexRange(xWindow.min, xWindow.max, overscan: 0);
      }
      y = ChartRange.merge(
        y,
        data.valueExtent(column: lower, start: start, end: end, within: yWindow),
      );
    } else if (y != null && _hasFill && base != null && (yWindow?.contains(base) ?? true)) {
      y = y.include(base);
    }
    return ChartDataBounds(x: xWindow == null ? data.xExtent : data.xExtentWithin(xWindow), y: y);
  }

  /// The value of the drawn line at [x], or null outside the data, next to a
  /// gap, or when the rows are not sorted.
  ///
  /// A [LineCurve.smooth] line is shaped on screen. On a scale that is not
  /// linear, such as a logarithmic one, the result between two rows is close
  /// to the drawn curve but not exactly on it.
  @override
  double? valueAt(double x) {
    if (data.isEmpty || !data.isSorted) return null;
    switch (curve) {
      case LineCurve.linear:
        return data.interpolate(x, column: column);
      case LineCurve.step:
        final int i = data.upperBound(x) - 1;
        if (i < 0 || (i == data.length - 1 && x > data.x(i))) return null;
        final double v = data.value(i, column);
        return v.isNaN ? null : v;
      case LineCurve.smooth:
        return _smoothAt(x);
    }
  }

  double? _smoothAt(double x) {
    final int hi = data.lowerBound(x);
    if (hi >= data.length) return null;
    if (data.x(hi) == x) {
      final double v = data.value(hi, column);
      return v.isNaN ? null : v;
    }
    if (hi == 0) return null;
    final int lo = hi - 1;
    final double x0 = data.x(lo);
    final double x1 = data.x(hi);
    final double y0 = data.value(lo, column);
    final double y1 = data.value(hi, column);
    if (y0.isNaN || y1.isNaN || x1 == x0) return null;
    double tangent(int i, int before, int after) {
      final bool hasBefore = before >= 0 && !data.value(before, column).isNaN;
      final bool hasAfter = after < data.length && !data.value(after, column).isNaN;
      final double slope = (y1 - y0) / (x1 - x0);
      // At an end of the line, or next to a gap, the curve leaves along the
      // straight line to its only neighbour.
      if (!hasBefore || !hasAfter) return slope;
      return _steffen(
        data.x(before),
        data.value(before, column), //
        data.x(i),
        data.value(i, column),
        data.x(after),
        data.value(after, column),
      );
    }

    final double m0 = tangent(lo, lo - 1, hi);
    final double m1 = tangent(hi, lo, hi + 1);
    final double h = x1 - x0;
    final double t = (x - x0) / h;
    final double t2 = t * t;
    final double t3 = t2 * t;
    return (2 * t3 - 3 * t2 + 1) * y0 +
        (t3 - 2 * t2 + t) * h * m0 +
        (-2 * t3 + 3 * t2) * y1 +
        (t3 - t2) * h * m1;
  }

  // Steffen's monotone tangent at the middle of three points.
  static double _steffen(double x0, double y0, double x1, double y1, double x2, double y2) {
    final double h0 = x1 - x0;
    final double h1 = x2 - x1;
    if (h0 == 0 || h1 == 0) return 0;
    final double s0 = (y1 - y0) / h0;
    final double s1 = (y2 - y1) / h1;
    final double p = (s0 * h1 + s1 * h0) / (h0 + h1);
    final double sign =
        (s0 < 0 ? -1.0 : (s0 > 0 ? 1.0 : 0.0)) + (s1 < 0 ? -1.0 : (s1 > 0 ? 1.0 : 0.0));
    return sign * math.min(math.min(s0.abs(), s1.abs()), 0.5 * p.abs());
  }

  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    // The rows run along x, so none of them is the one at a given y.
    if (data.isEmpty || query.mode == ChartHitMode.nearestY) return;
    final ChartView view = query.view;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    final ChartScaleView xs = view.scale(xScale);
    final ChartScaleView ys = view.scale(yScale);

    final Offset pointer = query.position;
    if (!pointer.isFinite || query.maxDistance < 0) return;
    final bool alongX = query.mode == ChartHitMode.nearestX;
    final int i = alongX
        ? data.nearestIndex(xs.toValue(pointer.dx))
        : _nearest(xs, ys, pointer, query.maxDistance);
    if (i < 0) return;
    final Offset? position = _pixelOf(i, xs, ys);
    if (position == null) return;
    final double distance = alongX
        ? (position.dx - pointer.dx).abs()
        : (position - pointer).distance;
    if (distance > query.maxDistance) return;
    final int? lower = baseColumn;
    hits.add(
      ChartHit(
        x: data.x(i),
        y: data.value(i, column),
        position: position,
        distance: distance,
        index: i,
        base: lower == null ? null : data.value(i, lower),
        share: data.shareAt(i, column: column),
      ),
    );
  }

  // Search the original samples, even when the line is reduced for painting.
  // Visit the side nearer the pointer first. Its best distance often rules out
  // the other side without projecting any of the individual points there.
  int _nearest(ChartScaleView xs, ChartScaleView ys, Offset pointer, double radius) {
    int best = -1;
    // Squaring a supplied radius can round it below the distance of a
    // point exactly on the circle. Prune by its bounding square here and
    // compare the winning distance to the original radius in collectHits.
    double limit = double.infinity;

    // Distance to an interval in pixels, including on reversed axes. If an end
    // is outside the scale's domain, keep the block and check its rows.
    double gap(double p, double a, double b) {
      if (!a.isFinite || !b.isFinite) return 0;
      if (p < a && p < b) return math.min(a, b) - p;
      if (p > a && p > b) return p - math.max(a, b);
      return 0;
    }

    void scan(int start, int end) {
      for (int i = start; i < end; i++) {
        final Offset? point = _pixelOf(i, xs, ys);
        if (point == null) continue;
        final double distance = (point - pointer).distanceSquared;
        if (distance < limit || (distance == limit && (best < 0 || i < best))) {
          best = i;
          limit = distance;
        }
      }
    }

    if (!data.isSorted) {
      scan(0, data.length);
      return best;
    }

    final int pivot = data.lowerBound(xs.toValue(pointer.dx));
    void search(int start, int end) {
      if (radius.isFinite || best >= 0) {
        final double dx = gap(pointer.dx, xs.toPixel(data.x(start)), xs.toPixel(data.x(end - 1)));
        if (dx > radius || dx * dx > limit) return;
        // The store maintains min/max blocks as samples change. They let us
        // discard entire runs far above or below the pointer, even at equal X.
        if (end - start >= 64) {
          final (lo, hi) = data.minMax(start, end, column: column);
          if (lo > hi) return;
          final double dy = gap(pointer.dy, ys.toPixel(lo), ys.toPixel(hi));
          final double bound = dx * dx + dy * dy;
          if (dy > radius || bound > limit || (bound == limit && best >= 0 && start > best)) return;
        }
      }
      if (end - start <= 32) {
        scan(start, end);
        return;
      }
      final int mid = (start + end) ~/ 2;
      if (pivot < mid) {
        search(start, mid);
        search(mid, end);
      } else {
        search(mid, end);
        search(start, mid);
      }
    }

    search(0, data.length);
    return best;
  }

  @override
  void visitMarks(ChartView view, bool Function(ChartHit mark) visit) {
    if (data.isEmpty || !view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) {
      return;
    }
    final ChartScaleView xs = view.scale(xScale);
    final ChartScaleView ys = view.scale(yScale);
    final (int start, int end) = data.isSorted
        ? data.indexRange(xs.min, xs.max, overscan: 0)
        : (0, data.length);
    final int? lower = baseColumn;
    for (int i = start; i < end; i++) {
      final Offset? position = _pixelOf(i, xs, ys);
      if (position == null) continue;
      final ChartHit mark = ChartHit(
        x: data.x(i),
        y: data.value(i, column),
        position: position,
        distance: 0,
        index: i,
        base: lower == null ? null : data.value(i, lower),
        share: data.shareAt(i, column: column),
      );
      if (!visit(mark)) return;
    }
  }

  // --------------------------------------------------------------- paint

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    if (data.isEmpty || !view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) {
      return;
    }
    final ChartScaleView xs = view.scale(xScale);
    final ChartScaleView ys = view.scale(yScale);
    if (xs.extent <= 0 || ys.extent <= 0) return;
    final (int start, int end) = data.indexRange(xs.min, xs.max);
    if (end <= start) return;

    final _Polyline line = _Polyline();
    // The lower edge of the area, row for row with [line].
    final int? lower = baseColumn;
    final _Polyline? floor = lower == null ? null : _Polyline();
    final bool dense =
        decimate &&
        data.isSorted &&
        curve == LineCurve.linear &&
        floor == null &&
        (end - start) > xs.extent * 10;
    if (dense) {
      _collectDecimated(line, xs, ys, start, end);
    } else if (floor == null) {
      _collectAll(line, xs, ys, start, end);
    } else {
      _collectBand(line, floor, xs, ys, start, end, lower!);
    }
    if (line.isEmpty) return;
    // Zoomed deep into sparse data, the rows next to the window are far off
    // screen. Rasterizers should never see such coordinates, so nothing is
    // drawn further out than one plot width.
    final double reachMin = -xs.extent;
    final double reachMax = xs.extent * 2;
    final bool smooth = curve == LineCurve.smooth;
    // A smooth curve also depends on the row before its first point and the
    // one after its last. Without them the piece at the plot's edge would
    // change shape as rows come into view.
    Offset? before;
    Offset? after;
    Offset? floorBefore;
    Offset? floorAfter;
    if (smooth) {
      if (data.isSorted) {
        if (start > 0 && _pixelOf(start, xs, ys) != null) before = _pixelOf(start - 1, xs, ys);
        if (end < data.length && _pixelOf(end - 1, xs, ys) != null) after = _pixelOf(end, xs, ys);
        if (lower != null) {
          // The band breaks where either column has a gap, so both edges
          // have a neighbour or neither has.
          Offset? edge(int row) => _bandPixelOf(row, xs, ys, lower)?.$2;
          if (before != null) {
            floorBefore = edge(start - 1);
            if (floorBefore == null || edge(start) == null) before = floorBefore = null;
          }
          if (after != null) {
            floorAfter = edge(end);
            if (floorAfter == null || edge(end - 1) == null) after = floorAfter = null;
          }
        }
      }
    } else {
      line.clampEnds(reachMin, reachMax, step: curve == LineCurve.step);
      floor?.clampEnds(reachMin, reachMax, step: curve == LineCurve.step);
    }

    // Adds the points [from, to) of [line] to [path] and returns the x of the
    // two ends of what was added, or null when nothing was.
    (double, double)? addCurveOf(
      _Polyline line,
      ui.Path path,
      int from,
      int to, {
      Offset? before,
      Offset? after,
    }) {
      if (smooth) {
        return _addSmooth(
          path,
          line,
          from,
          to,
          before: from == 0 ? before : null,
          after: to == line.length ? after : null,
          min: reachMin,
          max: reachMax,
          cut: data.isSorted,
        );
      }
      _addSegment(path, line, from, to);
      return (line.x(from), line.x(to - 1));
    }

    (double, double)? addCurve(ui.Path path, int from, int to) =>
        addCurveOf(line, path, from, to, before: before, after: after);

    final Canvas canvas = context.canvas;
    final Rect plot = Offset.zero & view.size;
    final Color color = this.color ?? context.seriesColor;
    if (_clips) {
      canvas
        ..save()
        ..clipRect(plot);
    }

    if (_hasFill) {
      // A base the scale cannot show is the edge of the plot.
      final double base = baseline == null || floor != null
          ? ys.extent * 2
          : ys.toPixel(baseline!).clamp(-ys.extent, ys.extent * 2);
      final ui.Path fill = ui.Path();
      void addArea(_Polyline edge, int from, int to, {Offset? before, Offset? after}) {
        final (double, double)? ends = addCurveOf(
          edge,
          fill,
          from,
          to,
          before: before,
          after: after,
        );
        if (ends == null) return;
        fill.lineTo(ends.$2, base);
        fill.lineTo(ends.$1, base);
        fill.close();
      }

      if (floor == null) {
        final double bottom = baseline == null ? view.size.height : base;
        line.forEachSegment((int from, int to) {
          if (to - from < 2) return;
          final (double, double)? ends = addCurve(fill, from, to);
          if (ends == null) return;
          fill.lineTo(ends.$2, bottom);
          fill.lineTo(ends.$1, bottom);
          fill.close();
        });
      } else {
        // The area under the line and the area under its lower edge, both
        // down to the same level far below the plot. Filled by the even-odd
        // rule, what is left is the part between the two, also where they
        // cross.
        fill.fillType = ui.PathFillType.evenOdd;
        line.forEachSegment((int from, int to) {
          if (to - from < 2) return;
          addArea(line, from, to, before: before, after: after);
          addArea(floor, from, to, before: floorBefore, after: floorAfter);
        });
      }
      final Paint paint = Paint()..style = PaintingStyle.fill;
      final Gradient? gradient = fillGradient;
      if (gradient != null) {
        paint.shader = gradient.createShader(plot);
      } else {
        paint.color = fillColor ?? color.withValues(alpha: color.a / 2);
      }
      canvas.drawPath(fill, paint);
    }

    if (width > 0) {
      final List<double>? pattern = dash;
      final bool dashed = pattern != null && pattern.isNotEmpty;
      ui.Path path = ui.Path();
      // The piece of a dashed line that the window cuts off at its start is
      // dashed on its own, from where the pattern has got to by then.
      final ui.Path head = ui.Path();
      double headPhase = 0;
      line.forEachSegment((int from, int to) {
        if (to - from == 1) {
          // A lone point between gaps: draw it as a dot-sized segment.
          path.moveTo(line.x(from), line.y(from));
          path.lineTo(line.x(from) + 0.01, line.y(from));
        } else if (dashed && from == 0 && !dense) {
          final (double, double)? ends = addCurve(head, from, to);
          if (ends != null) {
            headPhase = _dashPhase(xs, ys, start, smooth ? ends.$1 : line.x(0), line.y(0));
          }
        } else {
          addCurve(path, from, to);
        }
      });
      if (dashed) {
        // A line to a value far outside the plot is dashed only inside it.
        final Rect clip = plot.inflate(width);
        path = ChartPainter.dashPath(
          path,
          pattern,
          clip: clip,
        )..addPath(ChartPainter.dashPath(head, pattern, phase: headPhase, clip: clip), Offset.zero);
      }
      final Paint paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = pattern == null ? StrokeCap.round : StrokeCap.butt
        ..color = color;
      final ChartShaderBuilder? builder = shader;
      if (builder != null) paint.shader = builder(view);
      canvas.drawPath(path, paint);
    }
    if (_clips) canvas.restore();

    if (pointRadius > 0 && !dense) {
      final int count = line.length;
      final double spacing = xs.extent / math.max(1, end - start);
      if (spacing >= pointRadius * 3) {
        final Float32List points = Float32List(count * 2);
        int n = 0;
        for (int i = 0; i < count; i++) {
          final double px = line.x(i);
          if (px < reachMin || px > reachMax) continue;
          points[n++] = px;
          points[n++] = line.y(i);
        }
        if (_clips) {
          canvas
            ..save()
            ..clipRect(plot.inflate(pointRadius));
        }
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.sublistView(points, 0, n),
          Paint()
            ..color = color
            ..strokeCap = StrokeCap.round
            ..strokeWidth = pointRadius * 2,
        );
        if (_clips) canvas.restore();
      }
    }
  }

  // Rows a dash pattern is measured back over, at most.
  static const int _dashBlock = 4096;

  // How far into its dash pattern the line is at ([firstX], [firstY]), where
  // its path starts.
  //
  // The path starts at the first row near the window, and further in when
  // that row is far away. Dashes counted from there would jump along the line
  // whenever a row leaves the window. So the length of the line is measured
  // back to where it really starts: after a gap, or else at the start of the
  // block of [_dashBlock] rows that [start] is in.
  double _dashPhase(ChartScaleView xs, ChartScaleView ys, int start, double firstX, double firstY) {
    if (!data.isSorted) return 0;
    final Offset? origin = _pixelOf(start, xs, ys);
    if (origin == null) return 0;
    // The rows before [start], nearest first.
    final List<Offset> back = <Offset>[];
    final int floor = start - start % _dashBlock;
    int anchor = start;
    for (; anchor > floor; anchor--) {
      final Offset? pixel = _pixelOf(anchor - 1, xs, ys);
      if (pixel == null) break;
      back.add(pixel);
    }
    double length = 0;
    switch (curve) {
      case LineCurve.linear:
        Offset to = origin;
        for (final Offset from in back) {
          length += (to - from).distance;
          to = from;
        }
        return length + (Offset(firstX, firstY) - origin).distance;
      case LineCurve.step:
        Offset to = origin;
        for (final Offset from in back) {
          length += (to.dx - from.dx).abs() + (to.dy - from.dy).abs();
          to = from;
        }
        // A step is level until the next row.
        return length + (firstX - origin.dx).abs();
      case LineCurve.smooth:
        // Measured around the first row, so the result is the same wherever
        // the line has been panned to.
        final _Polyline lead = _Polyline();
        for (final Offset pixel in back.reversed) {
          lead.add(pixel.dx - origin.dx, pixel.dy - origin.dy);
        }
        lead.add(0, 0);
        Offset? relative(int row) {
          final Offset? pixel = row >= 0 && row < data.length ? _pixelOf(row, xs, ys) : null;
          return pixel == null ? null : pixel - origin;
        }
        final Offset? next = relative(start + 1);
        if (next != null) lead.add(next.dx, next.dy);
        final bool ascending = xs.toPixel(xs.max) >= xs.toPixel(xs.min);
        final double cutAt = firstX - origin.dx;
        final ui.Path path = ui.Path();
        _addSmooth(
          path,
          lead,
          0,
          lead.length,
          before: anchor > floor || anchor == 0 ? null : relative(anchor - 1),
          after: next == null ? null : relative(start + 2),
          min: ascending ? double.negativeInfinity : cutAt,
          max: ascending ? cutAt : double.infinity,
          cut: true,
        );
        for (final ui.PathMetric metric in path.computeMetrics()) {
          length += metric.length;
        }
        return length;
    }
  }

  // The pixel positions of the line and of its lower edge in row [i], or null
  // when the row is a gap in either. A lower edge the scale cannot show is at
  // the edge of the plot it lies beyond.
  (Offset, Offset)? _bandPixelOf(int i, ChartScaleView xs, ChartScaleView ys, int lower) {
    final Offset? top = _pixelOf(i, xs, ys);
    final double base = data.value(i, lower);
    if (top == null || base.isNaN) return null;
    final double py = ys.toPixel(base).clamp(-ys.extent, ys.extent * 2);
    return py.isNaN ? null : (top, Offset(top.dx, py));
  }

  // Adds the rows to the line and to its lower edge, breaking both at a gap.
  void _collectBand(
    _Polyline line,
    _Polyline floor,
    ChartScaleView xs,
    ChartScaleView ys,
    int start,
    int end,
    int lower,
  ) {
    for (int i = start; i < end; i++) {
      final (Offset, Offset)? pixels = _bandPixelOf(i, xs, ys, lower);
      if (pixels == null) {
        line.breakSegment();
        floor.breakSegment();
      } else {
        line.add(pixels.$1.dx, pixels.$1.dy);
        floor.add(pixels.$2.dx, pixels.$2.dy);
      }
    }
  }

  void _collectAll(_Polyline out, ChartScaleView xs, ChartScaleView ys, int start, int end) {
    for (int i = start; i < end; i++) {
      _addRow(out, xs, ys, i);
    }
  }

  // The pixel position of row [i], or null when the row is a gap.
  Offset? _pixelOf(int i, ChartScaleView xs, ChartScaleView ys) {
    final double v = data.value(i, column);
    if (v.isNaN) return null;
    final Offset pixel = Offset(xs.toPixel(data.x(i)), ys.toPixel(v));
    return pixel.isFinite ? pixel : null;
  }

  // Adds row [i] to the line, or breaks the line there when the row is a gap:
  // a missing value, or one that the scales cannot show (an infinite value,
  // or zero on a logarithmic scale).
  void _addRow(_Polyline out, ChartScaleView xs, ChartScaleView ys, int i) {
    final double v = data.value(i, column);
    if (!v.isNaN) {
      final double px = xs.toPixel(data.x(i));
      final double py = ys.toPixel(v);
      if (px.isFinite && py.isFinite) {
        out.add(px, py);
        return;
      }
    }
    out.breakSegment();
  }

  // Reduces each half-pixel sliver of the plot to its first, lowest, highest
  // and last value.
  void _collectDecimated(_Polyline out, ChartScaleView xs, ChartScaleView ys, int start, int end) {
    void raw(int from, int to) {
      for (int i = from; i < to; i++) {
        _addRow(out, xs, ys, i);
      }
    }

    // Values the y scale cannot show are drawn at the edge they lie beyond.
    final double lowest = -ys.extent;
    final double highest = ys.extent * 2;
    double py(double v) {
      final double pixel = ys.toPixel(v);
      return pixel < lowest ? lowest : (pixel > highest ? highest : pixel);
    }

    final _Slivers slivers = _slivers..update(data, column, xs);
    raw(start, slivers.rowAt(0));
    for (int k = 0; k < slivers.count; k++) {
      final int row = slivers.rowAt(k);
      final int rowEnd = slivers.rowAt(k + 1);
      if (rowEnd - row <= _Slivers.drawnAsTheyAre) {
        raw(row, rowEnd);
        continue;
      }
      // Many rows in a sliver narrower than the stroke. Stroking them all
      // paints a solid block: as tall as their lowest and highest value,
      // and as wide as the sliver plus the stroke. Trace that block's
      // outline, entering at the first row and leaving at the last so
      // neighbouring slivers stay connected.
      final double lo = slivers.low(k);
      final double hi = slivers.high(k);
      if (lo > hi) {
        out.breakSegment();
        continue;
      }
      final double px0 = xs.toPixel(slivers.firstX(k));
      final double px1 = xs.toPixel(slivers.lastX(k));
      final double first = slivers.first(k);
      final double last = slivers.last(k);
      final bool lowFirst = first.isNaN || (first - lo).abs() <= (first - hi).abs();
      final double near = py(lowFirst ? lo : hi);
      final double far = py(lowFirst ? hi : lo);
      if (first.isFinite) out.add(px0, py(first));
      out.add(px0, near);
      out.add(px0, far);
      out.add(px1, far);
      out.add(px1, near);
      if (last.isFinite) out.add(px1, py(last));
    }
    raw(slivers.rowAt(slivers.count), end);
  }

  // Adds the straight or stepped line through the points [from, to).
  void _addSegment(ui.Path path, _Polyline line, int from, int to) {
    if (curve == LineCurve.step) {
      path.moveTo(line.x(from), line.y(from));
      for (int i = from + 1; i < to; i++) {
        path.lineTo(line.x(i), line.y(i - 1));
        path.lineTo(line.x(i), line.y(i));
      }
    } else {
      // One call into the engine instead of one per point.
      path.addPolygon(
        List<Offset>.generate(
          to - from,
          (int i) => Offset(line.x(from + i), line.y(from + i)),
          growable: false,
        ),
        false,
      );
    }
  }

  // Adds the smooth curve through the points [from, to) and returns the x of
  // its two ends, or null when none of it is between [min] and [max].
  //
  // [before] and [after] are the positions of the rows next to the first and
  // the last point, when the line goes on there. With [cut], only the part
  // between [min] and [max] is added. Each piece between two points is a
  // cubic, and a part of a cubic is a cubic again, so cutting keeps the shape
  // exactly; pulling a far point in would bend the curve.
  (double, double)? _addSmooth(
    ui.Path path,
    _Polyline line,
    int from,
    int to, {
    required Offset? before,
    required Offset? after,
    required double min,
    required double max,
    required bool cut,
  }) {
    // The slope of the curve at point [i]: Steffen's monotone tangent between
    // two neighbours, the straight line to the only neighbour at an end.
    double tangentAt(int i) {
      final double x = line.x(i);
      final double y = line.y(i);
      final bool hasPrevious = i > from || before != null;
      final bool hasNext = i < to - 1 || after != null;
      final double px = i > from ? line.x(i - 1) : (before?.dx ?? 0);
      final double py = i > from ? line.y(i - 1) : (before?.dy ?? 0);
      final double nx = i < to - 1 ? line.x(i + 1) : (after?.dx ?? 0);
      final double ny = i < to - 1 ? line.y(i + 1) : (after?.dy ?? 0);
      if (hasPrevious && hasNext) return _steffen(px, py, x, y, nx, ny);
      if (hasNext) return (ny - y) / _nonZero(nx - x);
      return (y - py) / _nonZero(x - px);
    }

    double? first;
    double last = 0;
    bool penDown = false;
    double m0 = tangentAt(from);
    for (int i = from; i < to - 1; i++) {
      final double m1 = tangentAt(i + 1);
      final double x0 = line.x(i);
      final double y0 = line.y(i);
      final double x1 = line.x(i + 1);
      final double y1 = line.y(i + 1);
      final double h = x1 - x0;
      // The part of this piece to draw, as fractions of its width.
      double a = 0;
      double b = 1;
      if (cut && h != 0) {
        if (math.max(x0, x1) < min || math.min(x0, x1) > max) {
          penDown = false;
          m0 = m1;
          continue;
        }
        a = (x0.clamp(min, max) - x0) / h;
        b = (x1.clamp(min, max) - x0) / h;
      }
      // The piece as a Bezier curve: x is linear, these are the y ordinates.
      final double c1 = y0 + m0 * h / 3;
      final double c2 = y1 - m1 * h / 3;
      if (a <= 0 && b >= 1) {
        if (!penDown) path.moveTo(x0, y0);
        path.cubicTo(x0 + h / 3, c1, x1 - h / 3, c2, x1, y1);
        first ??= x0;
        last = x1;
      } else {
        final double xa = x0 + h * a;
        final double xb = x0 + h * b;
        final double third = (xb - xa) / 3;
        if (!penDown) path.moveTo(xa, _blossom(y0, c1, c2, y1, a, a, a));
        path.cubicTo(
          xa + third,
          _blossom(y0, c1, c2, y1, a, a, b),
          xb - third,
          _blossom(y0, c1, c2, y1, a, b, b),
          xb,
          _blossom(y0, c1, c2, y1, b, b, b),
        );
        first ??= xa;
        last = xb;
      }
      penDown = true;
      m0 = m1;
    }
    return first == null ? null : (first, last);
  }

  // The blossom of the cubic with Bezier ordinates [p0] to [p3]: its value at
  // (t, t, t) is the curve at t, and the values at (a, a, b) and (a, b, b)
  // are the inner ordinates of the part between a and b.
  static double _blossom(double p0, double p1, double p2, double p3, double u, double v, double w) {
    final double q0 = p0 + (p1 - p0) * u;
    final double q1 = p1 + (p2 - p1) * u;
    final double q2 = p2 + (p3 - p2) * u;
    final double r0 = q0 + (q1 - q0) * v;
    final double r1 = q1 + (q2 - q1) * v;
    return r0 + (r1 - r0) * w;
  }

  static double _nonZero(double v) => v == 0 ? 1e-9 : v;
}

// A growable list of pixel points split into segments (at data gaps).
class _Polyline {
  Float64List _points = Float64List(512);
  int _count = 0;
  final List<int> _starts = <int>[0];

  int get length => _count;
  bool get isEmpty => _count == 0;

  double x(int i) => _points[i * 2];
  double y(int i) => _points[i * 2 + 1];

  void add(double x, double y) {
    if (_count * 2 + 2 > _points.length) {
      _points = Float64List(_points.length * 2)..setRange(0, _count * 2, _points);
    }
    _points[_count * 2] = x;
    _points[_count * 2 + 1] = y;
    _count++;
  }

  void breakSegment() {
    if (_starts.last != _count) _starts.add(_count);
  }

  void forEachSegment(void Function(int from, int to) visit) {
    for (int s = 0; s < _starts.length; s++) {
      final int from = _starts[s];
      final int to = s + 1 < _starts.length ? _starts[s + 1] : _count;
      if (to > from) visit(from, to);
    }
  }

  // Pulls far off-screen end points in along their segment, so rasterizers
  // never see huge coordinates when zoomed deep into sparse data.
  //
  // A stepped line ([step]) is level between two points, at the value of the
  // first one, so its end points move sideways only.
  void clampEnds(double min, double max, {bool step = false}) {
    forEachSegment((int from, int to) {
      if (to - from < 2) return;
      _clamp(from, from + 1, min, max, level: step ? y(from) : null);
      _clamp(to - 1, to - 2, min, max, level: step ? y(to - 2) : null);
    });
  }

  void _clamp(int end, int neighbour, double min, double max, {double? level}) {
    final double x0 = x(end);
    final double bound = x0 < min ? min : (x0 > max ? max : x0);
    if (bound == x0) return;
    final double x1 = x(neighbour);
    if (x1 == x0) return;
    final double t = (bound - x0) / (x1 - x0);
    if (t <= 0 || t >= 1) return;
    _points[end * 2] = bound;
    _points[end * 2 + 1] = level ?? y(end) + (y(neighbour) - y(end)) * t;
  }
}

// The half-pixel slivers a dense line is reduced to, from the one at the start
// of the window to the one at its end: the rows in each, and their first,
// lowest, highest and last value.
//
// Slivers are numbered from the zero of the scale and not from the edge of the
// plot. A pan then finds nearly all of them as the last paint left them and
// reads only the rows that come into view. It also draws the same outline in
// every frame, where slivers that start at the edge would cut the rows
// differently each time. A change of the zoom or of the data starts afresh.
class _Slivers {
  // Half a pixel: narrower than the stroke, so the reduced line is as bold as
  // the full one, and fine enough for high-density screens.
  static const double _width = 0.5;

  // A sliver with no more rows than this is not reduced, and has no values.
  static const int drawnAsTheyAre = 4;

  static const int _stride = 6;

  ChartData? _data;
  int _revision = 0;
  int _column = 0;
  ChartScale? _scale;

  // The width of a sliver in scale space.
  double _unit = 0;

  // The number of the first sliver, counted from the zero of the scale.
  int _number = 0;

  // The first row of each sliver, and at [count] the row after the last one.
  Int32List _rows = Int32List(0);
  Float64List _values = Float64List(0);

  int count = 0;

  int rowAt(int k) => _rows[k];
  double firstX(int k) => _values[k * _stride];
  double lastX(int k) => _values[k * _stride + 1];
  double first(int k) => _values[k * _stride + 2];
  double last(int k) => _values[k * _stride + 3];
  double low(int k) => _values[k * _stride + 4];
  double high(int k) => _values[k * _stride + 5];

  void update(ChartData data, int column, ChartScaleView xs) {
    final double unit = _width / xs.pixelsPerUnit;
    // Panning adds to both ends of the window, which changes its width in the
    // last digits.
    final bool known =
        identical(_data, data) &&
        _revision == data.revision &&
        _column == column &&
        _scale == xs.scale &&
        (unit - _unit).abs() <= unit * 1e-6;
    if (!known) {
      _data = data;
      _revision = data.revision;
      _column = column;
      _scale = xs.scale;
      _unit = unit;
      count = 0;
    }
    final int number = (xs.scaledMin / _unit).floor();
    final int size = (xs.scaledMax / _unit).floor() - number + 1;
    // The slivers that are there already, by their new places.
    int from = math.max(0, _number - number);
    int to = math.min(size, _number + count - number);
    if (from >= to) from = to = 0;
    final int source = from + number - _number;
    if (size >= _rows.length) {
      // Room for a few more: the number in view changes by one while panning.
      final Int32List rows = Int32List(size + 9);
      final Float64List values = Float64List((size + 8) * _stride);
      if (to > from) {
        rows.setRange(from, to + 1, _rows, source);
        values.setRange(from * _stride, to * _stride, _values, source * _stride);
      }
      _rows = rows;
      _values = values;
    } else if (to > from && source != from) {
      _rows.setRange(from, to + 1, _rows, source);
      _values.setRange(from * _stride, to * _stride, _values, source * _stride);
    }
    _number = number;
    count = size;
    if (to == from) {
      _reduce(0, size);
    } else {
      if (from > 0) _reduce(0, from);
      if (to < size) _reduce(to, size, row: _rows[to]);
    }
  }

  // Fills the slivers [from, to), of which the first starts at [row].
  void _reduce(int from, int to, {int? row}) {
    final ChartData data = _data!;
    double edge(int k) => _scale!.invert((_number + k) * _unit);
    int start = row ?? data.lowerBound(edge(from));
    int rows = 0;
    _rows[from] = start;
    for (int k = from; k < to; k++) {
      // Most slivers hold about as many rows as the one before.
      final int end = _search(data, edge(k + 1), start, start + rows);
      rows = end - start;
      if (rows > drawnAsTheyAre) {
        final (double low, double high) = data.minMax(start, end, column: _column);
        final int at = k * _stride;
        _values[at] = data.x(start);
        _values[at + 1] = data.x(end - 1);
        _values[at + 2] = data.value(start, _column);
        _values[at + 3] = data.value(end - 1, _column);
        _values[at + 4] = low;
        _values[at + 5] = high;
      }
      _rows[k + 1] = start = end;
    }
  }

  // The first row from [from] on whose x is not below [x], or the number of
  // rows: what `data.lowerBound` finds, but searched outwards from the row
  // [guess]. A good guess takes two or three comparisons, all in rows that are
  // read next, where a search of the whole store takes twenty for a million
  // rows.
  static int _search(ChartData data, double x, int from, int guess) {
    final int end = data.length;
    if (from >= end) return end;
    int lo = from;
    int hi = end;
    int step = 1;
    final int probe = math.min(guess, end - 1);
    if (data.x(probe) < x) {
      lo = probe + 1;
      while (lo + step < end) {
        if (data.x(lo + step) >= x) {
          hi = lo + step;
          break;
        }
        lo += step + 1;
        step *= 2;
      }
    } else {
      hi = probe;
      while (hi - step >= from) {
        if (data.x(hi - step) < x) {
          lo = hi - step + 1;
          break;
        }
        hi -= step;
        step *= 2;
      }
    }
    while (lo < hi) {
      final int mid = (lo + hi) >> 1;
      if (data.x(mid) < x) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }
}
