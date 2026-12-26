import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Picks the colour of one tile of a treemap: the [row] of the data it
/// stands for and its [value].
typedef ChartTileColor = Color? Function(int row, double value);

/// One tile of a treemap, as `ChartHit.datum` of a hit or a mark of the
/// series.
///
/// The bounds are in data units, so they can be given to the scales of the
/// chart. This shows the outermost group of a tile that was tapped:
///
/// ```dart
/// final ChartTreemapTile tile = hit.datum! as ChartTreemapTile;
/// final ChartDataBounds group = tile.groupBounds.first;
/// chart.x.animateTo(group.x!.min, group.x!.max);
/// chart.y.animateTo(group.y!.min, group.y!.max);
/// ```
@immutable
class ChartTreemapTile {
  /// Creates the description of a tile.
  const ChartTreemapTile({
    required this.index,
    required this.value,
    required this.bounds,
    this.label,
    this.groups = const <String>[],
    this.groupBounds = const <ChartDataBounds>[],
  });

  /// The row of the data the tile stands for.
  final int index;

  /// The name of the row, if it has one.
  final String? label;

  /// The value that gives the tile its area.
  final double value;

  /// The groups the tile is in, outermost first. Empty for a tile that is
  /// in none.
  final List<String> groups;

  /// The rectangle of the tile, in data units.
  final ChartDataBounds bounds;

  /// The rectangle of each of the [groups], outermost first, in data units.
  /// The header of a group is part of it.
  final List<ChartDataBounds> groupBounds;

  @override
  bool operator ==(Object other) =>
      other is ChartTreemapTile &&
      other.index == index &&
      other.label == label &&
      other.value == value &&
      other.bounds == bounds &&
      listEquals(other.groups, groups) &&
      listEquals(other.groupBounds, groupBounds);

  @override
  int get hashCode =>
      Object.hash(index, label, value, bounds, Object.hashAll(groups), Object.hashAll(groupBounds));

  @override
  String toString() => 'ChartTreemapTile(#$index, $label, $value)';
}

/// A treemap: a rectangle cut into tiles, each as large as its value.
///
/// A row of the [ChartData] is one tile, and its value in [column] is the
/// area of the tile. [labels] name the rows. The series fills the plot of a
/// `Chart` whose scales are left as they are:
///
/// ```dart
/// Chart(
///   children: [
///     TreemapSeries(data: ChartData.fromValues(sizes), labels: names),
///     const ChartCrosshair.point(),
///     const ChartTooltip(),
///   ],
/// )
/// ```
///
/// With [groups] the tiles of a group lie together under its name, and
/// groups can be inside groups:
///
/// ```dart
/// TreemapSeries(
///   data: ChartData.fromValues([for (final Stock s in stocks) s.value]),
///   labels: [for (final Stock s in stocks) s.name],
///   groups: [for (final Stock s in stocks) [s.sector]],
/// )
/// ```
///
/// The tiles of a group share a colour of the palette of the chart theme.
/// Without groups, or with a [colorColumn], a tile is coloured by a value,
/// as the cells of a `HeatmapSeries` are: the colour is read off [colors],
/// which stand for the values from [min] to [max]. A `ChartLegend` shows the
/// groups, or the colours with the values they stand for.
///
/// The treemap covers the values from 0 to 1 on both of its scales, so a
/// `ChartPanZoom` zooms into it, and a zoom only magnifies the tiles: they
/// are arranged for the size of the plot and keep their places until the
/// data or that size changes. `ChartCrosshair.point` and a `ChartTooltip`
/// answer for the tile under the pointer. A tile is picked by position, so
/// the series answers to `ChartHitMode.nearest` alone, and the `datum` of
/// such a hit is a [ChartTreemapTile].
///
/// A row whose value is zero, negative or not a number has no tile.
class TreemapSeries extends StatefulWidget {
  /// Creates a treemap.
  const TreemapSeries({
    super.key,
    required this.data,
    this.column = 0,
    this.labels,
    this.groups,
    this.colorColumn,
    this.colors,
    this.min,
    this.max,
    this.steps,
    this.colorOf,
    this.format,
    this.tileLabel,
    this.labelStyle,
    this.gap = 1,
    this.groupGap = 6,
    this.cornerRadius = 0,
    this.id,
    this.label,
    this.color,
    this.visible = true,
    this.xScale = kChartX,
    this.yScale = kChartY,
    this.clip = true,
    this.isolate = true,
  }) : assert(steps == null || steps >= 2, 'A treemap in steps has two or more'),
       assert(colors == null || colors.length > 0, 'A treemap needs a colour'),
       assert(gap >= 0 && groupGap >= 0 && cornerRadius >= 0, 'Sizes are not negative');

  /// The data to plot: a row for each tile. The x values are not used.
  final ChartData data;

  /// The value column that gives a tile its area.
  final int column;

  /// The names of the rows, for the tiles, tooltips and data labels.
  final List<String>? labels;

  /// For each row the groups it is in, outermost first: `['Europe',
  /// 'France']` puts a tile into France, which is inside Europe. A row with
  /// an empty list, and every row beyond the end of this list, is in no
  /// group. Rows may be at different depths.
  final List<List<String>>? groups;

  /// A value column whose values colour the tiles through [colors], instead
  /// of the colours of the groups. Without [groups] it defaults to [column]:
  /// the larger a tile, the further along [colors] its colour.
  final int? colorColumn;

  /// The colours the values are shown in, from the lowest to the highest: a
  /// value in between gets a colour in between. Defaults to two: a tint of
  /// [color] that is close to the background, light or dark as the chart
  /// theme is, and [color] itself.
  final List<Color>? colors;

  /// The value the first of [colors] stands for; lower values get it too.
  /// Defaults to the lowest value of the tiles.
  final double? min;

  /// The value the last of [colors] stands for; higher values get it too.
  /// Defaults to the highest value of the tiles.
  final double? max;

  /// How many bands of equal width the values from [min] to [max] fall into,
  /// each drawn in one colour. Null, the default, shades every value on its
  /// own.
  final int? steps;

  /// Per-tile colour; return null for the colour the tile has otherwise.
  final ChartTileColor? colorOf;

  /// Writes a value for a tile and for the legend. Defaults to the way a
  /// tick is written, as the `ChartLocale` of the app says.
  final ChartValueFormatter? format;

  /// Writes the text of a tile. Null or an empty text gives it none. The
  /// `datum` of the tile is its [ChartTreemapTile].
  ///
  /// Defaults to the name of the row and, on a second line, its value. Each
  /// line of the text stays one line: as many as fit are shown, and one that
  /// is too wide is cut short. A tile narrower than 24 logical pixels, or
  /// lower than a line, has no text.
  final String? Function(ChartHit tile)? tileLabel;

  /// Text style merged into the label style of the chart theme, for the
  /// tiles and the names of the groups. Without a colour of its own, the
  /// text of a tile is white or dark, whichever reads better on the tile.
  final TextStyle? labelStyle;

  /// The room between two tiles, in logical pixels. Tiles too small for it
  /// touch.
  final double gap;

  /// The room between two groups, in logical pixels at the size the chart
  /// has before any zoom.
  final double groupGap;

  /// Radius of the corners of a tile, in logical pixels.
  final double cornerRadius;

  /// Identifier of the series.
  final Object? id;

  /// Name of the series.
  final String? label;

  /// The colour the default [colors] are made of, and the colour of a tile
  /// outside every group. Defaults to the first colour of the palette of
  /// the chart theme.
  final Color? color;

  /// Whether the series is shown; a hidden series stays listed for legends.
  final bool visible;

  /// Id of the horizontal scale.
  final Object xScale;

  /// Id of the vertical scale.
  final Object yScale;

  /// Whether the tiles are clipped to the plot area.
  final bool clip;

  /// Whether the series paints into its own compositing layer.
  final bool isolate;

  @override
  State<TreemapSeries> createState() => _TreemapSeriesState();
}

class _TreemapSeriesState extends State<TreemapSeries> {
  // Every build makes a new painter. The arrangement of the tiles and their
  // laid-out texts are kept here, so that a rebuild does not throw them away.
  final _TreemapCache _cache = _TreemapCache();

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    final List<Color> palette = theme.palette;
    final Color base =
        widget.color ?? (palette.isEmpty ? ChartThemeData.defaultPalette.first : palette.first);
    // The low end fades towards the background: white under dark text, black
    // under light text. Opaque, so a label on a tile can tell how dark it is.
    final Color ground = theme.foreground.computeLuminance() > 0.5
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    final TextStyle text = theme.labelStyle.merge(widget.labelStyle);
    return ChartPaint(
      id: widget.id,
      label: widget.label,
      color: base,
      visible: widget.visible,
      clip: widget.clip,
      isolate: widget.isolate,
      painter: TreemapSeriesPainter(
        data: widget.data,
        column: widget.column,
        labels: widget.labels,
        groups: widget.groups,
        colorColumn: widget.colorColumn,
        colors: widget.colors ?? <Color>[Color.lerp(base, ground, 0.88)!, base],
        palette: palette,
        min: widget.min,
        max: widget.max,
        steps: widget.steps,
        colorOf: widget.colorOf,
        format: widget.format,
        tileLabel: widget.tileLabel,
        labelStyle: text,
        contrastLabels: widget.labelStyle?.color == null,
        headerStyle: text.copyWith(color: theme.labelStyle.color, fontWeight: FontWeight.w600),
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
        locale: ChartLocale.of(context),
        gap: widget.gap,
        groupGap: widget.groupGap,
        cornerRadius: widget.cornerRadius,
        xScale: widget.xScale,
        yScale: widget.yScale,
      ).._cache = _cache,
    );
  }
}

/// Paints a [TreemapSeries]. Built entirely on the public
/// [ChartSeriesPainter] contract.
class TreemapSeriesPainter extends ChartSeriesPainter {
  /// Creates a treemap painter.
  TreemapSeriesPainter({
    required this.data,
    this.column = 0,
    this.labels,
    this.groups,
    this.colorColumn,
    required this.colors,
    this.palette = ChartThemeData.defaultPalette,
    this.min,
    this.max,
    this.steps,
    this.colorOf,
    this.format,
    this.tileLabel,
    this.labelStyle = const TextStyle(fontSize: 11, height: 1.2),
    this.contrastLabels = true,
    this.headerStyle = const TextStyle(
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w600,
      color: Color(0xFF1F1F1F),
    ),
    this.textDirection = TextDirection.ltr,
    this.textScaler = TextScaler.noScaling,
    this.locale = const ChartLocaleData(),
    this.gap = 1,
    this.groupGap = 6,
    this.cornerRadius = 0,
    super.xScale,
    super.yScale,
  }) : assert(colors.isNotEmpty, 'A treemap needs a colour'),
       assert(steps == null || steps >= 2, 'A treemap in steps has two or more'),
       assert(gap >= 0 && groupGap >= 0 && cornerRadius >= 0, 'Sizes are not negative'),
       super(data: data);

  /// The data to plot: a row for each tile.
  final ChartData data;

  /// The value column that gives a tile its area.
  final int column;

  /// The names of the rows.
  final List<String>? labels;

  /// For each row the groups it is in, outermost first.
  final List<List<String>>? groups;

  /// A value column whose values colour the tiles through [colors].
  final int? colorColumn;

  /// The colours of the values, from the lowest to the highest. The last is
  /// also the colour of a tile outside every group.
  final List<Color> colors;

  /// The colours the outermost groups take, in the order the data names
  /// them.
  final List<Color> palette;

  /// The value the first colour stands for; null is the lowest of the tiles.
  final double? min;

  /// The value the last colour stands for; null is the highest of the tiles.
  final double? max;

  /// How many bands of one colour the values fall into; null shades each.
  final int? steps;

  /// Per-tile colour.
  final ChartTileColor? colorOf;

  /// Writes a value for a tile and for the legend.
  final ChartValueFormatter? format;

  /// Writes the text of a tile.
  final String? Function(ChartHit tile)? tileLabel;

  /// The text style of a tile.
  final TextStyle labelStyle;

  /// Whether the text of a tile is white or dark, whichever reads better on
  /// the tile, instead of the colour of [labelStyle].
  final bool contrastLabels;

  /// The text style of the name of a group.
  final TextStyle headerStyle;

  /// The direction the texts are read in. Under `TextDirection.rtl` they
  /// stand at the right of their tile or group.
  final TextDirection textDirection;

  /// How the texts are scaled.
  final TextScaler textScaler;

  /// How values are written where [format] is null.
  final ChartLocaleData locale;

  /// The room between two tiles, in logical pixels.
  final double gap;

  /// The room between two groups, in logical pixels of the unzoomed plot.
  final double groupGap;

  /// Corner radius in logical pixels.
  final double cornerRadius;

  _TreemapCache _cache = _TreemapCache();

  // Values that are shaded each on their own are still drawn in this many
  // colours, so that tiles of one colour go to the canvas together.
  static const int _shadeCount = 64;

  // How many values the legend names when every value has its own shade.
  static const int _legendCount = 5;

  // The room between the edge of a tile and its text, and the width below
  // which a tile has no text.
  static const double _padding = 4;
  static const double _minLabelWidth = 24;

  static const Color _light = Color(0xFFFFFFFF);
  static const Color _dark = Color(0xFF1F1F1F);

  // Whether a tile is coloured by a value instead of by its group.
  bool get _ramp => colorColumn != null || groups == null;

  // The value column the colours are read from, if they are read from one.
  int? get _rampColumn => _ramp ? (colorColumn ?? column) : null;

  String? _labelOf(int row) {
    final List<String>? names = labels;
    return names != null && row < names.length ? names[row] : null;
  }

  String _write(double value) => format?.call(value) ?? locale.formatNumber(value);

  // The tiles and groups of the data as it is now.
  _Tree get _tree => _cache.treeFor(this);

  // The same, arranged for a plot of [size].
  _Tree _laidOut(Size size) {
    _cache.configure(labelStyle, headerStyle, textDirection, textScaler);
    return _tree..layout(size, groupGap, _cache.headerHeight);
  }

  // ------------------------------------------------------------- colours

  // The values the first and the last colour stand for.
  (double, double)? _extentOf(_Tree tree) {
    final double? low = min ?? tree.low;
    final double? high = max ?? tree.high;
    if (low == null || high == null) return null;
    return (low, math.max(low, high));
  }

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

  /// The colour of a tile whose value in the colour column is [value],
  /// before [colorOf] is asked. Null when the tiles take the colours of
  /// their groups, and when the data has no value to compare it with.
  Color? colorFor(double value) {
    if (!_ramp || !value.isFinite) return null;
    final (double, double)? extent = _extentOf(_tree);
    if (extent == null) return null;
    return _shades[_shadeOf(value, extent.$1, extent.$2)];
  }

  // The colour of the outermost group that the data names as number [index].
  Color _groupColor(int index) => palette.isEmpty ? colors.last : palette[index % palette.length];

  Color _tileColor(_Tile tile, (double, double)? extent) {
    final Color? own = colorOf?.call(tile.row, tile.value);
    if (own != null) return own;
    final int? ramp = _rampColumn;
    if (ramp != null) {
      // A tile without a value to go by gets the first colour.
      final double value = data.value(tile.row, ramp);
      if (extent == null || !value.isFinite) return _shades.first;
      return _shades[_shadeOf(value, extent.$1, extent.$2)];
    }
    final _Group? top = tile.group.top;
    return top == null ? colors.last : _groupColor(top.index);
  }

  // White on a dark tile, dark on a light one.
  static Color _colorOn(Color tile) => tile.computeLuminance() > 0.45 ? _dark : _light;

  /// What a legend shows. Where the tiles take the colours of their groups,
  /// an entry for each outermost group. Where they are coloured by a value,
  /// the colours with the values they stand for: one entry for each band
  /// with [steps], and otherwise five values from the lowest to the highest.
  @override
  List<ChartSeriesEntry> get entries {
    final _Tree tree = _tree;
    if (!_ramp) {
      final List<_Group> tops = tree.root.groups;
      return <ChartSeriesEntry>[
        for (int k = 0; k < tops.length; k++)
          ChartSeriesEntry(
            index: k,
            color: _groupColor(k),
            label: tops[k].name!.isEmpty ? null : tops[k].name,
            // A group without a tile is listed, and a legend dims it.
            visible: tops[k].value > 0,
          ),
      ];
    }
    final (double, double)? extent = _extentOf(tree);
    if (extent == null) return const <ChartSeriesEntry>[];
    final (double low, double high) = extent;
    final int? bands = steps;
    final int parts = bands ?? _legendCount - 1;
    if (!(high > low)) {
      return <ChartSeriesEntry>[
        ChartSeriesEntry(
          index: 0,
          color: _shades[_shadeOf(low, low, high)],
          label: _legend(low, 0, high),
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
            label: '${_legend(edge(k), decimals, most)} – ${_legend(edge(k + 1), decimals, most)}',
          )
      else
        for (int k = 0; k <= parts; k++)
          ChartSeriesEntry(
            index: k,
            color: _shades[_shadeOf(edge(k), low, high)],
            label: _legend(edge(k), decimals, most),
          ),
    ];
  }

  // A value of the legend, whose largest value is [most].
  String _legend(double value, int decimals, double most) =>
      format?.call(value) ?? locale.formatNumber(value, decimals: decimals, among: most);

  // ---------------------------------------------------------------- data

  static bool _sameGroups(List<List<String>>? a, List<List<String>>? b) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!listEquals(a[i], b[i])) return false;
    }
    return true;
  }

  @override
  bool shouldRepaint(TreemapSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      !listEquals(oldDelegate.labels, labels) ||
      !_sameGroups(oldDelegate.groups, groups) ||
      oldDelegate.colorColumn != colorColumn ||
      !listEquals(oldDelegate.colors, colors) ||
      !listEquals(oldDelegate.palette, palette) ||
      oldDelegate.min != min ||
      oldDelegate.max != max ||
      oldDelegate.steps != steps ||
      oldDelegate.colorOf != colorOf ||
      oldDelegate.format != format ||
      oldDelegate.tileLabel != tileLabel ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.contrastLabels != contrastLabels ||
      oldDelegate.headerStyle != headerStyle ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.textScaler != textScaler ||
      oldDelegate.locale != locale ||
      oldDelegate.gap != gap ||
      oldDelegate.groupGap != groupGap ||
      oldDelegate.cornerRadius != cornerRadius;

  // The treemap covers the same square whatever its tiles are, as long as
  // it has one.
  @override
  bool shouldRescale(TreemapSeriesPainter oldDelegate) =>
      !identical(oldDelegate.data, data) ||
      oldDelegate.column != column ||
      // Not the extent, but the legend reads its entries again on the same signal.
      oldDelegate.locale != locale;

  /// The unit square: from 0 to 1 on both scales. Null when no row has a
  /// value above zero.
  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) =>
      _tree.tiles.isEmpty ? null : const ChartDataBounds(x: ChartRange(0, 1), y: ChartRange(0, 1));

  // Where a side that reaches from [from] to [to] on [scale] is drawn, or
  // null when the scale cannot show it. For a tile the edges are put on
  // whole pixels and the gap is taken off inside them in whole pixels, so
  // every gap is as crisp as the next.
  (double, double)? _edges(ChartScaleView scale, double from, double to, {bool tile = true}) {
    final double a = scale.toPixel(from);
    final double b = scale.toPixel(to);
    if (!a.isFinite || !b.isFinite) return null;
    double start = math.min(a, b);
    double end = math.max(a, b);
    if (!tile) return (start, end);
    final double size = end - start;
    // Tiles of a few pixels keep their exact place: rounded, some would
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

  // The rectangle a tile is drawn in, or null for one the scales cannot
  // show. The arrangement counts down from the top, the y scale up from 0.
  Rect? _rectOf(_Tile tile, ChartScaleView x, ChartScaleView y) {
    final (double, double)? across = _edges(x, tile.l, tile.r);
    final (double, double)? along = _edges(y, 1 - tile.t, 1 - tile.b);
    if (across == null || along == null) return null;
    return Rect.fromLTRB(across.$1, along.$1, across.$2, along.$2);
  }

  static ChartDataBounds _boundsOf(_Box box) =>
      ChartDataBounds(x: ChartRange.of(box.l, box.r), y: ChartRange.of(1 - box.b, 1 - box.t));

  ChartHit _hitOf(_Tile tile, Rect rect, double distance, Color color) {
    final _Group group = tile.group;
    return ChartHit(
      x: (tile.l + tile.r) / 2,
      y: 1 - (tile.t + tile.b) / 2,
      // Above the tile, so a tooltip does not cover it.
      position: rect.topCenter,
      distance: distance,
      index: tile.row,
      rect: rect,
      label: _labelOf(tile.row),
      color: color,
      value: tile.value,
      datum: ChartTreemapTile(
        index: tile.row,
        label: _labelOf(tile.row),
        value: tile.value,
        groups: group.path,
        bounds: _boundsOf(tile),
        groupBounds: group.boundsPath,
      ),
    );
  }

  static double _distance(Rect rect, Offset at) {
    final double dx = math.max(0, math.max(rect.left - at.dx, at.dx - rect.right));
    final double dy = math.max(0, math.max(rect.top - at.dy, at.dy - rect.bottom));
    return Offset(dx, dy).distance;
  }

  /// Adds the tile under the pointer, or the one nearest to it. A tile is
  /// picked by position, so this answers to `ChartHitMode.nearest` alone.
  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    if (query.mode != ChartHitMode.nearest) return;
    final ChartView view = query.view;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    if (view.size.isEmpty) return;
    final _Tree tree = _laidOut(view.size);
    if (tree.tiles.isEmpty) return;
    final ChartScaleView x = view.scale(xScale);
    final ChartScaleView y = view.scale(yScale);
    final Offset at = query.position;
    final double u = x.toValue(at.dx);
    final double v = 1 - y.toValue(at.dy);
    _Tile? found;
    Rect? rect;
    double best = double.infinity;
    if (u.isFinite && v.isFinite) {
      for (final _Tile tile in tree.tiles) {
        if (!tile.contains(u, v)) continue;
        final Rect? own = _rectOf(tile, x, y);
        if (own != null) {
          found = tile;
          rect = own;
          best = _distance(own, at);
        }
        break;
      }
    }
    // In a gap, under the name of a group or beside the treemap: the tile
    // whose rectangle is nearest.
    if (best > 0) {
      for (final _Tile tile in tree.tiles) {
        final Rect? own = _rectOf(tile, x, y);
        if (own == null) continue;
        final double distance = _distance(own, at);
        if (distance < best) {
          found = tile;
          rect = own;
          best = distance;
        }
      }
    }
    if (found == null || rect == null || best > query.maxDistance) return;
    hits.add(_hitOf(found, rect, best, _tileColor(found, _ramp ? _extentOf(tree) : null)));
  }

  @override
  void visitMarks(ChartView view, bool Function(ChartHit mark) visit) {
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    if (view.size.isEmpty) return;
    final _Tree tree = _laidOut(view.size);
    if (tree.tiles.isEmpty) return;
    final ChartScaleView x = view.scale(xScale);
    final ChartScaleView y = view.scale(yScale);
    final Rect plot = Offset.zero & view.size;
    final (double, double)? extent = _ramp ? _extentOf(tree) : null;
    for (final _Tile tile in tree.tiles) {
      final Rect? rect = _rectOf(tile, x, y);
      if (rect == null || !rect.overlaps(plot)) continue;
      if (!visit(_hitOf(tile, rect, 0, _tileColor(tile, extent)))) return;
    }
  }

  @override
  bool hitTest(Offset position, ChartView view) => false;

  // ------------------------------------------------------------ painting

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    if (!view.scales.containsKey(xScale) || !view.scales.containsKey(yScale)) return;
    final ChartScaleView x = view.scale(xScale);
    final ChartScaleView y = view.scale(yScale);
    if (x.extent <= 0 || y.extent <= 0 || view.size.isEmpty) return;
    final _Tree tree = _laidOut(view.size);
    if (tree.tiles.isEmpty) return;
    final Rect plot = Offset.zero & view.size;
    final (double, double)? extent = _ramp ? _extentOf(tree) : null;
    final double lineHeight = _cache.lineHeight;

    // Tiles of one colour go to the canvas as one path.
    final Map<Color, ui.Path> paths = <Color, ui.Path>{};
    final List<(_Tile, Rect, Color)> written = <(_Tile, Rect, Color)>[];
    bool rounded = false;
    for (final _Tile tile in tree.tiles) {
      final Rect? rect = _rectOf(tile, x, y);
      if (rect == null || !(rect.width > 0) || !(rect.height > 0) || !rect.overlaps(plot)) {
        continue;
      }
      final Color color = _tileColor(tile, extent);
      final ui.Path path = paths[color] ??= ui.Path();
      final double radius = math.min(cornerRadius, rect.shortestSide / 2);
      if (radius > 0.5) {
        rounded = true;
        path.addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
      } else {
        path.addRect(rect);
      }
      if (rect.width >= _minLabelWidth && rect.height >= lineHeight) {
        written.add((tile, rect, color));
      }
    }
    // Square tiles are drawn without antialiasing: it would leave a seam
    // between two that touch.
    final Paint paint = Paint()
      ..style = PaintingStyle.fill
      ..isAntiAlias = rounded;
    paths.forEach((Color color, ui.Path path) {
      paint.color = color;
      context.canvas.drawPath(path, paint);
    });

    _paintHeaders(context.canvas, tree, tree.root, x, y, plot);
    for (final (_Tile tile, Rect rect, Color color) in written) {
      _paintLabel(context.canvas, tile, rect, color, lineHeight);
    }
  }

  // Writes the names of the groups inside [group] above their tiles.
  void _paintHeaders(
    Canvas canvas,
    _Tree tree,
    _Group group,
    ChartScaleView x,
    ChartScaleView y,
    Rect plot,
  ) {
    for (final _Group child in group.groups) {
      if (!(child.value > 0)) continue;
      _paintHeaders(canvas, tree, child, x, y, plot);
      if (!child.header) continue;
      final (double, double)? across = _edges(x, child.l, child.r, tile: false);
      final (double, double)? along = _edges(
        y,
        1 - child.t,
        1 - (child.t + tree.headerFraction),
        tile: false,
      );
      if (across == null || along == null) continue;
      final Rect strip = Rect.fromLTRB(across.$1, along.$1, across.$2, along.$2);
      // The text starts where the tiles below it do.
      final double inset = (gap / 2).floorToDouble() + 1;
      final double room = strip.width - inset * 2;
      if (room < _minLabelWidth - inset * 2 || !strip.overlaps(plot)) continue;
      final _Line title = child.title ??= _cache.line(child.name!, headerStyle);
      title.fit(room);
      final TextPainter painter = title.painter;
      painter.paint(
        canvas,
        Offset(
          textDirection == TextDirection.rtl
              ? strip.right - inset - painter.width
              : strip.left + inset,
          strip.center.dy - painter.height / 2,
        ),
      );
    }
  }

  // Writes the text of [tile] into [rect], the rectangle it is drawn in.
  void _paintLabel(Canvas canvas, _Tile tile, Rect rect, Color color, double lineHeight) {
    final String? Function(ChartHit tile)? write = tileLabel;
    final String? name = _labelOf(tile.row);
    final String? text = write != null
        ? write(_hitOf(tile, rect, 0, color))
        : (name == null ? _write(tile.value) : '$name\n${_write(tile.value)}');
    if (text == null || text.isEmpty) return;
    // As many lines as fit below the padding; a tile too low for that still
    // has one, in its middle.
    final int room = ((rect.height - _padding * 2) / lineHeight + 1e-6).floor();
    final _TileText lines = _cache.textFor(
      tile.row,
      text,
      contrastLabels ? _colorOn(color) : (labelStyle.color ?? _dark),
    );
    final int count = math.min(lines.length, math.max(1, room));
    final double width = rect.width - _padding * 2;
    double top = room >= 1 ? rect.top + _padding : rect.center.dy - lineHeight / 2;
    for (int k = 0; k < count; k++) {
      final _Line line = lines.line(k, _cache)..fit(width);
      final TextPainter painter = line.painter;
      painter.paint(
        canvas,
        Offset(
          textDirection == TextDirection.rtl
              ? rect.right - _padding - painter.width
              : rect.left + _padding,
          top,
        ),
      );
      top += painter.height;
    }
  }
}

// --------------------------------------------------------------- the tree

// A rectangle of the arrangement: a tile or a group.
class _Box {
  _Box(this.order);

  // The first row of the data the box stands for, which puts boxes of one
  // value in order.
  final int order;

  // The value of a tile, or the sum of the tiles of a group.
  double value = 0;

  // The rectangle: in logical pixels of the plot while the arrangement is
  // worked out, and after that as fractions of the plot, counted from its
  // left and from its top.
  double l = 0;
  double t = 0;
  double r = 0;
  double b = 0;

  void place(double left, double top, double right, double bottom) {
    l = left;
    t = top;
    r = right;
    b = bottom;
  }

  bool contains(double u, double v) => u >= l && u < r && v >= t && v < b;
}

class _Tile extends _Box {
  _Tile(this.row, double value, this.group) : super(row) {
    this.value = value;
  }

  final int row;

  // The group the tile is in: the root for a tile that is in none.
  final _Group group;
}

class _Group extends _Box {
  _Group(this.name, this.parent, super.order, this.index);

  // Null for the root, which is no group but the whole treemap.
  final String? name;
  final _Group? parent;

  // The place of the group among the groups of its parent, in the order the
  // data names them.
  final int index;

  final List<_Group> groups = <_Group>[];
  final List<_Tile> tiles = <_Tile>[];
  Map<String, _Group>? _byName;

  // Whether the name of the group is written above its tiles.
  bool header = false;

  // The laid-out name.
  _Line? title;

  // The outermost group this one is in or is; null for the root.
  late final _Group? top = parent == null ? null : (parent!.parent == null ? this : parent!.top);

  // The names of the groups from the outermost to this one.
  late final List<String> path = parent == null
      ? const <String>[]
      : List<String>.unmodifiable(<String>[...parent!.path, name!]);

  // Their rectangles in data units, for the arrangement as it is now.
  List<ChartDataBounds>? _boundsPath;
  List<ChartDataBounds> get boundsPath => _boundsPath ??= parent == null
      ? const <ChartDataBounds>[]
      : List<ChartDataBounds>.unmodifiable(<ChartDataBounds>[
          ...parent!.boundsPath,
          TreemapSeriesPainter._boundsOf(this),
        ]);

  _Group child(String name, int row) {
    final Map<String, _Group> known = _byName ??= <String, _Group>{};
    final _Group? found = known[name];
    if (found != null) return found;
    final _Group made = _Group(name, this, row, groups.length);
    groups.add(made);
    return known[name] = made;
  }

  void forEachGroup(void Function(_Group group) visit) {
    for (final _Group group in groups) {
      visit(group);
      group.forEachGroup(visit);
    }
  }
}

// The tiles and groups of one state of the data, and their arrangement.
class _Tree {
  _Tree(TreemapSeriesPainter painter)
    : data = painter.data,
      revision = painter.data.revision,
      column = painter.column,
      rampColumn = painter._rampColumn,
      groups = painter.groups {
    final List<List<String>>? paths = groups;
    final int? ramp = rampColumn;
    double low = double.infinity;
    double high = double.negativeInfinity;
    for (int i = 0; i < data.length; i++) {
      // A group is known from the first row that names it, with a tile or
      // without, so its colour does not depend on the values.
      _Group group = root;
      if (paths != null && i < paths.length) {
        for (final String name in paths[i]) {
          group = group.child(name, i);
        }
      }
      final double value = data.value(i, column);
      if (!(value > 0) || !value.isFinite) continue;
      final _Tile tile = _Tile(i, value, group);
      group.tiles.add(tile);
      tiles.add(tile);
      for (_Group? g = group; g != null; g = g.parent) {
        g.value += value;
      }
      if (ramp != null) {
        final double shade = data.value(i, ramp);
        if (shade.isFinite) {
          if (shade < low) low = shade;
          if (shade > high) high = shade;
        }
      }
    }
    if (low <= high) {
      this.low = low;
      this.high = high;
    }
  }

  final ChartData data;
  final int revision;
  final int column;
  final int? rampColumn;

  // Not final: a painter with an equal list of its own takes the place of
  // the one the tree was made for, and is then known by identity.
  List<List<String>>? groups;

  final _Group root = _Group(null, null, 0, 0);

  // Every tile, in the order of the rows.
  final List<_Tile> tiles = <_Tile>[];

  // The lowest and the highest value of the colour column among the tiles.
  double? low;
  double? high;

  Size? _size;
  double _groupGap = 0;
  double _headerHeight = 0;

  // The height of the name of a group, as a fraction of the plot.
  double headerFraction = 0;

  bool matches(TreemapSeriesPainter painter) {
    if (!identical(data, painter.data) ||
        revision != painter.data.revision ||
        column != painter.column ||
        rampColumn != painter._rampColumn ||
        !TreemapSeriesPainter._sameGroups(groups, painter.groups)) {
      return false;
    }
    groups = painter.groups;
    return true;
  }

  // Arranges the tiles for a plot of [size]: in pixels first, since the
  // gaps and the names of the groups have sizes in pixels, then turned into
  // fractions of the plot.
  void layout(Size size, double groupGap, double headerHeight) {
    if (size == _size && groupGap == _groupGap && headerHeight == _headerHeight) return;
    _size = size;
    _groupGap = groupGap;
    _headerHeight = headerHeight;
    final double width = size.width;
    final double height = size.height;
    headerFraction = height > 0 ? headerHeight / height : 0;
    root.place(0, 0, width, height);
    // A sum beyond what a double holds leaves nothing to share the plot by.
    if (root.value.isFinite) _arrange(root, 0, 0, width, height);
    void normalise(_Box box) {
      box.place(
        width > 0 ? box.l / width : 0,
        height > 0 ? box.t / height : 0,
        width > 0 ? box.r / width : 0,
        height > 0 ? box.b / height : 0,
      );
    }

    tiles.forEach(normalise);
    root.forEachGroup((_Group group) {
      normalise(group);
      group._boundsPath = null;
    });
    normalise(root);
  }

  // Shares the rectangle among the tiles and groups of [group], and then
  // each group's own among what is in it.
  void _arrange(_Group group, double left, double top, double right, double bottom) {
    final List<_Box> boxes = <_Box>[
      for (final _Group child in group.groups)
        if (child.value > 0) child,
      ...group.tiles,
    ];
    // The largest first; of two that are equal, the one the data has first.
    boxes.sort((_Box a, _Box b) {
      final int byValue = b.value.compareTo(a.value);
      return byValue != 0 ? byValue : a.order.compareTo(b.order);
    });
    _squarify(boxes, left, top, right, bottom, group.value);
    for (final _Group child in group.groups) {
      if (!(child.value > 0)) {
        child
          ..header = false
          ..place(left, top, left, top);
        continue;
      }
      // Half the gap on each side, so two groups are a whole gap apart. A
      // group smaller than that keeps half of its size.
      final double inset = math.min(
        _groupGap / 2,
        math.min(child.r - child.l, child.b - child.t) / 4,
      );
      child.place(child.l + inset, child.t + inset, child.r - inset, child.b - inset);
      child.header =
          child.name!.isNotEmpty &&
          child.b - child.t >= _headerHeight * 2 &&
          child.r - child.l >= TreemapSeriesPainter._minLabelWidth;
      _arrange(child, child.l, child.header ? child.t + _headerHeight : child.t, child.r, child.b);
    }
  }

  // The squarified treemap of Bruls, Huizing and van Wijk. [boxes] come
  // largest first and share the rectangle by their values, which add up to
  // [total]. They are laid in rows along the shorter side of what is left,
  // and a row takes boxes as long as that brings them closer to squares.
  static void _squarify(
    List<_Box> boxes,
    double left,
    double top,
    double right,
    double bottom,
    double total,
  ) {
    double x = left;
    double y = top;
    double width = math.max(0, right - left);
    double height = math.max(0, bottom - top);
    final double scale = total > 0 ? width * height / total : 0;
    final int count = boxes.length;
    int next = 0;
    while (next < count) {
      final double side = math.min(width, height);
      if (!(side > 0) || !(scale > 0) || !scale.isFinite) {
        // No room left: the rest has no size.
        for (int k = next; k < count; k++) {
          boxes[k].place(x, y, x, y);
        }
        return;
      }
      final int start = next;
      final double square = side * side;
      double sum = 0;
      double small = double.infinity;
      double large = 0;
      double worst = double.infinity;
      while (next < count) {
        final double area = boxes[next].value * scale;
        final double newSum = sum + area;
        final double newSmall = math.min(small, area);
        final double newLarge = math.max(large, area);
        // The worst ratio of the sides of a box in the row.
        final double ratio = math.max(
          square * newLarge / (newSum * newSum),
          newSum * newSum / (square * newSmall),
        );
        if (next > start && ratio > worst) break;
        sum = newSum;
        small = newSmall;
        large = newLarge;
        worst = ratio;
        next++;
      }
      // The row lies along the shorter side. The last row takes all that is
      // left, so rounding leaves no sliver uncovered.
      final bool standing = width >= height;
      final double room = standing ? width : height;
      final double thickness = next == count ? room : math.min(room, sum / side);
      final double end = standing ? y + height : x + width;
      double at = standing ? y : x;
      for (int k = start; k < next; k++) {
        final double length = sum > 0 ? boxes[k].value * scale * side / sum : 0;
        final double to = k == next - 1 ? end : math.min(end, at + length);
        if (standing) {
          boxes[k].place(x, at, x + thickness, to);
        } else {
          boxes[k].place(at, y, to, y + thickness);
        }
        at = to;
      }
      if (standing) {
        x += thickness;
        width = math.max(0, width - thickness);
      } else {
        y += thickness;
        height = math.max(0, height - thickness);
      }
    }
  }

  void disposeTitles() {
    root.forEachGroup((_Group group) {
      group.title?.painter.dispose();
      group.title = null;
    });
  }
}

// -------------------------------------------------------------- the texts

// One line of text, laid out.
class _Line {
  _Line(this.painter) : natural = painter.width;

  final TextPainter painter;

  // The width of the whole line.
  final double natural;

  // The width the line was last laid out for: infinity while it is whole.
  double _laid = double.infinity;

  // Lays the line out for [width]. A line that fits is not laid out again
  // while the width changes, as it does all through a zoom.
  void fit(double width) {
    final double wanted = natural <= width ? double.infinity : math.max(0, width);
    if (wanted == _laid) return;
    painter.layout(maxWidth: wanted);
    _laid = wanted;
  }
}

// The text of a tile: its lines, each laid out when it is first shown.
class _TileText {
  _TileText(this.text, this.color) : _parts = text.split('\n');

  final String text;
  final Color color;
  final List<String> _parts;
  final Map<int, _Line> _lines = <int, _Line>{};

  int get length => _parts.length;

  _Line line(int index, _TreemapCache cache) =>
      _lines[index] ??= cache.line(_parts[index], cache.labelStyleIn(color));

  void dispose() {
    for (final _Line line in _lines.values) {
      line.painter.dispose();
    }
    _lines.clear();
  }
}

// What a treemap has worked out and keeps from one paint to the next, and
// from one painter to the next: the arrangement of the tiles and the
// laid-out texts.
class _TreemapCache {
  // More texts than this are thrown away together.
  static const int _capacity = 4000;

  _Tree? _tree;
  TextStyle? _labelStyle;
  TextStyle? _headerStyle;
  TextDirection _direction = TextDirection.ltr;
  TextScaler _scaler = TextScaler.noScaling;
  double? _lineHeight;
  double? _headerHeight;
  final Map<int, _TileText> _texts = <int, _TileText>{};

  _Tree treeFor(TreemapSeriesPainter painter) {
    final _Tree? known = _tree;
    if (known != null && known.matches(painter)) return known;
    known?.disposeTitles();
    return _tree = _Tree(painter);
  }

  void configure(TextStyle label, TextStyle header, TextDirection direction, TextScaler scaler) {
    if (label == _labelStyle &&
        header == _headerStyle &&
        direction == _direction &&
        scaler == _scaler) {
      return;
    }
    _disposeTexts();
    _labelStyle = label;
    _headerStyle = header;
    _direction = direction;
    _scaler = scaler;
    _lineHeight = null;
    _headerHeight = null;
  }

  double _measure(TextStyle? style) {
    final TextPainter painter = TextPainter(
      text: TextSpan(text: 'Mg', style: style),
      textDirection: _direction,
      textScaler: _scaler,
      maxLines: 1,
    )..layout();
    final double height = painter.height;
    painter.dispose();
    return height;
  }

  // The height of a line of a tile.
  double get lineHeight => _lineHeight ??= _measure(_labelStyle);

  // The height the name of a group takes above its tiles.
  double get headerHeight => _headerHeight ??= _measure(_headerStyle) + 4;

  TextStyle? labelStyleIn(Color color) => _labelStyle?.copyWith(color: color);

  // One line of [text], cut short with an ellipsis where it is given less
  // than its width.
  _Line line(String text, TextStyle? style) => _Line(
    TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: _direction,
      textScaler: _scaler,
      maxLines: 1,
      ellipsis: '…',
    )..layout(),
  );

  _TileText textFor(int row, String text, Color color) {
    final _TileText? known = _texts[row];
    if (known != null && known.text == text && known.color == color) return known;
    known?.dispose();
    if (known == null && _texts.length >= _capacity) _disposeTexts(titles: false);
    return _texts[row] = _TileText(text, color);
  }

  void _disposeTexts({bool titles = true}) {
    for (final _TileText text in _texts.values) {
      text.dispose();
    }
    _texts.clear();
    if (titles) _tree?.disposeTitles();
  }

  void dispose() {
    _disposeTexts();
    _tree = null;
  }
}
