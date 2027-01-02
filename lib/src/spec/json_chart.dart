import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:ktx/collections.dart';

import '../../plot_twist.dart';
import 'chart_spec.dart' show specChartOf;
import 'spec_model.dart';

/// Builds what a [JsonChart] shows in place of a chart it cannot draw.
typedef JsonChartErrorBuilder = Widget Function(BuildContext context, List<ChartSpecError> errors);

/// A chart drawn from a description in JSON: what a language model, a server
/// or a file can write.
///
/// ```dart
/// JsonChart('''
/// {
///   "title": "Revenue",
///   "categories": ["Q1", "Q2", "Q3", "Q4"],
///   "y": {"prefix": "\$", "suffix": "m"},
///   "series": [
///     {"type": "bar", "name": "2025", "data": [9, 11, 12, 15]},
///     {"type": "bar", "name": "2026", "data": [12, 15, 14, 19]}
///   ]
/// }''')
/// ```
///
/// The description says what to show: its series, and where it matters its
/// axes, a title and a legend. The widget makes a `Chart` or a `PolarChart`
/// of the same series and layers you would write by hand, in the colours of
/// the `ChartTheme` around it, with a tooltip unless the description turns
/// it off. `ChartSpec` documents the format and has its JSON Schema.
///
/// A description that cannot be drawn never throws here: the widget shows
/// what [errorBuilder] returns for the problems `ChartSpec.check` found.
///
/// Like a chart, the widget fills the space it is given.
class JsonChart extends StatefulWidget {
  /// Draws the chart [source] describes.
  ///
  /// [source] is a JSON string, the object it decodes to (a
  /// `Map<String, Object?>`), or a [ChartSpec] that was read before. It is
  /// read again only when the widget is given another description, so pass a
  /// new object to change the chart instead of changing a map in place.
  const JsonChart(this.source, {super.key, this.controller, this.errorBuilder});

  /// The description: a JSON string, a decoded JSON object or a [ChartSpec].
  final Object? source;

  /// Controls and observes the chart. Created internally when null.
  final ChartController? controller;

  /// Builds what is shown when [source] cannot be drawn. Defaults to
  /// [defaultErrorBuilder], which lists the problems; return a
  /// `SizedBox.shrink()` to show nothing, as while an answer is still being
  /// written.
  final JsonChartErrorBuilder? errorBuilder;

  /// Lists the first problems of a description in the label style of the
  /// chart theme.
  static Widget defaultErrorBuilder(BuildContext context, List<ChartSpecError> errors) {
    const int shown = 4;
    final ChartThemeData theme = ChartTheme.of(context);
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Text(
          <String>[
            'This chart cannot be shown.',
            for (final ChartSpecError error in errors.take(shown)) '$error',
            if (errors.length > shown) 'And ${errors.length - shown} more.',
          ].join('\n'),
          style: theme.labelStyle,
        ),
      ),
    );
  }

  @override
  State<JsonChart> createState() => _JsonChartState();
}

bool _sameJson(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map<Object?, Object?> && b is Map<Object?, Object?>) {
    if (a.length != b.length) return false;
    for (final MapEntry<Object?, Object?> entry in a.entries) {
      if (!b.containsKey(entry.key) || !_sameJson(entry.value, b[entry.key])) return false;
    }
    return true;
  }
  if (a is List<Object?> && b is List<Object?>) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!_sameJson(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

List<String> _numbered(int count) => List<String>.generate(count, (int i) => '${i + 1}');

const List<double> _dashes = <double>[6, 4];
const List<String> _weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

String _two(int value) => value.toString().padLeft(2, '0');

// A moment as text, with the time of day when it is not midnight. Without
// a locale it reads the same in every country: 2026-03-01.
String _moment(double milliseconds, ChartLocaleData? locale) {
  final DateTime t = DateTime.fromMillisecondsSinceEpoch(milliseconds.round());
  final bool midnight = t.hour == 0 && t.minute == 0 && t.second == 0;
  if (locale != null) {
    final String day = locale.date(t, ChartLocaleData.fullDate);
    return midnight ? day : '$day ${locale.date(t, ChartLocaleData.time)}';
  }
  final String day = '${t.year}-${_two(t.month)}-${_two(t.day)}';
  return midnight ? day : '$day ${_two(t.hour)}:${_two(t.minute)}';
}

// Fits like [base], then puts the ends the description gives in place.
class _PinnedRange extends ChartRangePolicy {
  const _PinnedRange(this.base, {this.min, this.max});

  final ChartRangePolicy base;
  final double? min;
  final double? max;

  @override
  ChartRange resolve(ChartRangeContext context) {
    final ChartRange fit = base.resolve(context);
    double lo = min ?? fit.min;
    double hi = max ?? fit.max;
    if (!(hi > lo)) {
      // The data lies beyond the end that was given: keep a window as wide
      // as the fit on the right side of it.
      final double span = fit.max > fit.min ? fit.max - fit.min : 1;
      if (min != null) {
        hi = lo + span;
      } else {
        lo = hi - span;
      }
    }
    return ChartRange(lo, hi);
  }

  @override
  bool get dependsOnVisibleData => base.dependsOnVisibleData;

  @override
  bool operator ==(Object other) =>
      other is _PinnedRange && other.base == base && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(base, min, max);
}

// The stores of a description, and what the series need to stand beside or
// on each other. Made once for a description and disposed with it.
class _Plan {
  _Plan(this.chart)
    : data = List<ChartData?>.filled(chart.series.length, null),
      hasBase = List<bool>.filled(chart.series.length, false),
      barSlots = List<int>.filled(chart.series.length, 0) {
    switch (chart.kind) {
      case SpecKind.cartesian || SpecKind.radial || SpecKind.pie:
        _columns();
      case SpecKind.heatmap:
        final SpecSeries s = chart.series.first;
        data[0] = _keep(ChartData.fromColumns(s.columns));
      case SpecKind.calendar:
        final SpecSeries s = chart.series.first;
        // A day that is not listed counts as 0, as a day without a commit or
        // a step does. One listed as null has no cell.
        data[0] = _keep(
          ChartData.calendar(
            s.days,
            firstDayOfWeek: s.sundayFirst ? DateTime.sunday : DateTime.monday,
            missing: 0,
          ),
        );
      case SpecKind.treemap:
        data[0] = _keep(ChartData.fromValues(chart.series.first.columns.first));
      case SpecKind.timeline:
        for (final (int i, SpecSeries s) in chart.series.indexed) {
          data[i] = _keep(_store(s.xs, s.columns));
        }
      case SpecKind.gauge:
        break;
    }
  }

  final SpecChart chart;
  final List<ChartData> _stores = <ChartData>[];

  /// The store of each series. A gauge has none.
  final List<ChartData?> data;

  /// Whether value column 1 of a series is what its marks stand on: the
  /// layer below it in a stack, or the low end of a range.
  final List<bool> hasBase;

  /// Each stack shares one slot. Keep the original series order for layers
  /// and legends, even when a line is drawn between two bar series.
  final List<int> barSlots;
  int barCount = 1;

  /// The width of a bar as a fraction of [barStep].
  double widthFactor = 0.7;

  /// The distance between two bars of a series, in data units.
  double? barStep;

  ChartData _keep(ChartData store) {
    _stores.add(store);
    return store;
  }

  void dispose() {
    for (final ChartData store in _stores) {
      store.dispose();
    }
  }

  ChartData _store(List<double> xs, List<List<double>> columns) =>
      ChartData(valueColumns: columns.length, capacity: xs.length)..addRows(xs, columns);

  void _columns() {
    final List<SpecSeries> series = chart.series;
    // Each stack of bars takes one place beside the other bars.
    final List<List<int>> places = <List<int>>[];
    for (final List<int> stack in chart.stacks) {
      final bool bars = series[stack.first].type == SpecSeriesType.bar;
      if (bars) places.add(stack);
      final List<ChartData> layers = <ChartData>[
        for (final int i in stack) _store(series[i].xs, series[i].columns),
      ];
      // Bars with gains and losses stack away from zero on both sides.
      final List<ChartData> tops = ChartData.stacked(
        layers,
        diverging: bars,
        percent: chart.percent,
      );
      for (final ChartData layer in layers) {
        layer.dispose();
      }
      for (final (int n, int i) in stack.indexed) {
        data[i] = _keep(tops[n]);
        hasBase[i] = true;
      }
    }
    for (final (int i, SpecSeries s) in series.indexed) {
      if (data[i] != null) continue;
      if (s.type == SpecSeriesType.bar) places.add(<int>[i]);
      hasBase[i] = s.isRange;
      data[i] = _keep(
        _store(s.xs, s.isSized ? <List<double>>[s.columns[0], _radii(s)] : s.columns),
      );
    }

    if (places.isEmpty) return;
    double step = double.infinity;
    if (chart.x.type == SpecAxisType.category) {
      step = 1;
    } else {
      for (final List<int> place in places) {
        final List<double> xs = series[place.first].xs;
        for (int i = 1; i < xs.length; i++) {
          final double gap = xs[i] - xs[i - 1];
          if (gap > 0 && gap < step) step = gap;
        }
      }
    }
    if (step.isFinite) barStep = step;
    if (places.length < 2) return;
    // Keep stacks and single bars in the order of their first series.
    if (chart.stacks.isNotEmpty) places.sortBy((List<int> place) => place.first);
    barCount = places.length;
    widthFactor = 0.8 / barCount;
    for (final (int n, List<int> place) in places.indexed) {
      for (final int i in place) {
        barSlots[i] = n;
      }
    }
  }

  // The sizes of a bubble chart as radii: the area of a dot follows its
  // value, and the largest is 22 logical pixels across its radius.
  static List<double> _radii(SpecSeries s) {
    final List<double> sizes = s.columns[1];
    double largest = 0;
    for (final double size in sizes) {
      if (size > largest) largest = size;
    }
    return <double>[
      for (final double size in sizes)
        size > 0 && largest > 0 ? 3 + 19 * math.sqrt(size / largest) : 3,
    ];
  }
}

class _JsonChartState extends State<JsonChart> {
  _Plan? _plan;
  List<ChartSpecError> _errors = const <ChartSpecError>[];

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(JsonChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameJson(oldWidget.source, widget.source)) _read();
  }

  @override
  void dispose() {
    _plan?.dispose();
    super.dispose();
  }

  void _read() {
    _plan?.dispose();
    _plan = null;
    _errors = const <ChartSpecError>[];
    try {
      _plan = _Plan(specChartOf(ChartSpec.parse(widget.source)));
    } on ChartSpecException catch (exception) {
      _errors = exception.errors;
    }
  }

  @override
  Widget build(BuildContext context) {
    final _Plan? plan = _plan;
    if (plan == null) {
      return (widget.errorBuilder ?? JsonChart.defaultErrorBuilder)(context, _errors);
    }
    ChartThemeData theme = ChartTheme.of(context);
    final List<Color>? colors = plan.chart.colors;
    if (colors != null) theme = theme.copyWith(palette: colors);
    final _Builder builder = _Builder(plan, theme, widget.controller, ChartLocale.maybeOf(context));
    final Widget chart = switch (plan.chart.kind) {
      SpecKind.cartesian => builder.cartesian(),
      SpecKind.heatmap => builder.heatmap(),
      SpecKind.calendar => builder.calendar(),
      SpecKind.pie => builder.pie(),
      SpecKind.radial => builder.radial(),
      SpecKind.gauge => builder.gauge(),
      SpecKind.treemap => builder.treemap(),
      SpecKind.timeline => builder.timeline(),
    };
    // A new description is a new chart: its window and its animations start
    // again.
    return KeyedSubtree(
      key: ObjectKey(plan),
      child: colors == null ? chart : ChartTheme(data: theme, child: chart),
    );
  }
}

// One line of a tooltip.
typedef _TipRow = ({Color? color, String? label, String value});

class _TipBox extends StatelessWidget {
  const _TipBox({this.title, required this.rows});

  final String? title;
  final List<_TipRow> rows;

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.tooltipColor,
        borderRadius: const BorderRadius.all(Radius.circular(6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: DefaultTextStyle(
          style: theme.tooltipTextStyle,
          // In a plot lower than the lines of the tooltip, the last of them are cut off.
          child: SingleChildScrollView(
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null)
                  Text(
                    title!,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                for (final _TipRow row in rows)
                  // In a plot too narrow for a line, the name is shortened and the value moves
                  // below it: nothing is drawn past the edge.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      if (row.color != null || row.label != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (row.color != null)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 6),
                                child: SizedBox.square(
                                  dimension: 8,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: row.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            if (row.label != null)
                              Flexible(
                                child: Text(
                                  '${row.label}: ',
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      Text(row.value),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Makes the widgets of one build of a description.
class _Builder {
  _Builder(this.plan, this.theme, this.controller, this.locale);

  final _Plan plan;
  final ChartThemeData theme;
  final ChartController? controller;

  // The formatters of a `ChartLocale` above the chart, or null without one.
  final ChartLocaleData? locale;

  SpecChart get chart => plan.chart;
  List<SpecSeries> get series => chart.series;

  Color colorOf(int index) => series[index].color ?? theme.seriesColor(index);

  String number(double value) => (locale ?? const ChartLocaleData()).formatNumber(value);

  // The short names of the days of the week, from Monday on.
  List<String> get _days {
    final ChartLocaleData? own = locale;
    if (own == null) return _weekdays;
    // 5 January 2026 was a Monday.
    return <String>[
      for (int d = 0; d < 7; d++) own.date(DateTime(2026, 1, 5 + d), ChartLocaleData.weekday),
    ];
  }

  String? get semanticLabel => chart.description ?? chart.title;

  // ------------------------------------------------------------- chrome

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: Text(
        text,
        style: theme.labelStyle.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: theme.foreground,
        ),
      ),
    ),
  );

  Widget _axisTitle(String text, {bool turned = false}) {
    final Widget title = Align(
      heightFactor: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Text(text, style: theme.labelStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
    return turned ? RotatedBox(quarterTurns: 3, child: title) : title;
  }

  SpecLegend _legend({required bool wanted}) =>
      chart.legend ?? (wanted ? SpecLegend.bottom : SpecLegend.none);

  List<Widget> _legendAt(SpecLegend place, SpecLegend legend) => <Widget>[
    if (legend == place) const ChartLegend(alignment: WrapAlignment.center),
  ];

  ChartTickFormatter? _format(SpecAxis axis) => axis.prefix.isEmpty && axis.suffix.isEmpty
      ? null
      : (ChartTick tick) => tick.label.isEmpty ? '' : axis.decorate(tick.label);

  // A line on the other axis keeps its own range and units.
  bool _percentAxis(bool onY2) {
    if (!chart.percent) return false;
    final Iterable<SpecSeries> here = series.where((SpecSeries s) => s.onY2 == onY2);
    return here.isNotEmpty && here.every((SpecSeries s) => s.type.stackable);
  }

  ChartTickFormatter? _valueFormat(SpecAxis axis, {bool onY2 = false}) => _percentAxis(onY2)
      ? (ChartTick tick) => tick.label.isEmpty ? '' : '${tick.label}%'
      : _format(axis);

  Widget _appear(Widget child, ChartAppearEffect effect) =>
      chart.animate ? ChartAppear(effect: effect, child: child) : child;

  List<Widget> _pointer({required Widget crosshair, required ChartTooltipBuilder tip}) => <Widget>[
    if (chart.tooltip) crosshair,
    if (chart.tooltip) ChartTooltip(builder: tip),
  ];

  // ---------------------------------------------------------- cartesian

  ChartRangePolicy _ends(SpecAxis axis, ChartRangePolicy fit) {
    final double? min = axis.min;
    final double? max = axis.max;
    if (min != null && max != null) return FixedRange(min, max);
    return min == null && max == null ? fit : _PinnedRange(fit, min: min, max: max);
  }

  ChartScale _positionScale({required bool reversed}) {
    final SpecAxis x = chart.x;
    final ChartLimits limits = chart.zoom
        ? const ChartLimits.data(padding: 0.02)
        : const ChartLimits();
    final bool dots = series.any((SpecSeries s) => s.type == SpecSeriesType.scatter);
    final ChartRangePolicy fit = _ends(x, FitDataRange(padding: dots ? 0.06 : 0));
    switch (x.type) {
      case SpecAxisType.category:
        final int count = x.categories?.length ?? 0;
        return BandScale(
          labels: x.categories,
          range: x.fixedBands && count > 0 ? FixedRange(-0.5, count - 0.5) : const FitBandsRange(),
          limits: limits,
          // Every category has a label while there is room for it.
          ticks: const BandTicks(spacing: 28),
          reversed: reversed,
        );
      case SpecAxisType.time:
        return TimeScale(
          range: fit,
          limits: limits,
          ticks: const TimeTicks(spacing: 60),
          reversed: reversed,
        );
      case SpecAxisType.log:
        return LogScale(range: fit, limits: limits, reversed: reversed);
      case SpecAxisType.linear:
        return LinearScale(range: fit, limits: limits, reversed: reversed);
    }
  }

  ChartScale _valueScale(SpecAxis axis, {required bool onY2}) {
    if (_percentAxis(onY2)) {
      return LinearScale(range: _ends(axis, const FixedRange(0, 100)), reversed: axis.reversed);
    }
    bool zero = false;
    bool labels = false;
    for (final SpecSeries s in series) {
      if (s.onY2 != onY2) continue;
      // Bars and areas stand on zero, unless each says where it starts.
      if ((s.type == SpecSeriesType.bar ||
              s.type == SpecSeriesType.area ||
              s.type == SpecSeriesType.histogram) &&
          !s.isRange) {
        zero = true;
      }
      labels = labels || s.labels;
    }
    final double padding = labels ? 0.16 : 0.08;
    final ChartRangePolicy range = _ends(
      axis,
      chart.zoom
          ? FitVisibleRange(padding: padding, includeZero: zero)
          : FitDataRange(padding: padding, includeZero: zero),
    );
    return axis.type == SpecAxisType.log
        ? LogScale(range: range, reversed: axis.reversed)
        : LinearScale(range: range, reversed: axis.reversed);
  }

  String _positionText(double value) {
    final SpecAxis x = chart.x;
    switch (x.type) {
      case SpecAxisType.category:
        final List<String> names = x.categories ?? const <String>[];
        final int i = value.round();
        return i >= 0 && i < names.length ? names[i] : number(value);
      case SpecAxisType.time:
        return _moment(value, locale);
      case SpecAxisType.linear:
      case SpecAxisType.log:
        return x.decorate(number(value));
    }
  }

  Widget _cartesianSeries(int i) {
    final SpecSeries s = series[i];
    final ChartData data = plan.data[i]!;
    final Color color = colorOf(i);
    final bool lying = chart.horizontal;
    final Object yScale = s.onY2 ? 'y2' : kChartY;
    final bool based = plan.hasBase[i];
    switch (s.type) {
      case SpecSeriesType.line:
      case SpecSeriesType.area:
        final bool area = s.type == SpecSeriesType.area;
        return _appear(
          LineSeries(
            id: i,
            data: data,
            label: s.name,
            color: color,
            width: s.width,
            curve: s.curve,
            movingAverage: s.movingAverage,
            exponentialMovingAverage: s.exponentialMovingAverage,
            dash: s.dash ? _dashes : null,
            pointRadius: s.points ? 3 : 0,
            // An area that stands on nothing reaches down to zero.
            fillColor: area && !based ? color.withValues(alpha: 0.22) : null,
            baseline: area && !based ? 0 : null,
            baseColumn: area && based ? 1 : null,
            yScale: yScale,
          ),
          area ? ChartAppearEffect.growY : ChartAppearEffect.reveal,
        );
      case SpecSeriesType.histogram:
        return _appear(
          HistogramSeries(
            id: i,
            data: data,
            label: s.name,
            bins: s.bins,
            binWidth: s.binWidth,
            color: color,
            yScale: yScale,
          ),
          ChartAppearEffect.growY,
        );
      case SpecSeriesType.bar:
        final bool grouped = chart.barWidth != null && plan.barCount > 1;
        final int slot = plan.barSlots[i];
        final Widget bar = _appear(
          BarSeries(
            id: i,
            data: data,
            label: s.name,
            color: color,
            baseColumn: based ? 1 : null,
            direction: lying ? Axis.horizontal : Axis.vertical,
            widthFactor: plan.widthFactor,
            width: chart.barWidth,
            step: plan.barStep,
            offset: grouped
                ? 0
                : (slot - (plan.barCount - 1) / 2) * plan.widthFactor * (plan.barStep ?? 1),
            cornerRadius: chart.stacked ? 0 : 3,
            yScale: yScale,
          ),
          lying ? ChartAppearEffect.growX : ChartAppearEffect.growY,
        );
        if (!grouped) return bar;
        return BarGroupSlot(
          index: slot,
          count: plan.barCount,
          gap: 0,
          width: chart.barWidth,
          child: bar,
        );
      case SpecSeriesType.scatter:
        return _appear(
          ScatterSeries(
            id: i,
            data: data,
            label: s.name,
            color: s.isSized ? color.withValues(alpha: 0.6) : color,
            sizeColumn: s.isSized ? 1 : null,
            pointRadius: 4,
            yScale: yScale,
          ),
          ChartAppearEffect.fade,
        );
      case SpecSeriesType.candlestick:
        return _appear(
          CandlestickSeries(
            id: i,
            data: data,
            label: s.name,
            upColor: s.upColor ?? const Color(0xFF59A14F),
            downColor: s.downColor ?? const Color(0xFFE15759),
            style: s.style,
            yScale: yScale,
          ),
          ChartAppearEffect.fade,
        );
      case SpecSeriesType.heatmap:
      case SpecSeriesType.calendar:
      case SpecSeriesType.pie:
      case SpecSeriesType.radar:
      case SpecSeriesType.rose:
      case SpecSeriesType.gauge:
      case SpecSeriesType.treemap:
      case SpecSeriesType.timeline:
        throw StateError('${s.type.name} is not a series of a chart with axes');
    }
  }

  // The value a mark of series [i] stands for itself: the size of a layer of
  // a stack, not the height it reaches.
  double _own(int i, ChartHit mark) {
    final int? row = mark.index;
    final ChartData? data = plan.data[i];
    if (!plan.hasBase[i] || series[i].isRange || row == null || data == null) return mark.value;
    if (row < 0 || row >= data.length) return mark.value;
    return data.value(row) - data.value(row, 1);
  }

  String? _label(int i, ChartHit mark, SpecAxis axis) {
    final ChartShare? share = mark.share;
    if (share != null) return share.percent == 0 ? null : '${number(share.percent)}%';
    final double value = _own(i, mark);
    return value.isNaN ? null : axis.decorate(number(value));
  }

  String _shareText(ChartShare share, SpecAxis axis) =>
      '${axis.decorate(number(share.value))} (${number(share.percent)}%)';

  Widget _cartesianTip(BuildContext context, List<ChartHit> hits) {
    String placeOf(ChartHit hit) =>
        hit.bin?.interval(locale: locale, decorate: chart.x.decorate) ??
        _positionText(hit.argument);
    final List<_TipRow> rows = <_TipRow>[];
    // The place of the point closest to the pointer, and below it a row for
    // each series in the order of the description.
    String? title;
    final Map<int, ChartHit> bySeries = <int, ChartHit>{};
    for (final ChartHit hit in hits) {
      final Object? id = hit.series?.id;
      if (id is! int || id < 0 || id >= series.length) continue;
      if (series[id].type != SpecSeriesType.scatter) title ??= placeOf(hit);
      bySeries[id] ??= hit;
    }
    for (int id = 0; id < series.length; id++) {
      final ChartHit? hit = bySeries[id];
      if (hit == null) continue;
      final SpecSeries s = series[id];
      final SpecAxis axis = s.onY2 ? chart.y2 ?? chart.y : chart.y;
      String text(double value) => axis.decorate(number(value));
      final Color? color = hit.color ?? hit.series?.color;
      final Object? datum = hit.datum;
      final int? row = hit.index;
      final ChartData? data = plan.data[id];
      String value;
      if (hit.share case final ChartShare share) {
        value = _shareText(share, axis);
      } else if (datum is ChartCandle) {
        value =
            'O ${text(datum.open)}  H ${text(datum.high)}  L ${text(datum.low)}  '
            'C ${text(datum.close)}';
      } else if (s.isRange && data != null && row != null && row >= 0 && row < data.length) {
        value = '${text(data.value(row, 1))} – ${text(data.value(row))}';
      } else if (s.type == SpecSeriesType.scatter) {
        value = '${chart.x.decorate(number(hit.x))}, ${text(hit.y)}';
      } else {
        value = text(_own(id, hit));
      }
      if (s.type != SpecSeriesType.scatter) {
        // A series without a point at that place shows its closest one.
        final String place = placeOf(hit);
        if (place != title) value = '$value ($place)';
      }
      rows.add((color: color, label: s.name, value: value));
    }
    return rows.isEmpty ? const SizedBox.shrink() : _TipBox(title: title, rows: rows);
  }

  Widget cartesian() {
    final bool lying = chart.horizontal;
    final SpecAxis x = chart.x;
    final SpecAxis y = chart.y;
    final SpecAxis? y2 = chart.y2;
    final bool bands = x.type == SpecAxisType.category;
    // Lying bars read from the top down, as a list does.
    final ChartScale positions = _positionScale(reversed: lying ? !x.reversed : x.reversed);
    final ChartScale values = _valueScale(y, onY2: false);
    final SpecLegend legend = _legend(
      wanted: series.where((SpecSeries s) => s.name != null).length > 1,
    );
    final Widget positionAxis = ChartAxis(
      format: _format(x),
      labelFit: bands && !lying ? const ChartLabelFit.rotate() : const ChartLabelFit.hide(),
    );
    final Widget valueAxis = ChartAxis(format: _valueFormat(y));
    final SpecAxis first = lying ? x : y;
    final SpecAxis below = lying ? y : x;
    final bool dotsOnly = series.every((SpecSeries s) => s.type == SpecSeriesType.scatter);
    return Chart(
      controller: controller,
      x: lying ? values : positions,
      y: lying ? positions : values,
      yScales: <Object, ChartScale>{if (y2 != null) 'y2': _valueScale(y2, onY2: true)},
      left: <Widget>[
        ..._legendAt(SpecLegend.left, legend),
        if (first.show && first.title != null) _axisTitle(first.title!, turned: true),
        if (first.show) lying ? positionAxis : valueAxis,
      ],
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ..._legendAt(SpecLegend.top, legend),
      ],
      right: <Widget>[
        if (y2 != null && y2.show) ChartAxis(scale: 'y2', format: _valueFormat(y2, onY2: true)),
        if (y2 != null && y2.show && y2.title != null) _axisTitle(y2.title!, turned: true),
        ..._legendAt(SpecLegend.right, legend),
      ],
      bottom: <Widget>[
        if (below.show) lying ? valueAxis : positionAxis,
        if (below.show && below.title != null) _axisTitle(below.title!),
        ..._legendAt(SpecLegend.bottom, legend),
      ],
      semanticLabel: semanticLabel,
      children: <Widget>[
        for (final SpecBand band in chart.bands) _referenceBand(band),
        // Lines across the values; across the positions too where those are
        // numbers or dates.
        if (chart.grid) ChartGrid(vertical: lying || !bands, horizontal: !lying || !bands),
        for (int i = 0; i < series.length; i++) _cartesianSeries(i),
        for (final SpecLine line in chart.lines) _referenceLine(line),
        for (final (int i, SpecSeries s) in series.indexed)
          if (s.labels)
            ChartDataLabels(
              series: i,
              position: plan.hasBase[i] && !s.isRange
                  ? ChartDataLabelPosition.center
                  : ChartDataLabelPosition.outside,
              format: (ChartHit mark) => _label(i, mark, s.onY2 ? y2 ?? y : y),
            ),
        if (chart.zoom) const ChartPanZoom(),
        ..._pointer(
          crosshair: dotsOnly
              ? const ChartCrosshair.point(showPoints: true)
              : ChartCrosshair(mode: lying ? ChartHitMode.nearestY : ChartHitMode.nearestX),
          tip: _cartesianTip,
        ),
      ],
    );
  }

  Widget _referenceBand(SpecBand band) {
    // As with reference lines, x still means positions when the bars lie.
    final bool alongX = band.vertical != chart.horizontal;
    final makeBand = alongX ? ChartReferenceBand.x : ChartReferenceBand.y;
    return makeBand(
      band.from,
      band.to,
      scale: alongX ? kChartX : (band.onY2 ? 'y2' : kChartY),
      color: band.color,
      borderColor: band.borderColor,
      borderWidth: band.borderWidth,
      dash: band.dash ? _dashes : null,
      label: band.label == null
          ? null
          : Text(band.label!, maxLines: 1, overflow: TextOverflow.ellipsis),
      includeInRange: band.includeInRange,
    );
  }

  Widget _referenceLine(SpecLine line) {
    final Widget? label = line.label == null ? null : Text(line.label!);
    final List<double>? dash = line.dash ? _dashes : null;
    // A line at a value lies across a chart of standing bars and stands in
    // one of lying bars, where the value axis is the horizontal one.
    final bool alongX = line.vertical != chart.horizontal;
    if (alongX) {
      return ChartReferenceLine.x(
        line.value,
        color: line.color,
        dash: dash,
        label: label,
        includeInRange: !line.vertical,
      );
    }
    return ChartReferenceLine.y(
      line.value,
      scale: line.onY2 ? 'y2' : kChartY,
      color: line.color,
      dash: dash,
      label: label,
      includeInRange: !line.vertical,
    );
  }

  // ----------------------------------------------------------- heatmaps

  Widget heatmap() {
    final SpecSeries s = series.first;
    final List<String> columns = chart.x.categories ?? _numbered(s.xs.length);
    final List<String> rows = s.rows ?? _numbered(s.columns.length);
    final SpecLegend legend = _legend(wanted: s.steps != null);
    const ChartAxis rowAxis = ChartAxis(showLine: false, tickLength: 0);
    return Chart(
      controller: controller,
      x: BandScale(labels: columns, ticks: const BandTicks(spacing: 1)),
      y: BandScale(labels: rows, ticks: const BandTicks(spacing: 1), reversed: true),
      left: <Widget>[
        ..._legendAt(SpecLegend.left, legend),
        if (chart.y.show && chart.y.title != null) _axisTitle(chart.y.title!, turned: true),
        if (chart.y.show) rowAxis,
      ],
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ..._legendAt(SpecLegend.top, legend),
      ],
      right: _legendAt(SpecLegend.right, legend),
      bottom: <Widget>[
        if (chart.x.show)
          const ChartAxis(showLine: false, tickLength: 0, labelFit: ChartLabelFit.rotate()),
        if (chart.x.show && chart.x.title != null) _axisTitle(chart.x.title!),
        ..._legendAt(SpecLegend.bottom, legend),
      ],
      semanticLabel: semanticLabel,
      children: <Widget>[
        _appear(
          HeatmapSeries(
            id: 0,
            data: plan.data[0]!,
            label: s.name,
            labels: rows,
            color: colorOf(0),
            colors: s.colors,
            min: s.min,
            max: s.max,
            steps: s.steps,
            gap: 2,
            cornerRadius: 2,
          ),
          ChartAppearEffect.fade,
        ),
        if (s.labels) const ChartDataLabels(position: ChartDataLabelPosition.center),
        ..._pointer(
          crosshair: const ChartCrosshair.point(),
          tip: (BuildContext context, List<ChartHit> hits) {
            final ChartHit hit = hits.first;
            final int row = hit.y.round();
            final int column = hit.x.round();
            return _TipBox(
              title: <String>[
                if (row >= 0 && row < rows.length) rows[row],
                if (column >= 0 && column < columns.length) columns[column],
              ].join(' · '),
              rows: <_TipRow>[(color: hit.color, label: s.name, value: number(hit.value))],
            );
          },
        ),
      ],
    );
  }

  Widget calendar() {
    final SpecSeries s = series.first;
    final SpecLegend legend = _legend(wanted: s.steps != null);
    final List<String> names = _days;
    final List<String> days = s.sundayFirst ? <String>[names.last, ...names.take(6)] : names;
    final ChartData store = plan.data[0]!;
    final int weeks = math.max(1, store.length);
    // A row is the middle of its week: where the first week begins and the last one ends.
    const double week = ChartData.millisecondsPerWeek;
    final double start = store.isEmpty ? 0 : store.x(0) - week / 2;
    final double end = start + store.length * week;
    // What the chart needs around its cells: the names of the days beside
    // them, and the months, the title and the legend above and below.
    const double beside = 36;
    final bool below = legend == SpecLegend.top || legend == SpecLegend.bottom;
    final double around = 20 + (chart.title == null ? 0 : 28) + (below ? 26 : 0);
    // The legend begins where the weeks do.
    List<Widget> legendAt(SpecLegend place) => <Widget>[
      if (legend == place)
        ChartLegend(alignment: below ? WrapAlignment.start : WrapAlignment.center),
    ];
    Widget calendar(double shown) => Chart(
      controller: controller,
      // The plot has room for [shown] weeks; the weeks of the data are the first of them.
      x: TimeScale(
        utc: true,
        range: FixedRange(start, start + shown * week),
        ticks: const TimeTicks(spacing: 56),
      ),
      // Every day has its name while the cells are as high as a line of text.
      y: BandScale(labels: days, reversed: true, ticks: const BandTicks(spacing: 14)),
      left: <Widget>[...legendAt(SpecLegend.left), const ChartAxis(showLine: false, tickLength: 0)],
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ...legendAt(SpecLegend.top),
        // No month is named past the last week.
        ChartAxis(
          showLine: false,
          tickLength: 0,
          format: (ChartTick tick) => tick.value < end ? tick.label : '',
        ),
      ],
      right: legendAt(SpecLegend.right),
      bottom: legendAt(SpecLegend.bottom),
      semanticLabel: semanticLabel,
      children: <Widget>[
        _appear(
          HeatmapSeries(
            id: 0,
            data: store,
            label: s.name,
            step: week,
            color: colorOf(0),
            colors: s.colors,
            min: s.min,
            max: s.max,
            steps: s.steps,
            gap: 2,
            cornerRadius: 2,
          ),
          ChartAppearEffect.fade,
        ),
        ..._pointer(
          crosshair: const ChartCrosshair.point(),
          tip: (BuildContext context, List<ChartHit> hits) {
            final ChartHit hit = hits.first;
            final DateTime day = ChartData.calendarDay(hit.x, hit.y.round());
            return _TipBox(
              title:
                  locale?.date(day, ChartLocaleData.weekdayDate) ??
                  '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]} ${day.year}',
              rows: <_TipRow>[(color: hit.color, label: s.name, value: number(hit.value))],
            );
          },
        ),
      ],
    );
    // A day is a square: as large as the width and the height allow, and in
    // a list, where the height is free, as large as the width allows. The
    // chart keeps the width, for its title and its legend: where the height
    // decides, or the weeks are few, the weeks stand at its start and the
    // rest of the plot is empty.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double width = box.hasBoundedWidth ? box.maxWidth : 320;
        final double room = math.max(1, width - beside);
        final double cell = math.max(2, math.min(room / weeks, (box.maxHeight - around) / 7));
        return Align(
          alignment: AlignmentDirectional.topStart,
          widthFactor: box.hasBoundedWidth ? null : 1,
          heightFactor: box.hasBoundedHeight ? null : 1,
          child: SizedBox(
            width: width,
            height: around + cell * 7,
            child: calendar(math.max(weeks.toDouble(), room / cell)),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------ treemap

  Widget treemap() {
    final SpecSeries s = series.first;
    final SpecAxis y = chart.y;
    final List<List<String>>? groups = s.groups;
    // The tiles of groups take the colours of their groups, unless the
    // description asks for colours that stand for values.
    final bool shaded =
        groups == null || s.colors != null || s.steps != null || s.min != null || s.max != null;
    final SpecLegend legend = _legend(wanted: shaded ? s.steps != null : true);
    final ChartValueFormatter? format = y.prefix.isEmpty && y.suffix.isEmpty
        ? null
        : (double value) => y.decorate(number(value));
    return Chart(
      controller: controller,
      left: _legendAt(SpecLegend.left, legend),
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ..._legendAt(SpecLegend.top, legend),
      ],
      right: _legendAt(SpecLegend.right, legend),
      bottom: _legendAt(SpecLegend.bottom, legend),
      semanticLabel: semanticLabel,
      children: <Widget>[
        _appear(
          TreemapSeries(
            id: 0,
            data: plan.data[0]!,
            label: s.name,
            labels: s.names,
            groups: groups,
            colorColumn: groups != null && shaded ? 0 : null,
            color: colorOf(0),
            colors: s.colors,
            min: s.min,
            max: s.max,
            steps: s.steps,
            format: format,
            cornerRadius: 2,
          ),
          ChartAppearEffect.fade,
        ),
        ..._pointer(
          crosshair: const ChartCrosshair.point(),
          tip: (BuildContext context, List<ChartHit> hits) {
            for (final ChartHit hit in hits) {
              final Object? tile = hit.datum;
              if (tile is! ChartTreemapTile) continue;
              return _TipBox(
                title: tile.groups.isEmpty ? null : tile.groups.join(' › '),
                rows: <_TipRow>[
                  (color: hit.color, label: tile.label, value: y.decorate(number(tile.value))),
                ],
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }

  // ----------------------------------------------------------- timeline

  // How long a bar of a timeline lasts: whole days from a midnight to a
  // midnight, and otherwise the largest unit that is at least one.
  String _lasting(double from, double to) {
    final ChartLocaleData words = locale ?? const ChartLocaleData();
    String count(double value, String unit) {
      final double shown = value >= 10 ? value.roundToDouble() : (value * 10).round() / 10;
      return '${words.number(shown, shown == shown.roundToDouble() ? 0 : 1)} $unit';
    }

    final DateTime start = DateTime.fromMillisecondsSinceEpoch(from.round());
    final DateTime end = DateTime.fromMillisecondsSinceEpoch(to.round());
    bool midnight(DateTime t) =>
        t.hour == 0 && t.minute == 0 && t.second == 0 && t.millisecond == 0;
    if (midnight(start) && midnight(end)) {
      // Counted by the calendar, so a day that a clock change makes longer or
      // shorter is still a day.
      final int days = DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
      return days == 1 ? '1 day' : '${words.number(days.toDouble(), 0)} days';
    }
    final double span = to - from;
    const double hour = 3600000;
    if (span >= 24 * hour) {
      final String days = count(span / (24 * hour), 'days');
      return days == '1 days' ? '1 day' : days;
    }
    if (span >= hour) return count(span / hour, 'h');
    if (span >= 60000) return count(span / 60000, 'min');
    return count(span / 1000, 's');
  }

  Widget timeline() {
    final SpecAxis x = chart.x;
    final SpecAxis lanesAxis = chart.y;
    final List<String> lanes = lanesAxis.categories ?? const <String>[];
    final bool dates = x.type == SpecAxisType.time;
    final ChartLimits limits = chart.zoom
        ? const ChartLimits.data(padding: 0.02)
        : const ChartLimits();
    final ChartRangePolicy fit = _ends(x, const FitDataRange(padding: 0.04));
    final ChartScale along = dates
        ? TimeScale(
            range: fit,
            limits: limits,
            ticks: const TimeTicks(spacing: 60),
            reversed: x.reversed,
          )
        : LinearScale(range: fit, limits: limits, reversed: x.reversed);
    final SpecLegend legend = _legend(
      wanted: series.where((SpecSeries s) => s.name != null).length > 1,
    );
    String at(double value) => dates ? _moment(value, locale) : x.decorate(number(value));
    return Chart(
      controller: controller,
      x: along,
      // The first lane on top, and every lane shown, also one without a bar.
      y: BandScale(
        labels: lanes,
        range: FixedRange(-0.5, math.max(1, lanes.length) - 0.5),
        // Every lane has its name while the lanes are as high as a line of text.
        ticks: const BandTicks(spacing: 14),
        reversed: true,
      ),
      left: <Widget>[
        ..._legendAt(SpecLegend.left, legend),
        if (lanesAxis.show && lanesAxis.title != null) _axisTitle(lanesAxis.title!, turned: true),
        if (lanesAxis.show) const ChartAxis(showLine: false, tickLength: 0),
      ],
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ..._legendAt(SpecLegend.top, legend),
      ],
      right: _legendAt(SpecLegend.right, legend),
      bottom: <Widget>[
        if (x.show) ChartAxis(format: _format(x)),
        if (x.show && x.title != null) _axisTitle(x.title!),
        ..._legendAt(SpecLegend.bottom, legend),
      ],
      semanticLabel: semanticLabel,
      children: <Widget>[
        if (chart.grid) const ChartGrid(horizontal: false),
        for (final (int i, SpecSeries s) in series.indexed)
          _appear(
            BarSeries(
              id: i,
              data: plan.data[i]!,
              label: s.name,
              color: colorOf(i),
              baseColumn: 1,
              direction: Axis.horizontal,
              step: 1,
              widthFactor: 0.6,
              width: chart.barWidth,
              cornerRadius: 3,
              roundBase: true,
            ),
            ChartAppearEffect.growX,
          ),
        for (final (int i, SpecSeries s) in series.indexed)
          if (s.texts != null)
            ChartDataLabels(
              series: i,
              position: ChartDataLabelPosition.insideBase,
              overflow: ChartLabelOverflow.ellipsis,
              format: (ChartHit mark) {
                final int? row = mark.index;
                final List<String?> texts = s.texts!;
                return row == null || row < 0 || row >= texts.length ? null : texts[row];
              },
            ),
        if (chart.zoom) const ChartPanZoom(),
        ..._pointer(
          crosshair: const ChartCrosshair.point(),
          tip: (BuildContext context, List<ChartHit> hits) {
            for (final ChartHit hit in hits) {
              final Object? id = hit.series?.id;
              final int? row = hit.index;
              if (id is! int || id < 0 || id >= series.length || row == null) continue;
              final SpecSeries s = series[id];
              final ChartData data = plan.data[id]!;
              if (row < 0 || row >= data.length) continue;
              final double end = data.value(row);
              final double start = data.value(row, 1);
              final int lane = data.x(row).round();
              final String? text = s.texts?[row];
              final String span = '${at(start)} – ${at(end)}';
              return _TipBox(
                title: text ?? (lane >= 0 && lane < lanes.length ? lanes[lane] : null),
                rows: <_TipRow>[
                  (
                    color: hit.color ?? colorOf(id),
                    label: s.name,
                    value: dates && end > start ? '$span (${_lasting(start, end)})' : span,
                  ),
                ],
              );
            }
            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }

  // -------------------------------------------------------------- polar

  Widget _polarTip(BuildContext context, List<ChartHit> hits) {
    final List<_TipRow> rows = <_TipRow>[];
    final List<String>? names = chart.x.categories;
    String? title;
    for (final ChartHit hit in hits) {
      final Object? id = hit.series?.id;
      if (id is! int || id < 0 || id >= series.length) continue;
      final SpecSeries s = series[id];
      String value = hit.share != null
          ? _shareText(hit.share!, chart.y)
          : chart.y.decorate(number(hit.value));
      if (s.type == SpecSeriesType.pie) {
        double total = 0;
        for (final double slice in s.columns.first) {
          total += slice;
        }
        if (total > 0) value = '$value (${(hit.value / total * 100).round()}%)';
      } else if (chart.kind == SpecKind.radial && names != null) {
        final int at = hit.x.round();
        if (at >= 0 && at < names.length) title ??= names[at];
      }
      rows.add((color: hit.color ?? hit.series?.color, label: hit.label ?? s.name, value: value));
    }
    return rows.isEmpty ? const SizedBox.shrink() : _TipBox(title: title, rows: rows);
  }

  Widget pie() {
    final SpecSeries s = series.first;
    final List<String>? names = chart.x.categories;
    final SpecLegend legend = _legend(wanted: names != null && names.length > 1);
    double total = 0;
    for (final double slice in s.columns.first) {
      total += slice;
    }
    return PolarChart(
      controller: controller,
      innerRadius: s.hole,
      // Labels beside the pie need room for their text.
      margin: s.labels
          ? const EdgeInsets.symmetric(horizontal: 52, vertical: 20)
          : const EdgeInsets.all(8),
      left: _legendAt(SpecLegend.left, legend),
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ..._legendAt(SpecLegend.top, legend),
      ],
      right: _legendAt(SpecLegend.right, legend),
      bottom: _legendAt(SpecLegend.bottom, legend),
      semanticLabel: semanticLabel,
      children: <Widget>[
        _appear(
          PieSeries(id: 0, data: plan.data[0]!, label: s.name, labels: names, gap: 2),
          ChartAppearEffect.reveal,
        ),
        if (s.labels)
          ChartDataLabels(
            leader: const ChartLabelLeader(),
            format: (ChartHit mark) =>
                total > 0 && mark.value > 0 ? '${(mark.value / total * 100).round()}%' : null,
          ),
        ..._pointer(crosshair: const ChartCrosshair.point(), tip: _polarTip),
      ],
    );
  }

  Widget radial() {
    if (chart.maxLabelLines == null && chart.maxLabelWidth == null) {
      return _radial(const EdgeInsets.symmetric(horizontal: 44, vertical: 24));
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double line = MediaQuery.maybeTextScalerOf(context)?.scale(16) ?? 16;
        return _radial(
          EdgeInsets.symmetric(
            horizontal: math.min(box.maxWidth / 4, (chart.maxLabelWidth ?? 84).clamp(38, 120) + 6),
            vertical: math.min(
              box.maxHeight / 5,
              (chart.maxLabelLines ?? 1).clamp(1, 3) * line + 8,
            ),
          ),
        );
      },
    );
  }

  Widget _radial(EdgeInsets margin) {
    final bool wrap = chart.maxLabelLines != null || chart.maxLabelWidth != null;
    final List<String> names = chart.x.categories ?? const <String>[];
    final bool radar = series.any((SpecSeries s) => s.type == SpecSeriesType.radar);
    final SpecLegend legend = _legend(
      wanted: series.where((SpecSeries s) => s.name != null).length > 1,
    );
    return PolarChart(
      controller: controller,
      angle: BandScale(labels: names),
      radius: LinearScale(
        range: _ends(
          chart.y,
          _percentAxis(false)
              ? const FixedRange(0, 100)
              : const FitDataRange(includeZero: true, padding: 0.05),
        ),
      ),
      innerRadius: radar ? 0 : 0.12,
      margin: margin,
      left: _legendAt(SpecLegend.left, legend),
      top: <Widget>[
        if (chart.title != null) _title(chart.title!),
        ..._legendAt(SpecLegend.top, legend),
      ],
      right: _legendAt(SpecLegend.right, legend),
      bottom: _legendAt(SpecLegend.bottom, legend),
      semanticLabel: semanticLabel,
      children: <Widget>[
        if (chart.grid)
          ChartPolarGrid(
            shape: radar ? ChartPolarGridShape.polygon : ChartPolarGridShape.circle,
            spokes: radar,
          ),
        ChartPolarAxis.angle(
          maxLabelWidth: chart.maxLabelWidth,
          labelFit: wrap
              ? ChartLabelFit.shorten(maxLines: chart.maxLabelLines ?? 1)
              : const ChartLabelFit.hide(),
        ),
        for (final (int i, SpecSeries s) in series.indexed)
          _appear(
            s.type == SpecSeriesType.radar
                ? RadarSeries(
                    id: i,
                    data: plan.data[i]!,
                    label: s.name,
                    color: colorOf(i),
                    fill: s.fill,
                  )
                : RoseSeries(
                    id: i,
                    data: plan.data[i]!,
                    label: s.name,
                    color: colorOf(i),
                    baseColumn: plan.hasBase[i] ? 1 : null,
                    gap: 2,
                    cornerRadius: plan.hasBase[i] ? 0 : 3,
                  ),
            ChartAppearEffect.growY,
          ),
        for (final (int i, SpecSeries s) in series.indexed)
          if (s.labels)
            ChartDataLabels(series: i, format: (ChartHit mark) => _label(i, mark, chart.y)),
        ..._pointer(
          crosshair: ChartCrosshair.point(showPoints: radar),
          tip: _polarTip,
        ),
      ],
    );
  }

  Widget gauge() {
    final SpecAxis y = chart.y;
    final double min = y.min ?? 0;
    final double max = y.max ?? 100;
    final Duration duration = chart.animate ? const Duration(milliseconds: 700) : Duration.zero;
    final TextStyle big = theme.labelStyle.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: theme.foreground,
    );
    double within(double value) => value.clamp(min, max).toDouble();

    if (series.length > 1) {
      // Several gauges are rings around one centre, the first innermost.
      final SpecLegend legend = _legend(
        wanted: series.where((SpecSeries s) => s.name != null).length > 1,
      );
      return PolarChart(
        controller: controller,
        angle: LinearScale(range: FixedRange(min, max)),
        radius: const BandScale(),
        innerRadius: 0.3,
        margin: const EdgeInsets.all(10),
        left: _legendAt(SpecLegend.left, legend),
        top: <Widget>[
          if (chart.title != null) _title(chart.title!),
          ..._legendAt(SpecLegend.top, legend),
        ],
        right: _legendAt(SpecLegend.right, legend),
        bottom: _legendAt(SpecLegend.bottom, legend),
        semanticLabel: semanticLabel,
        children: <Widget>[
          for (final (int i, SpecSeries s) in series.indexed)
            RadialBarSeries.value(
              within(s.value),
              at: i.toDouble(),
              id: i,
              label: s.name,
              color: colorOf(i),
              track: true,
              cap: StrokeCap.round,
              duration: duration,
            ),
          ..._pointer(crosshair: const ChartCrosshair.point(), tip: _polarTip),
        ],
      );
    }

    final SpecSeries s = series.first;
    final String value = y.decorate(number(s.value));
    return PolarChart(
      controller: controller,
      angle: LinearScale(range: FixedRange(min, max), ticks: const LinearTicks(spacing: 40)),
      startAngle: 0.75 * math.pi,
      sweepAngle: 1.5 * math.pi,
      innerRadius: s.needle ? 0.86 : 0.8,
      margin: const EdgeInsets.all(10),
      top: <Widget>[if (chart.title != null) _title(chart.title!)],
      semanticLabel: semanticLabel ?? (s.name == null ? value : '${s.name}: $value'),
      children: <Widget>[
        if (s.needle)
          ChartPolarZones(
            gap: s.zones.length > 1 ? 3 : 0,
            cornerRadius: 4,
            zones: s.zones.isEmpty
                // A needle without zones points along a plain track.
                ? <ChartPolarZone>[ChartPolarZone(min, max, theme.gridColor)]
                : <ChartPolarZone>[
                    for (final SpecZone zone in s.zones)
                      ChartPolarZone(within(zone.from), within(zone.to), zone.color),
                  ],
          )
        else
          RadialBarSeries.value(
            within(s.value),
            id: 0,
            label: s.name,
            color: colorOf(0),
            track: true,
            cap: StrokeCap.round,
            duration: duration,
          ),
        ChartPolarAxis.angle(inside: true, format: _format(y)),
        if (s.needle) ChartNeedle(value: within(s.value), length: 0.72, tail: 0.12),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            // The room between the labels on the inside of the ring. A value that is
            // wider, or a gauge that is smaller, has the value written smaller.
            final double ring = (box.biggest.shortestSide - 20) * (s.needle ? 0.86 : 0.8);
            return Align(
              alignment: s.needle ? const Alignment(0, 0.78) : Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: math.max(24, ring - 84)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(value, style: big),
                      if (s.name != null) Text(s.name!, style: theme.labelStyle),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
