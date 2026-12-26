import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Picks the colour of one cell of a heatmap: the [row] of the data it is
/// in, its value [column] and its [value].
typedef ChartCellColor = Color? Function(int row, int column, double value);

/// A heatmap: a grid of cells, each coloured by its value.
///
/// A row of the [ChartData] is one position along x and each of its value
/// columns one position along y: the cell of row `i` and value column `j` is
/// centred on `data.x(i)` and on `j`. It is [step] data units wide and one
/// unit high, so a band scale with a name for each value column is the usual
/// vertical scale:
///
/// ```dart
/// Chart(
///   x: const ChartScale.band(),
///   y: ChartScale.band(labels: weekdays),
///   children: [
///     HeatmapSeries(data: ChartData.fromColumns(visitsByWeekdayAndHour)),
///     const ChartCrosshair.point(),
///     const ChartTooltip(),
///   ],
/// )
/// ```
///
/// The colour of a cell is read off [colors], which stand for the values
/// from [min] to [max]: all the values of the data, unless given. With
/// [steps] the values fall into that many bands of one colour each. A value
/// of NaN leaves its cell out.
///
/// A `ChartLegend` shows the colours with the values they stand for.
/// `ChartCrosshair.point` and a `ChartTooltip` answer for the cell under the
/// pointer: a cell is picked by position, so the series answers to
/// `ChartHitMode.nearest` alone. `ChartDataLabels` with
/// `ChartDataLabelPosition.center` writes each value in its cell.
///
/// For a calendar, lay the days out with `ChartData.calendar` and give the
/// series a [step] of a week:
///
/// ```dart
/// Chart(
///   x: const ChartScale.time(utc: true),
///   y: ChartScale.band(labels: weekdays, reversed: true),
///   children: [
///     HeatmapSeries(
///       data: ChartData.calendar(commitsByDay),
///       step: ChartData.millisecondsPerWeek,
///       gap: 3,
///       cornerRadius: 2,
///     ),
///   ],
/// )
/// ```
class HeatmapSeries extends StatelessWidget {
  /// Creates a heatmap.
  const HeatmapSeries({
    super.key,
    required this.data,
    this.columns,
    this.labels,
    this.colors,
    this.min,
    this.max,
    this.steps,
    this.colorOf,
    this.format,
    this.step,
    this.gap = 1,
    this.cornerRadius = 0,
    this.id,
    this.label,
    this.color,
    this.visible = true,
    this.xScale = kChartX,
    this.yScale = kChartY,
    this.clip = true,
    this.isolate = true,
  }) : assert(steps == null || steps >= 2, 'A heatmap in steps has two or more'),
       assert(colors == null || colors.length > 0, 'A heatmap needs a colour');

  /// The data to plot: a row for each position along x, a value column for
  /// each position along y. See `ChartData.fromRows`, `ChartData.fromColumns`
  /// and `ChartData.calendar`.
  final ChartData data;

  /// The value columns to show, from the first position on the y scale on.
  /// Defaults to all of them, in their order.
  final List<int>? columns;

  /// The names of the lines of cells, one for each position along y. A
  /// tooltip shows the name of the line a cell is in.
  final List<String>? labels;

  /// The colours the values are shown in, from the lowest to the highest: a
  /// value in between gets a colour in between. Defaults to two: a tint of
  /// [color] that is close to the background, light or dark as the chart
  /// theme is, and [color] itself.
  final List<Color>? colors;

  /// The value the first of [colors] stands for; lower values get it too.
  /// Defaults to the lowest value of the data.
  final double? min;

  /// The value the last of [colors] stands for; higher values get it too.
  /// Defaults to the highest value of the data.
  final double? max;

  /// How many bands of equal width the values from [min] to [max] fall into,
  /// each drawn in one colour. Null, the default, shades every value on its
  /// own.
  final int? steps;

  /// Per-cell colour; return null for the colour the value has in [colors].
  final ChartCellColor? colorOf;

  /// Writes a value for the legend. Defaults to as many decimals as tell
  /// its entries apart, written as the `ChartLocale` of the app says.
  final ChartValueFormatter? format;

  /// The width of a cell in data units: the distance between two rows.
  /// Defaults to the distance between the first two.
  final double? step;

  /// The room between two cells, in logical pixels. Cells too small for it
  /// touch.
  final double gap;

  /// Radius of the corners of a cell, in logical pixels.
  final double cornerRadius;

  /// Identifier of the series.
  final Object? id;

  /// Name of the series, for tooltips.
  final String? label;

  /// The colour the default [colors] are made of. Defaults to the first
  /// colour of the palette of the chart theme.
  final Color? color;

  /// Whether the series is shown; a hidden series stays listed for legends.
  final bool visible;

  /// Id of the horizontal scale.
  final Object xScale;

  /// Id of the vertical scale.
  final Object yScale;

  /// Whether the cells are clipped to the plot area.
  final bool clip;

  /// Whether the series paints into its own compositing layer.
  final bool isolate;

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    final List<Color> palette = theme.palette;
    final Color base =
        color ?? (palette.isEmpty ? ChartThemeData.defaultPalette.first : palette.first);
    // The low end fades towards the background: white under dark text, black
    // under light text. Opaque, so a label on a cell can tell how dark it is.
    final Color ground = theme.foreground.computeLuminance() > 0.5
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return ChartPaint(
      id: id,
      label: label,
      color: base,
      visible: visible,
      clip: clip,
      isolate: isolate,
      painter: HeatmapSeriesPainter(
        data: data,
        columns: columns,
        labels: labels,
        colors: colors ?? <Color>[Color.lerp(base, ground, 0.88)!, base],
        min: min,
        max: max,
        steps: steps,
        colorOf: colorOf,
        format: format,
        step: step,
        gap: gap,
        cornerRadius: cornerRadius,
        locale: ChartLocale.of(context),
        xScale: xScale,
        yScale: yScale,
      ),
    );
  }
}

/// Paints a [HeatmapSeries]. Built entirely on the public
/// [ChartSeriesPainter] contract.
class HeatmapSeriesPainter extends ChartSeriesPainter {
  /// Creates a heatmap painter.
  HeatmapSeriesPainter({
    required this.data,
    this.columns,
    this.labels,
    required this.colors,
    this.min,
    this.max,
    this.steps,
    this.colorOf,
    this.format,
    this.step,
    this.gap = 1,
    this.cornerRadius = 0,
    this.locale = const ChartLocaleData(),
    super.xScale,
    super.yScale,
  }) : assert(colors.isNotEmpty, 'A heatmap needs a colour'),
       assert(steps == null || steps >= 2, 'A heatmap in steps has two or more'),
       super(data: data);

  /// The data to plot.
  final ChartData data;

  /// The value columns to show; null shows all of them.
  final List<int>? columns;

  /// The names of the lines of cells along y.
  final List<String>? labels;

  /// The colours of the values, from the lowest to the highest.
  final List<Color> colors;

  /// The value the first colour stands for; null is the lowest of the data.
  final double? min;

  /// The value the last colour stands for; null is the highest of the data.
  final double? max;

  /// How many bands of one colour the values fall into; null shades each.
  final int? steps;

  /// Per-cell colour.
  final ChartCellColor? colorOf;

  /// Writes a value for the legend.
  final ChartValueFormatter? format;

  /// The width of a cell in data units.
  final double? step;

  /// The room between two cells, in logical pixels.
  final double gap;

  /// Corner radius in logical pixels.
  final double cornerRadius;

  /// How the values of the legend are written where [format] is null.
  final ChartLocaleData locale;

  // Values that are shaded each on their own are still drawn in this many
  // colours, so that cells of one colour go to the canvas together.
  static const int _shadeCount = 64;

  // How many values the legend names when every value has its own shade.
  static const int _legendCount = 5;

  int get _count => columns?.length ?? data.valueColumns;

  int _column(int j) => columns?[j] ?? j;

  double get _step {
    final double? s = step;
    if (s != null) return s;
    if (data.length >= 2 && data.isSorted) {
      final double d = data.x(1) - data.x(0);
      if (d > 0) return d;
    }
    return 1;
  }

  // The values the first and the last colour stand for. Reading them off
  // the data takes a pass over it, so the answer is kept until it changes.
  (double, double)? get _extent {
    double? low = min;
    double? high = max;
    if (low == null || high == null) {
      if (_extentRevision != data.revision) {
        _extentRevision = data.revision;
        ChartRange? all;
        for (int j = 0; j < _count; j++) {
          all = ChartRange.merge(all, data.valueExtent(column: _column(j)));
        }
        _dataExtent = all;
      }
      final ChartRange? all = _dataExtent;
      if (all == null) return null;
      low ??= all.min;
      high ??= all.max;
    }
    return (low, math.max(low, high));
  }

  int _extentRevision = -1;
  ChartRange? _dataExtent;

  // The colour at [t] of the way from the first colour to the last.
  Color _lerp(double t) {
    if (colors.length == 1) return colors.first;
    final double at = t.clamp(0.0, 1.0) * (colors.length - 1);
    final int i = math.min(at.floor(), colors.length - 2);
    return Color.lerp(colors[i], colors[i + 1], at - i)!;
  }

  late final List<Color> _shades = () {
    final int count = steps ?? _shadeCount;
    return <Color>[for (int k = 0; k < count; k++) _lerp(k / (count - 1))];
  }();

  // Which of [_shades] a [value] between [low] and [high] is drawn in.
  int _shadeOf(double value, double low, double high) {
    final int count = _shades.length;
    final double t = high > low ? ((value - low) / (high - low)).clamp(0.0, 1.0) : 0.5;
    return steps != null ? math.min(count - 1, (t * count).floor()) : (t * (count - 1)).round();
  }

  /// The colour a cell with [value] is drawn in, before [colorOf] is asked,
  /// or null when the data has no value to compare it with.
  Color? colorFor(double value) {
    final (double, double)? extent = _extent;
    if (extent == null || !value.isFinite) return null;
    return _shades[_shadeOf(value, extent.$1, extent.$2)];
  }

  Color _cellColor(int i, int j, double value, double low, double high) =>
      colorOf?.call(i, _column(j), value) ?? _shades[_shadeOf(value, low, high)];

  String? _labelOf(int j) {
    final List<String>? names = labels;
    return names != null && j < names.length ? names[j] : null;
  }

  /// The colours with the values they stand for: one entry for each band
  /// with [steps], and otherwise five values from the lowest to the highest.
  @override
  List<ChartSeriesEntry> get entries {
    final (double, double)? extent = _extent;
    if (extent == null) return const <ChartSeriesEntry>[];
    final (double low, double high) = extent;
    final int? bands = steps;
    final int parts = bands ?? _legendCount - 1;
    if (!(high > low)) {
      return <ChartSeriesEntry>[
        ChartSeriesEntry(
          index: 0,
          color: _shades[_shadeOf(low, low, high)],
          label: _write(low, 0, high),
        ),
      ];
    }
    final double width = (high - low) / parts;
    double edge(int k) => low + width * k;
    // Whole numbers where the edges are whole, and otherwise the decimals
    // that tell two neighbours apart.
    bool whole = true;
    for (int k = 0; k <= parts; k++) {
      if ((edge(k) - edge(k).roundToDouble()).abs() > 1e-9 * math.max(1, edge(k).abs())) {
        whole = false;
      }
    }
    final int decimals = whole || width >= 5
        ? 0
        : (1 - (math.log(width) / math.ln10).floor()).clamp(1, 6);
    final double most = math.max(low.abs(), high.abs());
    return <ChartSeriesEntry>[
      if (bands != null)
        for (int k = 0; k < bands; k++)
          ChartSeriesEntry(
            index: k,
            color: _shades[k],
            label: '${_write(edge(k), decimals, most)} – ${_write(edge(k + 1), decimals, most)}',
          )
      else
        for (int k = 0; k <= parts; k++)
          ChartSeriesEntry(
            index: k,
            color: _shades[_shadeOf(edge(k), low, high)],
            label: _write(edge(k), decimals, most),
          ),
    ];
  }

  // A value of the legend, whose largest value is [most].
  String _write(double value, int decimals, double most) =>
      format?.call(value) ?? locale.formatNumber(value, decimals: decimals, among: most);

  @override
  bool shouldRepaint(HeatmapSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      !listEquals(oldDelegate.columns, columns) ||
      !listEquals(oldDelegate.labels, labels) ||
      !listEquals(oldDelegate.colors, colors) ||
      oldDelegate.min != min ||
      oldDelegate.max != max ||
      oldDelegate.steps != steps ||
      oldDelegate.colorOf != colorOf ||
      oldDelegate.format != format ||
      oldDelegate.step != step ||
      oldDelegate.gap != gap ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.locale != locale;

  @override
  bool shouldRescale(HeatmapSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate._count != _count ||
      oldDelegate.step != step ||
      // Not the extent, but the legend reads its entries again on the same signal.
      oldDelegate.locale != locale;

  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) {
    final int count = _count;
    if (data.isEmpty || count == 0) return null;
    final double half = _step / 2;
    final ChartRange? rows = xWindow == null ? data.xExtent : data.xExtentWithin(xWindow);
    return ChartDataBounds(
      x: rows == null ? null : ChartRange(rows.min - half, rows.max + half),
      y: ChartRange(-0.5, count - 0.5),
    );
  }

  // The rows that can be seen in [x], as a half-open range. A row whose
  // cell only touches the window from outside is not one of them.
  (int, int) _rows(ChartScaleView x, double half) {
    if (!data.isSorted) return (0, data.length);
    final double reach = half * (1 - 1e-9);
    return data.indexRange(
      math.min(x.min, x.max) - reach,
      math.max(x.min, x.max) + reach,
      overscan: 0,
    );
  }

  // The first and the last line of cells that can be seen in [y].
  (int, int) _lines(ChartScaleView y, int count) => (
    // Kept to the lines there are first: a window can end at infinity.
    (math.min(y.min, y.max) + 0.5).clamp(0, count).floor(),
    (math.max(y.min, y.max) - 0.5).clamp(-1, count - 1).ceil(),
  );

  // Where a cell that reaches from [from] to [to] on [scale] is drawn along
  // it, or null when the scale cannot show it. The edges are put on whole
  // pixels and the gap is taken off inside them in whole pixels, so every
  // gap is as crisp as the next.
  (double, double)? _edges(ChartScaleView scale, double from, double to) {
    final double a = scale.toPixel(from);
    final double b = scale.toPixel(to);
    if (!a.isFinite || !b.isFinite) return null;
    double start = math.min(a, b);
    double end = math.max(a, b);
    final double size = end - start;
    // Cells of a few pixels keep their exact place: rounded, some would
    // vanish and their neighbours double.
    if (size >= 3) {
      start = start.roundToDouble();
      end = end.roundToDouble();
    }
    if (gap > 0 && size >= gap + 1) {
      start += (gap / 2).floorToDouble();
      end -= (gap / 2).ceilToDouble();
    }
    return (start, end);
  }

  // The rectangle the cell of row [i] and line [j] is drawn in, or null for
  // a cell the scales cannot show.
  Rect? _cell(int i, int j, ChartScaleView x, ChartScaleView y, double half) {
    final (double, double)? across = _edges(x, data.x(i) - half, data.x(i) + half);
    final (double, double)? along = _edges(y, j - 0.5, j + 0.5);
    if (across == null || along == null) return null;
    return Rect.fromLTRB(across.$1, along.$1, across.$2, along.$2);
  }

  ChartHit _hitOf(int i, int j, double value, Rect rect, double distance, Color color) => ChartHit(
    x: data.x(i),
    y: j.toDouble(),
    // Above the cell, so a tooltip does not cover it.
    position: rect.topCenter,
    distance: distance,
    index: i * _count + j,
    rect: rect,
    label: _labelOf(j),
    color: color,
    value: value,
  );

  /// Adds the cell under the pointer, or the one beside it. A cell is picked
  /// by position, so this answers to `ChartHitMode.nearest` alone, and a
  /// cell without a value adds nothing.
  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    final int count = _count;
    final (double, double)? extent = _extent;
    if (query.mode != ChartHitMode.nearest) return;
    if (data.isEmpty || count == 0 || extent == null) return;
    final ChartView view = query.view;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    final ChartScaleView x = view.scale(xScale);
    final ChartScaleView y = view.scale(yScale);
    final int i = data.nearestIndex(x.toValue(query.position.dx));
    final double line = y.toValue(query.position.dy);
    if (i < 0 || !line.isFinite) return;
    final int j = line.round().clamp(0, count - 1);
    final double value = data.value(i, _column(j));
    if (!value.isFinite) return;
    final Rect? rect = _cell(i, j, x, y, _step / 2);
    if (rect == null) return;
    final Offset at = query.position;
    final double dx = math.max(0, math.max(rect.left - at.dx, at.dx - rect.right));
    final double dy = math.max(0, math.max(rect.top - at.dy, at.dy - rect.bottom));
    final double distance = Offset(dx, dy).distance;
    if (distance > query.maxDistance) return;
    hits.add(_hitOf(i, j, value, rect, distance, _cellColor(i, j, value, extent.$1, extent.$2)));
  }

  @override
  void visitMarks(ChartView view, bool Function(ChartHit mark) visit) {
    final int count = _count;
    final (double, double)? extent = _extent;
    if (data.isEmpty || count == 0 || extent == null) return;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    final ChartScaleView x = view.scale(xScale);
    final ChartScaleView y = view.scale(yScale);
    final double half = _step / 2;
    final (int start, int end) = _rows(x, half);
    final (int first, int last) = _lines(y, count);
    for (int i = start; i < end; i++) {
      for (int j = first; j <= last; j++) {
        final double value = data.value(i, _column(j));
        if (!value.isFinite) continue;
        final Rect? rect = _cell(i, j, x, y, half);
        if (rect == null) continue;
        final Color color = _cellColor(i, j, value, extent.$1, extent.$2);
        if (!visit(_hitOf(i, j, value, rect, 0, color))) return;
      }
    }
  }

  @override
  bool hitTest(Offset position, ChartView view) => false;

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    final int count = _count;
    final (double, double)? extent = _extent;
    if (data.isEmpty || count == 0 || extent == null) return;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    final ChartScaleView x = view.scale(xScale);
    final ChartScaleView y = view.scale(yScale);
    if (x.extent <= 0 || y.extent <= 0) return;
    final double half = _step / 2;
    final (int start, int end) = _rows(x, half);
    final (int first, int last) = _lines(y, count);
    if (end <= start || last < first) return;
    final (double low, double high) = extent;

    // Cells of one colour go to the canvas as one path.
    final List<ui.Path?> shaded = List<ui.Path?>.filled(_shades.length, null);
    Map<Color, ui.Path>? picked;
    final ChartCellColor? pick = colorOf;
    ui.Path pathFor(int i, int j, double value) {
      final Color? own = pick?.call(i, _column(j), value);
      if (own != null) return (picked ??= <Color, ui.Path>{})[own] ??= ui.Path();
      return shaded[_shadeOf(value, low, high)] ??= ui.Path();
    }

    // The lines of cells are the same for every row.
    final List<(double, double)?> lines = <(double, double)?>[
      for (int j = first; j <= last; j++) _edges(y, j - 0.5, j + 0.5),
    ];
    final double width = x.lengthToPixels(half * 2, at: data.x(start) - half);
    bool rounded = false;
    if (width < 1 && data.isSorted && pick == null) {
      // More rows than pixels: each pixel shows the highest value of the
      // rows that share it, line by line.
      final bool ascending = x.toPixel(x.max) >= x.toPixel(x.min);
      int row = start;
      for (int k = 0; k < x.extent.ceil() && row < end; k++) {
        final double edge = ascending ? x.toValue(k + 1.0) : x.toValue(x.extent - (k + 1.0));
        final int rowEnd = math.min(end, math.max(row, data.lowerBound(edge)));
        if (rowEnd <= row) continue;
        final double from = ascending ? k.toDouble() : x.extent - (k + 1.0);
        for (int j = first; j <= last; j++) {
          final (double, double)? line = lines[j - first];
          if (line == null) continue;
          final (double lowest, double highest) = data.minMax(row, rowEnd, column: _column(j));
          if (!(lowest <= highest)) continue;
          (shaded[_shadeOf(highest, low, high)] ??= ui.Path()).addRect(
            Rect.fromLTRB(from, line.$1, from + 1, line.$2),
          );
        }
        row = rowEnd;
      }
    } else {
      for (int i = start; i < end; i++) {
        final (double, double)? across = _edges(x, data.x(i) - half, data.x(i) + half);
        if (across == null || across.$2 <= across.$1) continue;
        for (int j = first; j <= last; j++) {
          final double value = data.value(i, _column(j));
          final (double, double)? line = lines[j - first];
          if (!value.isFinite || line == null || line.$2 <= line.$1) continue;
          final Rect rect = Rect.fromLTRB(across.$1, line.$1, across.$2, line.$2);
          final double radius = math.min(cornerRadius, rect.shortestSide / 2);
          if (radius > 0.5) {
            rounded = true;
            pathFor(i, j, value).addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
          } else {
            pathFor(i, j, value).addRect(rect);
          }
        }
      }
    }

    // Square cells are drawn without antialiasing: it would leave a seam
    // between two that touch.
    final Paint paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = rounded;
    for (int k = 0; k < shaded.length; k++) {
      final ui.Path? path = shaded[k];
      if (path == null) continue;
      paint.color = _shades[k];
      context.canvas.drawPath(path, paint);
    }
    picked?.forEach((Color color, ui.Path path) {
      paint.color = color;
      context.canvas.drawPath(path, paint);
    });
  }
}
