import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Picks the colour of one bar from its row: its [index], its [x] and its
/// value [y], whichever way the bars point.
typedef ChartBarColor = Color? Function(int index, double x, double y);

/// The thickness of one bar in logical pixels, across the direction it grows.
///
/// Use `BarWidth.fixed(12)` for a constant width or `BarWidth(max: 24)`
/// to cap the width calculated from [BarSeries.widthFactor]. For a horizontal
/// bar or a timeline this controls the height. In a [BarGroup] it applies
/// to each bar, excluding the gap.
///
/// A fixed width or a minimum can make adjacent rows overlap when zoomed
/// out. Use only a maximum to let the bars shrink as the chart fills up.
@immutable
class BarWidth {
  /// Limits the automatic width after the group has made room for its gaps.
  const BarWidth({this.min = 0, this.max = double.infinity})
    : assert(min >= 0 && min < double.infinity),
      assert(max > 0 && max >= min);

  /// Keeps each bar [pixels] logical pixels thick through zooms and resizes.
  const BarWidth.fixed(double pixels) : this(min: pixels, max: pixels);

  /// The minimum thickness. Zero lets bars shrink without a lower limit.
  final double min;

  /// The maximum thickness. Defaults to no upper limit.
  final double max;

  @override
  bool operator ==(Object other) => other is BarWidth && min == other.min && max == other.max;

  @override
  int get hashCode => Object.hash(min, max);
}

/// Bars, one per row of a [ChartData].
///
/// Each bar is centred on its x value (plus [offset]). Its automatic width
/// is [widthFactor] × [step] data units. Use [width] to set a size or limits
/// in logical pixels. It spans from [baseline] — or from the value in
/// [baseColumn], for floating and stacked bars — to its y value.
///
/// With [direction] set to `Axis.horizontal` the bars lie down: the rows run
/// along the vertical scale and the values along the horizontal one. The
/// data stays as it is; [xScale] is still the horizontal scale and [yScale]
/// the vertical one. Pair such a chart with
/// `ChartCrosshair(mode: ChartHitMode.nearestY)`.
///
/// Several series side by side: put them in a [BarGroup]. Stacked: give the
/// upper series a [baseColumn] holding the top of the series below (see
/// `ChartData.stacked`).
///
/// A timeline is bars that lie, each from a start in [baseColumn] to an end,
/// on a time scale. Rows with the same x share a row of the chart, as tasks
/// that follow each other in one lane do, and a pointer finds the bar it is
/// on:
///
/// ```dart
/// Chart(
///   x: const ChartScale.time(),
///   y: ChartScale.band(labels: lanes, reversed: true),
///   children: [
///     BarSeries(
///       data: ChartData.from<Task>(
///         tasks,
///         x: (Task t) => t.lane.toDouble(),
///         y: (Task t) => t.end.chartValue,
///         more: [(Task t) => t.start.chartValue],
///       ),
///       baseColumn: 1,
///       direction: Axis.horizontal,
///       cornerRadius: 4,
///       roundBase: true,
///     ),
///   ],
/// )
/// ```
class BarSeries extends StatelessWidget {
  /// Creates a bar series.
  const BarSeries({
    super.key,
    required this.data,
    this.column = 0,
    this.baseColumn,
    this.baseline = 0,
    this.direction = Axis.vertical,
    this.id,
    this.label,
    this.color,
    this.colorOf,
    this.widthFactor = 0.7,
    this.width,
    this.step,
    this.offset = 0,
    this.cornerRadius = 0,
    this.roundBase = false,
    this.visible = true,
    this.xScale = kChartX,
    this.yScale = kChartY,
    this.clip = true,
    this.isolate = true,
  });

  /// The data to plot.
  final ChartData data;

  /// The value column holding the top of each bar.
  final int column;

  /// The value column holding the bottom of each bar; null uses [baseline].
  final int? baseColumn;

  /// The value bars grow from when [baseColumn] is null.
  ///
  /// On a scale that cannot show this value, such as zero on a logarithmic
  /// scale, bars grow from the edge of the plot.
  final double baseline;

  /// The direction the bars grow in: `Axis.vertical` for columns (the
  /// default), `Axis.horizontal` for bars that lie down.
  final Axis direction;

  /// Identifier of the series.
  final Object? id;

  /// Name of the series, for legends and tooltips.
  final String? label;

  /// Bar colour. Defaults to the colour the palette of the chart theme has
  /// for the place of the series in the chart.
  final Color? color;

  /// Per-bar colour; return null to use [color].
  final ChartBarColor? colorOf;

  /// Bar width as a fraction of [step]. Defaults to `0.7`. In a [BarGroup]
  /// the group decides how wide its bars are.
  final double widthFactor;

  /// Fixes or limits the thickness of a bar in logical pixels. For example,
  /// `width: const BarWidth.fixed(16)` keeps bars 16 pixels wide while zooming.
  ///
  /// In a [BarGroup], set [BarGroup.width] on the group. Automatic axis
  /// ranges still reserve the original [widthFactor] × [step] in data units.
  final BarWidth? width;

  /// Distance between bars in data units. Defaults to the distance between
  /// the first two rows.
  final double? step;

  /// Shift of every bar in data units. To put series side by side, a
  /// [BarGroup] works it out.
  final double offset;

  /// Radius of the corners at the end of each bar that points away from its
  /// base, in logical pixels. Defaults to `0`.
  final double cornerRadius;

  /// Whether [cornerRadius] also rounds the corners at the base of each bar:
  /// for floating bars such as the spans of a timeline. Defaults to false,
  /// which suits bars that stand on a baseline or on the layer below them.
  final bool roundBase;

  /// Whether the series is shown; a hidden series stays listed for legends.
  final bool visible;

  /// Id of the horizontal scale.
  final Object xScale;

  /// Id of the vertical scale.
  final Object yScale;

  /// Whether the bars are clipped to the plot area.
  final bool clip;

  /// Whether the series paints into its own compositing layer.
  final bool isolate;

  @override
  Widget build(BuildContext context) {
    final BarGroupSlot? place = context.dependOnInheritedWidgetOfExactType<BarGroupSlot>();
    final BarWidth? sizing = place == null ? width : place.width;
    return ChartPaint(
      id: id,
      label: label,
      color: color,
      visible: visible,
      clip: clip,
      isolate: isolate,
      painter: BarSeriesPainter(
        data: data,
        column: column,
        baseColumn: baseColumn,
        baseline: baseline,
        direction: direction,
        color: color,
        colorOf: colorOf,
        widthFactor: place?.widthFactor ?? widthFactor,
        width: sizing,
        controller: sizing == null ? null : ChartScope.of(context).controller,
        step: step ?? place?.step ?? (place == null ? null : _bandStep(context)),
        offset: offset,
        place: place?.index ?? 0,
        places: place?.count ?? 1,
        gap: place?.gap ?? 0,
        cornerRadius: cornerRadius,
        roundBase: roundBase,
        xScale: xScale,
        yScale: yScale,
      ),
    );
  }

  // Bands are one unit apart. A series that has no bar in some of them would
  // take its own first two rows for the distance.
  double? _bandStep(BuildContext context) {
    final Object rows = direction == Axis.vertical ? xScale : yScale;
    final ChartController controller = ChartScope.of(context).controller;
    return controller.scale(rows).scale is BandScale ? 1 : null;
  }
}

/// Bars of several series side by side.
///
/// Each of the [children] has a place of its own at every row, in the order
/// of the list and in the direction of the scale. The group shares the width
/// out, so no series needs an `offset`:
///
/// ```dart
/// BarGroup(
///   children: [
///     BarSeries(data: online, label: 'Online'),
///     BarSeries(data: store, label: 'Store'),
///   ],
/// )
/// ```
///
/// A hidden series gives its place up to the others. Bars that share a place,
/// such as the layers of a stack, go into one child:
///
/// ```dart
/// BarGroup(
///   children: [
///     ChartStack(children: [BarSeries(data: a1), BarSeries(data: a2, baseColumn: 1)]),
///     ChartStack(children: [BarSeries(data: b1), BarSeries(data: b2, baseColumn: 1)]),
///   ],
/// )
/// ```
///
/// A crosshair and a tooltip treat the bars of a group as one row: a pointer
/// on any of them picks them all, unless the crosshair picks by position, as
/// `ChartCrosshair.point` does.
class BarGroup extends StatelessWidget {
  /// Creates a group of bars.
  const BarGroup({
    super.key,
    required this.children,
    this.widthFactor = 0.8,
    this.width,
    this.gap = 2,
    this.step,
  }) : assert(widthFactor > 0, 'BarGroup: widthFactor must be positive'),
       assert(gap >= 0, 'BarGroup: gap must not be negative');

  /// The series, one for each place. A [BarSeries] may be inside a
  /// `ChartAppear` or a `ChartStack`.
  final List<Widget> children;

  /// Width of the whole group as a fraction of the distance between rows.
  /// Defaults to `0.8`. It takes the place of `BarSeries.widthFactor`.
  final double widthFactor;

  /// Sets or limits the width of each visible bar in logical pixels.
  ///
  /// For example, `width: const BarWidth(max: 24), gap: 4` keeps two bars
  /// together in the middle of a wide band, at most 52 pixels across.
  /// The group controls this for all its children, including stacked layers.
  final BarWidth? width;

  /// Room between two bars of the group, in logical pixels. Defaults to `2`.
  /// Where the bars are narrow it shrinks with them.
  final double gap;

  /// Distance between rows in data units, for each series that does not say
  /// so itself. Defaults to one band on a band scale, and otherwise to the
  /// distance between the first two rows of each series. Give it where the
  /// first rows of a series lie further apart than those of the others.
  final double? step;

  // Whether [child] shows a bar, as far as its own widgets tell.
  static bool _shows(Widget child) => switch (child) {
    BarSeries() => child.visible,
    ChartAppear() => _shows(child.child),
    ChartStack() => child.children.any(_shows),
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    final int count = children.where(_shows).length;
    final List<Widget> placed = <Widget>[];
    int index = 0;
    for (final Widget child in children) {
      placed.add(
        BarGroupSlot(
          key: child.key == null ? null : ValueKey<Key>(child.key!),
          // One that is hidden stays in the chart, for its legend.
          index: math.min(index, math.max(0, count - 1)),
          count: math.max(1, count),
          widthFactor: widthFactor,
          width: width,
          gap: gap,
          step: step,
          child: child,
        ),
      );
      if (_shows(child)) index++;
    }
    return ChartStack(children: placed);
  }
}

/// Positions [child] in one slot of a group of bars.
///
/// Prefer [BarGroup] when the bars are together. Use a slot for each series
/// when another layer, such as a line, must paint between the bars. Give all
/// slots the same [count], [widthFactor], [width], [gap] and [step].
class BarGroupSlot extends InheritedWidget {
  /// Assigns the bars in [child] to [index] among [count] visible slots.
  const BarGroupSlot({
    super.key,
    required this.index,
    required this.count,
    this.widthFactor = 0.8,
    this.width,
    this.gap = 2,
    this.step,
    required super.child,
  }) : assert(index >= 0 && index < count),
       assert(widthFactor > 0),
       assert(gap >= 0);

  /// Zero-based position in the direction of the scale.
  final int index;

  /// Number of slots at each row.
  final int count;

  /// Fraction of a step the group takes before applying [width].
  final double widthFactor;

  /// Thickness of each bar, excluding the gap.
  final BarWidth? width;

  /// Gap between adjacent bars in logical pixels.
  final double gap;

  /// Distance between rows in data units.
  final double? step;

  @override
  bool updateShouldNotify(BarGroupSlot oldWidget) =>
      oldWidget.index != index ||
      oldWidget.count != count ||
      oldWidget.widthFactor != widthFactor ||
      oldWidget.width != width ||
      oldWidget.gap != gap ||
      oldWidget.step != step;
}

/// Paints a [BarSeries]. Built entirely on the public [ChartSeriesPainter]
/// contract.
class BarSeriesPainter extends ChartSeriesPainter {
  /// Creates a bar painter.
  BarSeriesPainter({
    required this.data,
    this.column = 0,
    this.baseColumn,
    this.baseline = 0,
    this.direction = Axis.vertical,
    this.color,
    this.colorOf,
    this.widthFactor = 0.7,
    this.width,
    this.controller,
    this.step,
    this.offset = 0,
    this.place = 0,
    this.places = 1,
    this.gap = 0,
    this.cornerRadius = 0,
    this.roundBase = false,
    super.xScale,
    super.yScale,
  }) : assert(places > 0 && place >= 0 && place < places, 'BarSeriesPainter: no such place'),
       super(data: data);

  /// The data to plot.
  final ChartData data;

  /// The value column holding the top of each bar.
  final int column;

  /// The value column holding the bottom of each bar.
  final int? baseColumn;

  /// The value bars grow from.
  final double baseline;

  /// The direction the bars grow in.
  final Axis direction;

  /// Bar colour; null uses `ChartPaintContext.seriesColor`.
  final Color? color;

  /// Per-bar colour.
  final ChartBarColor? colorOf;

  /// Bar width as a fraction of the step, or the width of all [places]
  /// together.
  final double widthFactor;

  /// The thickness of an individual bar in logical pixels.
  final BarWidth? width;

  /// Provides the live scale for [valueAt] and visible-range queries when
  /// [width] is set. [BarSeries] supplies it automatically. Without a view
  /// these data-space queries use [widthFactor] and [step].
  final ChartController? controller;

  /// Distance between bars in data units.
  final double? step;

  /// Shift of every bar in data units.
  final double offset;

  /// Which of the [places] side by side the bars are in, from 0.
  final int place;

  /// How many bars stand side by side at each row: see [BarGroup].
  final int places;

  /// Room between two bars side by side, in logical pixels.
  final double gap;

  /// Corner radius in logical pixels.
  final double cornerRadius;

  /// Whether the corners at the base of each bar are rounded too.
  final bool roundBase;

  double get _step {
    final double? s = step;
    if (s != null) return s;
    if (data case final HistogramData bins) return bins.binWidth;
    if (data.length >= 2 && data.isSorted) {
      final double d = data.x(1) - data.x(0);
      if (d > 0) return d;
    }
    return 1;
  }

  // Half of the width that a bar has for itself, in data units.
  double get _half => _step * widthFactor / places / 2;

  // How far the bars are from their rows, in data units.
  double get _shift =>
      places == 1 ? offset : offset + _step * widthFactor * ((place + 0.5) / places - 0.5);

  bool get _horizontal => direction == Axis.horizontal;

  // The scale the rows run along, and the scale their values are on.
  Object get _argumentScale => _horizontal ? yScale : xScale;
  Object get _valueScale => _horizontal ? xScale : yScale;

  double _base(int i) {
    final int? c = baseColumn;
    return c == null ? baseline : data.value(i, c);
  }

  // The axis still fits data-space slots. Once a plot exists, a visible-only
  // value range and a value lookup can use the actual screen-space edges.
  _PixelBars? get _liveBars {
    if (width == null) return null;
    final ChartScaleView? along = controller?.liveScaleView(_argumentScale);
    return along == null || along.extent <= 0 ? null : _PixelBars(this, along);
  }

  (int, int) _rows(ChartRange window, _PixelBars? pixels) {
    if (!data.isSorted) return (0, data.length);
    if (pixels != null) return pixels.rows(window);
    final double shift = _shift;
    final double half = _half;
    return data.indexRange(window.min - shift - half, window.max - shift + half, overscan: 0);
  }

  @override
  bool shouldRepaint(BarSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      oldDelegate.baseColumn != baseColumn ||
      oldDelegate.baseline != baseline ||
      oldDelegate.direction != direction ||
      oldDelegate.color != color ||
      oldDelegate.colorOf != colorOf ||
      oldDelegate.widthFactor != widthFactor ||
      oldDelegate.width != width ||
      oldDelegate.step != step ||
      oldDelegate.offset != offset ||
      oldDelegate.place != place ||
      oldDelegate.places != places ||
      oldDelegate.gap != gap ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.roundBase != roundBase;

  @override
  bool shouldRescale(BarSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      oldDelegate.baseColumn != baseColumn ||
      oldDelegate.baseline != baseline ||
      oldDelegate.direction != direction ||
      oldDelegate.widthFactor != widthFactor ||
      oldDelegate.width != width ||
      (width != null && oldDelegate.gap != gap) ||
      oldDelegate.step != step ||
      oldDelegate.offset != offset ||
      oldDelegate.place != place ||
      oldDelegate.places != places;

  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) {
    if (data.isEmpty) return null;
    final ChartRange? argumentWindow = _horizontal ? yWindow : xWindow;
    final ChartRange? valueWindow = _horizontal ? xWindow : yWindow;
    final double half = _half;
    final double shift = _shift;
    int start = 0;
    int end = data.length;
    if (argumentWindow != null) (start, end) = _rows(argumentWindow, _liveBars);
    ChartRange? value = data.valueExtent(
      column: column,
      start: start,
      end: end,
      within: valueWindow,
    );
    final int? base = baseColumn;
    if (base == null) {
      // A baseline the scale cannot show (zero on a logarithmic scale) does
      // not count; the bars are then drawn from the edge of the plot.
      if (valueWindow?.contains(baseline) ?? true) value = value?.include(baseline);
    } else {
      value = ChartRange.merge(
        value,
        data.valueExtent(column: base, start: start, end: end, within: valueWindow),
      );
    }
    final ChartRange? rows = argumentWindow == null
        ? data.xExtent
        : data.xExtentWithin(argumentWindow.shift(-shift));
    final ChartRange? argument = rows == null
        ? null
        : ChartRange(rows.min + shift - half, rows.max + shift + half);
    return _horizontal
        ? ChartDataBounds(x: value, y: argument)
        : ChartDataBounds(x: argument, y: value);
  }

  /// The value of the bar at [x], or null between two bars. Bars that lie
  /// down have no value at an x.
  @override
  double? valueAt(double x) {
    if (_horizontal) return null;
    final _PixelBars? pixels = _liveBars;
    if (pixels != null) {
      final double at = pixels.along.toPixel(x);
      if (!at.isFinite) return null;
      final int i = pixels.nearest(at);
      if (i < 0) return null;
      final _Span span = pixels.span(i);
      if ((at - span.centre).abs() > span.half) return null;
      final double value = data.value(i, column);
      return value.isFinite && _base(i).isFinite ? value : null;
    }
    final double shift = _shift;
    final int i = data.nearestIndex(x - shift);
    if (i < 0) return null;
    final double centre = data.x(i) + shift;
    if ((x - centre).abs() > _half) return null;
    final double v = data.value(i, column);
    return v.isNaN ? null : v;
  }

  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    // The rows run along one scale, so none of them is the one at a position
    // on the other.
    final ChartHitMode other = _horizontal ? ChartHitMode.nearestX : ChartHitMode.nearestY;
    if (data.isEmpty || query.mode == other) return;
    final ChartView view = query.view;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    final ChartScaleView along = view.scale(_argumentScale);
    final ChartScaleView across = view.scale(_valueScale);
    final double pointer = _horizontal ? query.position.dy : query.position.dx;
    final _PixelBars? pixels = width == null ? null : _PixelBars(this, along);
    final int nearest =
        pixels?.nearest(pointer) ?? data.nearestIndex(along.toValue(pointer) - _shift);
    if (nearest < 0) return;
    final int i = _amongShared(nearest, query, along, across, pixels);
    final Rect? rect = _rectOf(i, data.value(i, column), along, across, _half, pixels);
    if (rect == null) return;
    final Offset position = _tipOf(i, along, across, rect);
    final double thickness = _horizontal ? rect.height : rect.width;
    final double middle = _horizontal ? rect.center.dy : rect.center.dx;
    final double distance = query.mode == ChartHitMode.nearest
        ? (rect.contains(query.position) ? 0 : (position - query.position).distance)
        : math.max(0, (pointer - middle).abs() - thickness / 2);
    if (distance > query.maxDistance) return;
    hits.add(_hitOf(i, rect, position, distance));
  }

  // The row a pointer means among the rows that share a place with row
  // [nearest]: the spans of one lane of a timeline. That is the bar the
  // pointer is on, or else the one closest to it: by its distance from the
  // bar when a point is asked for, and along the values otherwise. Where
  // several are as close, the one drawn last is on top. A row that shares
  // its place with no other is the answer itself.
  int _amongShared(
    int nearest,
    ChartHitQuery query,
    ChartScaleView along,
    ChartScaleView across,
    _PixelBars? pixels,
  ) {
    // A fixed width or a lower limit can reach into an adjacent row. Test
    // covering bars from the front so a shorter bar cannot hide a taller
    // neighbour from the pointer.
    if (pixels != null && query.mode == ChartHitMode.nearest) {
      final double at = _horizontal ? query.position.dy : query.position.dx;
      final (int start, int end) = data.isSorted ? pixels.rowsAt(at, at) : (0, data.length);
      for (int i = end - 1; i >= start; i--) {
        final Rect? rect = _rectOf(i, data.value(i, column), along, across, _half, pixels);
        if (rect != null && rect.contains(query.position)) return i;
      }
    }
    if (!data.isSorted) return nearest;
    final double place = data.x(nearest);
    int first = nearest;
    int last = nearest;
    while (first > 0 && data.x(first - 1) == place) {
      first--;
    }
    while (last < data.length - 1 && data.x(last + 1) == place) {
      last++;
    }
    if (first == last) return nearest;
    final Offset at = query.position;
    final double half = _half;
    int best = nearest;
    double bestDistance = double.infinity;
    for (int i = first; i <= last; i++) {
      final Rect? rect = _rectOf(i, data.value(i, column), along, across, half, pixels);
      if (rect == null) continue;
      final double dx = math.max(0, math.max(rect.left - at.dx, at.dx - rect.right));
      final double dy = math.max(0, math.max(rect.top - at.dy, at.dy - rect.bottom));
      final double distance = query.mode == ChartHitMode.nearest
          ? Offset(dx, dy).distance
          : (_horizontal ? dx : dy);
      if (distance <= bestDistance) {
        bestDistance = distance;
        best = i;
      }
    }
    return best;
  }

  @override
  void visitMarks(ChartView view, bool Function(ChartHit mark) visit) {
    if (data.isEmpty || !view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) {
      return;
    }
    final ChartScaleView along = view.scale(_argumentScale);
    final ChartScaleView across = view.scale(_valueScale);
    final double half = _half;
    final _PixelBars? pixels = width == null ? null : _PixelBars(this, along);
    final (int start, int end) = _rows(along.range, pixels);
    for (int i = start; i < end; i++) {
      final Rect? rect = _rectOf(i, data.value(i, column), along, across, half, pixels);
      if (rect == null) continue;
      if (!visit(_hitOf(i, rect, _tipOf(i, along, across, rect), 0))) return;
    }
  }

  // Where the value of row [i] is drawn: the middle of the end of its bar.
  Offset _tipOf(int i, ChartScaleView along, ChartScaleView across, Rect rect) {
    final double centre = width == null
        ? along.toPixel(data.x(i) + _shift)
        : (_horizontal ? rect.center.dy : rect.center.dx);
    final double end = across.toPixel(data.value(i, column));
    return _horizontal ? Offset(end, centre) : Offset(centre, end);
  }

  ChartHit _hitOf(int i, Rect rect, Offset position, double distance) {
    final double value = data.value(i, column);
    return ChartHit(
      x: _horizontal ? value : data.x(i),
      y: _horizontal ? data.x(i) : value,
      position: position,
      distance: distance,
      index: i,
      rect: rect,
      base: _base(i),
      bin: data is HistogramData ? (data as HistogramData).binAt(i) : null,
      share: data.shareAt(i, column: column),
      valueAxis: direction,
    );
  }

  // A pixel coordinate kept within reach of the plot. A value the scale
  // cannot show, such as zero on a logarithmic scale, maps to infinity; it is
  // drawn at the edge it lies beyond.
  static double _near(double pixel, double extent) => pixel.clamp(-extent, extent * 2);

  // The rectangle of the bar in row [i] with the value [value], or null when
  // the row is a gap: a missing value or base, or a value the scale cannot
  // show. [along] is the scale the rows run on, [across] the one of the
  // values.
  Rect? _rectOf(
    int i,
    double value,
    ChartScaleView along,
    ChartScaleView across,
    double half,
    _PixelBars? pixels,
  ) {
    final double end = across.toPixel(value);
    final double start = _base(i);
    if (!end.isFinite || start.isNaN) return null;
    final double base = _near(across.toPixel(start), across.extent);
    if (pixels != null) {
      final _Span span = pixels.span(i);
      final double from = span.centre - span.half;
      final double to = span.centre + span.half;
      if (!from.isFinite || !to.isFinite) return null;
      return _horizontal
          ? Rect.fromPoints(Offset(base, from), Offset(end, to))
          : Rect.fromPoints(Offset(from, base), Offset(to, end));
    }
    final double centre = data.x(i) + _shift;
    double from = _near(along.toPixel(centre - half), along.extent);
    double to = _near(along.toPixel(centre + half), along.extent);
    if (from.isNaN || to.isNaN) return null;
    if (gap > 0 && places > 1) {
      // At least half of its place is left to a bar.
      final double inset = (to - from).sign * math.min(gap / 2, (to - from).abs() / 4);
      from += inset;
      to -= inset;
    }
    return _horizontal
        ? Rect.fromPoints(Offset(base, from), Offset(end, to))
        : Rect.fromPoints(Offset(from, base), Offset(to, end));
  }

  @override
  bool hitTest(Offset position, ChartView view) => false;

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    if (data.isEmpty || !view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) {
      return;
    }
    final ChartScaleView along = view.scale(_argumentScale);
    final ChartScaleView across = view.scale(_valueScale);
    if (along.extent <= 0 || across.extent <= 0) return;
    final double half = _half;
    final double shift = _shift;
    final _PixelBars? pixels = width == null ? null : _PixelBars(this, along);
    final (int start, int end) = _rows(along.range, pixels);
    if (end <= start) return;
    final Color color = this.color ?? context.seriesColor;

    final double barPixels = along.lengthToPixels(half * 2, at: data.x(start));
    final Paint paint = Paint()..style = PaintingStyle.fill;
    final Map<Color, ui.Path> paths = <Color, ui.Path>{};
    ui.Path pathFor(Color c) => paths[c] ??= ui.Path();

    final bool canReduce = width == null || (width!.min == 0 && width!.max >= 1);
    if (canReduce && barPixels < 1 && data.isSorted && colorOf == null && baseColumn == null) {
      // More bars than pixels: one bar per pixel that covers the extremes.
      final double base = _near(across.toPixel(baseline), across.extent);
      final ui.Path path = pathFor(color);
      final bool ascending = along.toPixel(along.max) >= along.toPixel(along.min);
      int row = start;
      for (int k = 0; k < along.extent.ceil() && row < end; k++) {
        final double edge = ascending
            ? along.toValue(k + 1.0)
            : along.toValue(along.extent - (k + 1.0));
        final int rowEnd = math.min(end, math.max(row, data.lowerBound(edge - shift)));
        if (rowEnd <= row) continue;
        final (double lo, double hi) = data.minMax(row, rowEnd, column: column);
        if (lo <= hi) {
          final double from = ascending ? k.toDouble() : along.extent - (k + 1.0);
          final double low = _near(across.toPixel(lo), across.extent);
          final double high = _near(across.toPixel(hi), across.extent);
          final double near = math.min(base, math.min(low, high));
          final double far = math.max(base, math.max(low, high));
          path.addRect(
            _horizontal
                ? Rect.fromLTRB(near, from, far, from + 1)
                : Rect.fromLTRB(from, near, from + 1, far),
          );
        }
        row = rowEnd;
      }
    } else {
      // A minimum (including a fixed width) can put adjacent rows on top
      // of one another. Batching by colour would change their paint order.
      final ui.Path? single = colorOf != null && (width?.min ?? 0) > 0 ? ui.Path() : null;
      for (int i = start; i < end; i++) {
        final double value = data.value(i, column);
        final Rect? rect = _rectOf(i, value, along, across, half, pixels);
        if (rect == null) continue;
        final double thickness = _horizontal ? rect.height : rect.width;
        final double r = math.min(cornerRadius, (pixels == null ? barPixels : thickness) / 2);
        final Color fill = colorOf?.call(i, data.x(i), value) ?? color;
        final ui.Path path = single ?? pathFor(fill);
        if (r > 0 && roundBase) {
          // Both ends are round, so each has half the length of the bar at
          // most.
          final double length = _horizontal ? rect.width : rect.height;
          path.addRRect(RRect.fromRectAndRadius(rect, Radius.circular(math.min(r, length / 2))));
        } else if (r > 0) {
          // Round only the end that points away from the base.
          final double tip = across.toPixel(value);
          final Radius corner = Radius.circular(
            math.min(r, _horizontal ? rect.width : rect.height),
          );
          final bool up = !_horizontal && tip <= rect.center.dy;
          final bool down = !_horizontal && !up;
          final bool right = _horizontal && tip >= rect.center.dx;
          final bool left = _horizontal && !right;
          path.addRRect(
            RRect.fromRectAndCorners(
              rect,
              topLeft: up || left ? corner : Radius.zero,
              topRight: up || right ? corner : Radius.zero,
              bottomLeft: down || left ? corner : Radius.zero,
              bottomRight: down || right ? corner : Radius.zero,
            ),
          );
        } else {
          path.addRect(rect);
        }
        if (single != null) {
          context.canvas.drawPath(single, paint..color = fill);
          single.reset();
        }
      }
    }
    paths.forEach((Color c, ui.Path path) {
      paint.color = c;
      context.canvas.drawPath(path, paint);
    });
  }
}

// A bar along its row axis, in logical pixels.
typedef _Span = ({double centre, double half});

// One layout per view. Recentring the whole group after sizing its bars
// keeps the gap independent of zoom, even on reversed and mirrored scales.
class _PixelBars {
  _PixelBars(this.bars, this.along);

  final BarSeriesPainter bars;
  final ChartScaleView along;
  late final BarWidth width = bars.width!;
  late final bool _linear =
      along.scale is LinearScale || along.scale is TimeScale || along.scale is BandScale;
  late final double _direction = along.scaledToPixel(along.scaledMin) == 0 ? 1 : -1;
  late final double _half = bars._half;
  late final _Span? _common = width.min == width.max || _linear
      ? _place(2 * _half * along.pixelsPerUnit)
      : null;

  // Here centre is relative to the centre of the group. The same amount
  // of room as in BarGroup is left for the gap before limiting thickness.
  _Span _place(double slot) {
    final double gap = bars.places == 1 ? 0 : bars.gap;
    final double natural = slot - math.min(gap, slot / 2);
    final double size = natural.clamp(width.min, width.max);
    final double place = bars.place - (bars.places - 1) / 2;
    return (centre: place * _direction * (size + math.min(gap, size)), half: size / 2);
  }

  _Span span(int index) {
    final double x = bars.data.x(index) + bars.offset;
    final double centre = along.toPixel(x);
    final _Span slot = _common ?? _place(_localWidth(x, centre));
    return (centre: centre + slot.centre, half: slot.half);
  }

  double _localWidth(double x, double centre) {
    final double left = along.toPixel(x - _half);
    final double right = along.toPixel(x + _half);
    if (left.isFinite && right.isFinite) return (right - left).abs();
    // A slot can cross zero on a log scale. Mirror its finite half.
    final double side = right.isFinite ? right : left;
    return side.isFinite ? 2 * (side - centre).abs() : 0;
  }

  // Include partially visible bars even when their centres are off screen.
  // On non-linear scales a slot can vary with x, so narrow the candidates
  // with the scale first and trim their actual edges at either end.
  (int, int) rows(ChartRange window) {
    final double a = along.toPixel(window.min);
    final double b = along.toPixel(window.max);
    return rowsAt(math.min(a, b), math.max(a, b));
  }

  (int, int) rowsAt(double left, double right) {
    final _Span? slot = _common;
    final double margin = slot?.half ?? (width.max.isFinite ? width.max : width.min) * bars.places;
    final double shift = slot?.centre ?? 0;
    final double padding = slot == null && !width.max.isFinite ? _half * bars.places : 0;
    final double lo = along.toValue(left - shift - margin) - bars.offset;
    final double hi = along.toValue(right - shift + margin) - bars.offset;
    var (first, last) = bars.data.indexRange(
      math.min(lo, hi) - padding,
      math.max(lo, hi) + padding,
      overscan: 0,
    );
    if (slot == null) {
      bool outside(int i) {
        final _Span mark = span(i);
        return !mark.centre.isFinite ||
            mark.centre + mark.half < left ||
            mark.centre - mark.half > right;
      }

      while (first < last && outside(first)) {
        first++;
      }
      while (last > first && outside(last - 1)) {
        last--;
      }
    }
    return (first, last);
  }

  int nearest(double pixel) {
    final ChartData data = bars.data;
    final double target = along.toValue(pixel - (_common?.centre ?? 0)) - bars.offset;
    if (_linear) return data.nearestIndex(target);
    // Compare distances on screen on logarithmic and custom scales.
    final int split = data.isSorted ? data.lowerBound(target) : 0;
    final int first = data.isSorted ? math.max(0, split - 1) : 0;
    final int end = data.isSorted ? math.min(data.length, split + 1) : data.length;
    int best = -1;
    double distance = double.infinity;
    for (int i = first; i < end; i++) {
      final double d = (span(i).centre - pixel).abs();
      if (d < distance) {
        distance = d;
        best = i;
      }
    }
    return best;
  }
}
