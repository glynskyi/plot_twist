import 'dart:ui' show Color;

import '../series/bar_series.dart' show BarWidth;
import '../series/candlestick_series.dart' show CandleStyle;
import '../series/line_series.dart' show LineCurve;

// What a chart description says, after it was checked. `ChartSpec` holds one
// of these and `JsonChart` builds the widgets from it. Nothing here is part
// of the public API.

/// The kinds of series a description can name.
enum SpecSeriesType {
  line,
  area,
  bar,
  scatter,
  candlestick,
  heatmap,
  calendar,
  pie,
  radar,
  rose,
  gauge,
  treemap,
  timeline,
  histogram;

  bool get stackable => this == bar || this == area || this == rose;

  /// The kind of chart a series of this type needs.
  SpecKind get kind => switch (this) {
    line || area || bar || scatter || candlestick || histogram => SpecKind.cartesian,
    heatmap => SpecKind.heatmap,
    calendar => SpecKind.calendar,
    pie => SpecKind.pie,
    radar || rose => SpecKind.radial,
    gauge => SpecKind.gauge,
    treemap => SpecKind.treemap,
    timeline => SpecKind.timeline,
  };
}

/// The charts a description can turn into. Series of different kinds cannot
/// share a chart.
enum SpecKind {
  cartesian('a chart with x and y axes'),
  heatmap('a heatmap'),
  calendar('a calendar heatmap'),
  pie('a pie chart'),
  radial('a radar or rose chart'),
  gauge('a gauge'),
  treemap('a treemap'),
  timeline('a timeline');

  const SpecKind(this.phrase);

  /// How an error message calls the kind.
  final String phrase;
}

/// How the positions along an axis are spaced.
enum SpecAxisType { linear, log, time, category }

/// Where the legend is.
enum SpecLegend { top, bottom, left, right, none }

/// One axis: its scale, its window and how its values are written.
class SpecAxis {
  const SpecAxis({
    this.type = SpecAxisType.linear,
    this.title,
    this.min,
    this.max,
    this.prefix = '',
    this.suffix = '',
    this.reversed = false,
    this.show = true,
    this.categories,
    this.fixedBands = false,
  });

  final SpecAxisType type;
  final String? title;
  final double? min;
  final double? max;
  final String prefix;
  final String suffix;
  final bool reversed;
  final bool show;

  /// The names of the bands of a category axis.
  final List<String>? categories;

  /// Whether the axis shows every one of its [categories], also those no
  /// series has a value for.
  final bool fixedBands;

  /// [text] with the prefix and the suffix of the axis around it.
  String decorate(String text) => '$prefix$text$suffix';

  SpecAxis copyWith({SpecAxisType? type, List<String>? categories, bool? fixedBands}) => SpecAxis(
    type: type ?? this.type,
    title: title,
    min: min,
    max: max,
    prefix: prefix,
    suffix: suffix,
    reversed: reversed,
    show: show,
    categories: categories ?? this.categories,
    fixedBands: fixedBands ?? this.fixedBands,
  );
}

/// A coloured arc of a gauge.
class SpecZone {
  const SpecZone(this.from, this.to, this.color);

  final double from;
  final double to;
  final Color color;
}

/// A line across the plot at one value.
class SpecLine {
  const SpecLine({
    required this.vertical,
    required this.value,
    this.label,
    this.color,
    this.dash = false,
    this.onY2 = false,
  });

  /// Whether the line stands at an x value instead of lying at a y value.
  final bool vertical;
  final double value;
  final String? label;
  final Color? color;
  final bool dash;
  final bool onY2;
}

/// A strip between two axis coordinates, behind the data.
class SpecBand {
  const SpecBand({
    required this.vertical,
    required this.from,
    required this.to,
    required this.includeInRange,
    this.onY2 = false,
    this.label,
    this.color,
    this.borderColor,
    this.borderWidth,
    this.dash = false,
  });

  final bool vertical;
  final double from;
  final double to;
  final bool includeInRange;
  final bool onY2;
  final String? label;
  final Color? color;
  final Color? borderColor;
  final double? borderWidth;
  final bool dash;
}

/// One series with its data as columns of numbers.
class SpecSeries {
  const SpecSeries({
    required this.type,
    this.name,
    this.color,
    this.onY2 = false,
    this.labels = false,
    this.xs = const <double>[],
    this.columns = const <List<double>>[],
    this.curve = LineCurve.linear,
    this.width = 2,
    this.dash = false,
    this.points = false,
    this.movingAverage,
    this.exponentialMovingAverage,
    this.bins,
    this.binWidth,
    this.style = CandleStyle.filled,
    this.upColor,
    this.downColor,
    this.rows,
    this.steps,
    this.min,
    this.max,
    this.colors,
    this.days = const <DateTime, double>{},
    this.sundayFirst = false,
    this.hole = 0,
    this.fill = true,
    this.value = 0,
    this.zones = const <SpecZone>[],
    this.needle = false,
    this.names,
    this.groups,
    this.texts,
  });

  final SpecSeriesType type;
  final String? name;
  final Color? color;
  final bool onY2;
  final bool labels;

  /// The position of each row along x.
  final List<double> xs;

  /// The value columns, each as long as [xs]. A missing value is NaN.
  ///
  /// A line, a scatter plot and a bar have one column, or two for a range
  /// (the high and the low) and for a scatter plot with sizes (y and the
  /// radius). A candlestick series has four. A heatmap has one for each of
  /// its [rows]. A timeline has two, the end and the start, and its [xs] are
  /// the places of its lanes.
  final List<List<double>> columns;

  // Lines and areas.
  final LineCurve curve;
  final double width;
  final bool dash;
  final bool points;
  final int? movingAverage;
  final int? exponentialMovingAverage;

  // Histograms.
  final int? bins;
  final double? binWidth;

  // Candlesticks.
  final CandleStyle style;
  final Color? upColor;
  final Color? downColor;

  // Heatmaps, and calendars among them.
  final List<String>? rows;
  final int? steps;
  final double? min;
  final double? max;
  final List<Color>? colors;
  final Map<DateTime, double> days;
  final bool sundayFirst;

  // Pies.
  final double hole;

  // Radar charts.
  final bool fill;

  // Gauges.
  final double value;
  final List<SpecZone> zones;
  final bool needle;

  // Treemaps: the name of each tile, and the groups it is in, outermost
  // first. [groups] is null when no tile is in a group.
  final List<String>? names;
  final List<List<String>>? groups;

  // Timelines: the text on each bar, null for a bar without one. [texts] is
  // null when no bar has one.
  final List<String?>? texts;

  /// Whether each row is a range from a low to a high value.
  bool get isRange =>
      (type == SpecSeriesType.bar || type == SpecSeriesType.area) && columns.length == 2;

  /// Whether each dot of a scatter plot has a size of its own.
  bool get isSized => type == SpecSeriesType.scatter && columns.length == 2;
}

/// A whole chart.
class SpecChart {
  const SpecChart({
    required this.kind,
    required this.series,
    this.title,
    this.description,
    this.x = const SpecAxis(),
    this.y = const SpecAxis(),
    this.y2,
    this.lines = const <SpecLine>[],
    this.bands = const <SpecBand>[],
    this.legend,
    this.tooltip = true,
    this.zoom = false,
    this.grid = true,
    this.horizontal = false,
    this.barWidth,
    this.maxLabelWidth,
    this.maxLabelLines,
    this.stacked = false,
    this.percent = false,
    this.stacks = const <List<int>>[],
    this.animate = true,
    this.colors,
  });

  final SpecKind kind;
  final List<SpecSeries> series;
  final String? title;
  final String? description;
  final SpecAxis x;
  final SpecAxis y;

  /// The second value axis, when a series is on it or the description
  /// configures it.
  final SpecAxis? y2;
  final List<SpecLine> lines;
  final List<SpecBand> bands;

  /// Where the legend is; null lets the chart decide whether it needs one.
  final SpecLegend? legend;
  final bool tooltip;
  final bool zoom;
  final bool grid;
  final bool horizontal;
  final BarWidth? barWidth;
  final double? maxLabelWidth;
  final int? maxLabelLines;
  final bool stacked;
  final bool percent;

  /// Indices in [series] of the layers of each stack, from bottom to top.
  /// A series with no partner stands alone unless normalized to 100%.
  final List<List<int>> stacks;

  final bool animate;
  final List<Color>? colors;
}
