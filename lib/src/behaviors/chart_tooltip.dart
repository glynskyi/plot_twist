import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Builds the content of a tooltip for the data points the user points at.
typedef ChartTooltipBuilder = Widget Function(BuildContext context, List<ChartHit> hits);

/// Shows a widget next to the data the user points at.
///
/// The tooltip follows `ChartController.focus` (set by `ChartCrosshair`, or by
/// your own code) and lists the data points that focus stands for: see
/// `ChartController.hitsFor`. By default that is one line for each series,
/// below the date or the category they stand at: see [title]. With a
/// [builder] the content is an ordinary widget of your own — it can hold
/// images, charts or buttons. It is rebuilt only when the pointed-at data
/// changes; while the chart is panned it just moves, and it is hidden once
/// its data has left the plot.
///
/// It flips to the other side of the point when it would leave the plot. With
/// [overlay] it is shown in the app's `Overlay` instead, so it can extend
/// beyond the chart and is never clipped by it.
class ChartTooltip extends StatelessWidget {
  /// Creates a tooltip.
  const ChartTooltip({
    super.key,
    this.builder,
    this.title,
    this.xScale = kChartX,
    this.yScale = kChartY,
    this.alignment = Alignment.bottomCenter,
    this.offset = const Offset(0, -12),
    this.interactive = false,
    this.overlay = false,
  }) : assert(builder == null || title == null, 'A builder writes the title itself');

  /// Builds the content. Defaults to [defaultBuilder]: a compact list of the
  /// series and their values, below a [title].
  final ChartTooltipBuilder? builder;

  /// Writes the first line of the default content for the closest of the data
  /// points it lists. Return null for a tooltip without one.
  ///
  /// Null, the default, writes what [defaultTitle] does: the date of a point
  /// on a time scale and the category of one on a band scale. A line of the
  /// tooltip that stands for another place, because its series has no point
  /// at this one, then says so: "South: 9 (Feb)".
  ///
  /// ```dart
  /// ChartTooltip(title: (ChartHit hit) => 'Week ${hit.argument.round()}')
  /// ```
  final String? Function(ChartHit hit)? title;

  /// Id of the horizontal scale the focus is on.
  final Object xScale;

  /// Id of the vertical scale the focus is on. It matters when the focus
  /// stands for points at a y or at a position, as set by a `ChartCrosshair`
  /// with another `mode` than the default; give both the same scale.
  final Object yScale;

  /// Which point of the tooltip sits on the anchor. The default puts the
  /// tooltip above the point.
  final Alignment alignment;

  /// Extra shift away from the anchor, in logical pixels.
  final Offset offset;

  /// Whether the tooltip receives pointer events (for buttons inside it).
  final bool interactive;

  /// Whether the tooltip is shown in the nearest `Overlay`.
  final bool overlay;

  static Offset? _anchor(List<ChartHit> hits) {
    if (hits.isEmpty) return null;
    // The topmost point, so the tooltip clears every series.
    ChartHit top = hits.first;
    for (final ChartHit hit in hits) {
      if (hit.position.dy < top.position.dy) top = hit;
    }
    return top.position;
  }

  @override
  Widget build(BuildContext context) {
    final ChartScope scope = ChartScope.of(context);
    final ChartController controller = scope.controller;
    return ValueListenableBuilder<ChartFocus?>(
      valueListenable: controller.focus,
      builder: (BuildContext context, ChartFocus? focus, Widget? child) {
        if (focus == null) return const SizedBox.shrink();
        List<ChartHit> hitsIn(ChartView view) {
          final List<ChartHit> hits = controller.hitsFor(
            focus,
            xScale: xScale,
            yScale: yScale,
            view: view,
          );
          return _inSight(controller, focus, view, hits) ? hits : const <ChartHit>[];
        }

        // The default content writes dates and numbers by the window as well.
        final ChartTooltipBuilder? own = builder;
        return ChartLayoutBuilder<(ChartHitSet, Object?)>(
          selector: (ChartView view) {
            final List<ChartHit> hits = hitsIn(view);
            return (ChartHitSet(hits), own == null ? _styleIn(view, hits) : null);
          },
          builder: (BuildContext context, (ChartHitSet, Object?) shown) {
            final List<ChartHit> hits = shown.$1.hits;
            if (hits.isEmpty) return const SizedBox.shrink();
            Widget content = own == null ? _content(context, hits) : own(context, hits);
            if (!interactive) content = IgnorePointer(child: content);
            if (overlay) {
              return ChartStack(
                children: <Widget>[
                  ChartPositioned.resolve(
                    position: (ChartView view) => _anchor(hitsIn(view)),
                    child: _OverlayTooltip(alignment: alignment, offset: offset, child: content),
                  ),
                ],
              );
            }
            if (interactive) {
              // A tap on the tooltip is not meant for the data behind it.
              content = Listener(
                onPointerDown: (PointerDownEvent event) => scope.hub.shieldTap(event.pointer),
                child: content,
              );
            }
            return ChartStack(
              children: <Widget>[
                ChartPositioned.resolve(
                  position: (ChartView view) => _anchor(hitsIn(view)),
                  alignment: alignment,
                  offset: offset,
                  fit: ChartPositionedFit.flip,
                  overflow: ChartOverflow.visible,
                  child: content,
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Whether the data the tooltip stands for is still in the plot. A point
  // beside it counts as long as a focus at the edge would mean it, as it does
  // the rest of a bar that the edge cuts.
  bool _inSight(ChartController controller, ChartFocus focus, ChartView view, List<ChartHit> hits) {
    if (hits.isEmpty) return true;
    final Offset at = hits.first.position;
    final Offset edge = Offset(at.dx.clamp(0, view.size.width), at.dy.clamp(0, view.size.height));
    // A crosshair reaches a point just beside the plot as well.
    if ((at - edge).distance <= 8) return true;
    final List<ChartHit> there = controller.hitsFor(
      ChartFocus(
        x: view.scales[xScale]?.toValue(edge.dx) ?? focus.x,
        y: focus.y == null ? null : view.scales[yScale]?.toValue(edge.dy),
        mode: focus.mode,
        source: focus.source,
      ),
      xScale: xScale,
      yScale: yScale,
      view: view,
    );
    return there.any(hits.first.isSamePoint);
  }

  // What the default content takes from the view apart from the hits: the
  // scales they are on, how much of the time a date has to tell and whether
  // the numbers are long. It changes far less often than the view does.
  static Object _styleIn(ChartView view, List<ChartHit> hits) {
    final List<(ChartScale, int)> scales = <(ChartScale, int)>[];
    ChartSeries? last;
    for (final ChartHit hit in hits) {
      final ChartSeries? series = hit.series;
      if (series == null || identical(series, last)) continue;
      last = series;
      for (final Object id in <Object>[series.xScale, series.yScale]) {
        final ChartScaleView? scale = view.scales[id];
        if (scale == null) continue;
        scales.add((scale.scale, _precision(scale).index * 2 + (_reach(scale) < 10000 ? 0 : 1)));
      }
    }
    return _Style(scales);
  }

  // The largest number a scale shows.
  static double _reach(ChartScaleView scale) => math.max(scale.min.abs(), scale.max.abs());

  static _DatePrecision _precision(ChartScaleView scale) {
    final double window = scale.max - scale.min;
    if (window < 10 * 60000) return _DatePrecision.seconds;
    return window < 2 * 86400000 ? _DatePrecision.minutes : _DatePrecision.days;
  }

  // Whether the values of a scale are moments, and in which time zone.
  static ({bool utc})? _clock(ChartScale scale) {
    final ChartTicks ticks = scale.effectiveTicks;
    final bool utc = (scale is TimeScale && scale.utc) || (ticks is TimeTicks && ticks.utc);
    return scale is TimeScale || ticks is TimeTicks ? (utc: utc) : null;
  }

  static ChartView? _viewOf(BuildContext context) {
    final ChartScope? scope = ChartScope.maybeOf(context);
    return scope != null && scope.channel.hasView ? scope.channel.view : null;
  }

  // The moment [value] as text: its day, and the time of day where the window
  // is short or the moment is not the start of a day. After [from] on the
  // same day the time alone is enough.
  static String _date(
    ChartScaleView scale,
    double value,
    ChartLocaleData locale, {
    required bool utc,
    double? from,
  }) {
    final DateTime t = TimeScale.dateOf(value, utc: utc);
    final _DatePrecision precision = _precision(scale);
    final bool midnight = t.hour == 0 && t.minute == 0 && t.second == 0 && t.millisecond == 0;
    final String? time = precision == _DatePrecision.days && midnight
        ? null
        : locale.date(
            t,
            precision == _DatePrecision.seconds
                ? ChartLocaleData.timeSeconds
                : ChartLocaleData.time,
          );
    if (from != null && time != null) {
      final DateTime start = TimeScale.dateOf(from, utc: utc);
      if (start.year == t.year && start.month == t.month && start.day == t.day) return time;
    }
    final String day = locale.date(t, ChartLocaleData.fullDate);
    return time == null ? day : '$day $time';
  }

  // The name of a band, or null where the scale has none for [value].
  static String? _band(ChartScale scale, double value) {
    final ChartTicks ticks = scale.effectiveTicks;
    final int band = value.round();
    final List<String>? names = ticks is BandTicks
        ? ticks.labels
        : (scale is BandScale ? scale.labels : null);
    final String? name = names != null && band >= 0 && band < names.length
        ? names[band]
        : (ticks is BandTicks ? ticks.format?.call(band.toDouble()) : null);
    return name == null || name.isEmpty ? null : name;
  }

  // What stands at [value] on [scale]: a date or a category. A plain number
  // has no name.
  static String? _nameOn(ChartScaleView? scale, double value, ChartLocaleData locale) {
    if (scale == null || !value.isFinite) return null;
    final ({bool utc})? clock = _clock(scale.scale);
    return clock != null ? _date(scale, value, locale, utc: clock.utc) : _band(scale.scale, value);
  }

  /// The date or the category [hit] stands at, as the default content writes
  /// it above the values, or null when its place is a plain number.
  ///
  /// A point on a time scale gives its day, and the time of day as well when
  /// it is not midnight or the chart shows less than two days. A point on a
  /// band scale gives the label of its band, and a cell of a heatmap the
  /// labels of its row and its column. A slice of a pie and a tile of a
  /// treemap go by a name of their own.
  static String? defaultTitle(BuildContext context, ChartHit hit) {
    final ChartView? view = _viewOf(context);
    final ChartSeries? series = hit.series;
    if (view == null || series == null) return null;
    final ChartLocaleData locale = ChartLocale.of(context);
    if (hit.bin case final ChartBin bin) return bin.interval(locale: locale);
    if (hit.valueScale != null) {
      return _nameOn(view.scales[hit.argumentScale], hit.argument, locale);
    }
    // A cell stands in a row and in a column. On a time scale the column is
    // only the week a day is in.
    final ChartScale? columns = view.scales[series.xScale]?.scale;
    final ChartScale? rows = view.scales[series.yScale]?.scale;
    final String? row = rows == null ? null : _band(rows, hit.y);
    final String? column = columns == null ? null : _band(columns, hit.x);
    final List<String> names = <String>[if (row != null && row != hit.label) row, ?column];
    return names.isEmpty ? null : names.join(' · ');
  }

  // The value of a line of the default content. It is written as the scale it
  // is read from writes its values.
  static String _value(BuildContext context, ChartHit hit, List<ChartHit> hits) {
    final ChartLocaleData locale = ChartLocale.of(context);
    final ChartShare? share = hit.share;
    if (share != null) {
      return '${locale.formatNumber(share.value)} (${locale.formatNumber(share.percent)}%)';
    }
    final ChartScaleView? scale = _viewOf(context)?.scales[hit.valueScale];
    if (scale == null || !hit.value.isFinite) {
      return locale.formatNumber(_shown(context, hit, hits));
    }
    final ({bool utc})? clock = _clock(scale.scale);
    if (clock != null) {
      final double? base = hit.base;
      final String end = _date(scale, hit.value, locale, utc: clock.utc, from: base);
      return base == null || base == 0 || !base.isFinite
          ? end
          : '${_date(scale, base, locale, utc: clock.utc)} – $end';
    }
    final bool whole = hit.value == hit.value.roundToDouble();
    return (whole ? _band(scale.scale, hit.value) : null) ??
        locale.formatNumber(_shown(context, hit, hits), among: _reach(scale));
  }

  // The number a line of the default content shows for [hit]: its value, or
  // the size of a layer that stands on others. The value of a layer is the
  // running total up to its top, which nobody put into the stack.
  static double _shown(BuildContext context, ChartHit hit, List<ChartHit> hits) {
    final double? base = hit.base;
    if (base == null || base == 0) return hit.value;
    if (!_isLayer(hit, hits) && !_isLayer(hit, _marksAt(context, hit))) return hit.value;
    final double size = hit.value - base;
    // Adding up and taking away leaves an error in the last digits, and a
    // whole number would be written with decimals because of it.
    final double whole = size.roundToDouble();
    return (size - whole).abs() <= math.max(hit.value.abs(), base.abs()) * 1e-12 ? whole : size;
  }

  // Whether [hit] is a layer of a stack: other [marks] at its place lead from
  // zero to where it starts, each from where another one ends. A bar with a
  // baseline of its own, the range of a floating bar or the band between two
  // lines starts away from zero too, but on nothing.
  static bool _isLayer(ChartHit hit, List<ChartHit> marks) {
    final List<ChartHit> others = <ChartHit>[
      for (final ChartHit mark in marks)
        if (!identical(mark.series, hit.series) &&
            mark.valueAxis == hit.valueAxis &&
            mark.argument == hit.argument &&
            mark.series?.xScale == hit.series?.xScale &&
            mark.series?.yScale == hit.series?.yScale)
          mark,
    ];
    final Set<double> ends = <double>{0};
    for (bool found = true; found && !ends.contains(hit.base);) {
      found = false;
      for (final ChartHit mark in others) {
        if (ends.contains(mark.base) && ends.add(mark.value)) found = true;
      }
    }
    return ends.contains(hit.base);
  }

  // The marks of every series at the place of [hit]. A crosshair that picks a
  // single mark lists one layer of a stack, without those below it.
  static List<ChartHit> _marksAt(BuildContext context, ChartHit hit) {
    final ChartScope? scope = ChartScope.maybeOf(context);
    if (scope == null || !scope.channel.hasView) return const <ChartHit>[];
    final ChartView view = scope.channel.view;
    if (hit.sector == null) {
      return scope.controller.hitTest(
        hit.position,
        mode: hit.valueAxis == Axis.vertical ? ChartHitMode.nearestX : ChartHitMode.nearestY,
        view: view,
      );
    }
    // The bars of a polar chart answer to the position of the pointer only.
    final List<ChartHit> marks = <ChartHit>[];
    for (final ChartSeries series in scope.controller.series) {
      series.visitMarks(view, (ChartHit mark) {
        marks.add(mark);
        return true;
      });
    }
    return marks;
  }

  Widget _content(BuildContext context, List<ChartHit> hits) {
    // The lines keep the order of the series, as a legend does, while the
    // pointer is now closer to one of them and then to another.
    final ChartController controller = ChartScope.of(context).controller;
    final Map<ChartSeries, int> order = Map<ChartSeries, int>.identity();
    for (final (int i, ChartSeries series) in controller.series.indexed) {
      order[series] = i;
    }
    int placeOf(ChartHit hit) => order[hit.series] ?? order.length;
    final List<ChartHit> lines = List<ChartHit>.of(hits);
    mergeSort<ChartHit>(
      lines,
      compare: (ChartHit a, ChartHit b) => placeOf(a).compareTo(placeOf(b)),
    );

    final String? Function(ChartHit hit)? own = title;
    if (own != null) return _box(context, lines, title: own(hits.first));
    final String? place = defaultTitle(context, hits.first);
    return _box(
      context,
      lines,
      title: place,
      placeOf: (ChartHit hit) {
        final String? other = defaultTitle(context, hit);
        return other == place ? null : other;
      },
    );
  }

  /// The default tooltip content: one line per series, below [title] if there
  /// is one.
  ///
  /// It shows the value of a hit. The value of a layer in a stack is the
  /// running total up to its top, so for a layer it shows the size,
  /// `hit.value - hit.base!`. A layer is recognized by the visible ones below
  /// it, which lead down to zero. On a time scale the value is a date, and on
  /// a band scale it is the label of the band. On a 100% stack it shows
  /// the original value followed by the layer's percentage, such as 20 (40%).
  ///
  /// A builder can put this below or above something of its own. It then
  /// gives the [title] itself, for which there is [defaultTitle].
  static Widget defaultBuilder(BuildContext context, List<ChartHit> hits, {String? title}) =>
      _box(context, hits, title: title);

  // [placeOf] tells where a hit stands when that is not where [title] says.
  static Widget _box(
    BuildContext context,
    List<ChartHit> hits, {
    String? title,
    String? Function(ChartHit hit)? placeOf,
  }) {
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
          // In a plot lower than the lines of the tooltip, the last of them
          // are cut off.
          child: SingleChildScrollView(
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (title != null && title.isNotEmpty)
                  Text(
                    title,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                for (final ChartHit hit in hits) _line(context, hit, hits, placeOf?.call(hit)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _line(BuildContext context, ChartHit hit, List<ChartHit> hits, String? place) {
    final Color? color = hit.color ?? hit.series?.color;
    // A slice of a pie has a name of its own.
    final String? name = hit.label ?? hit.series?.label;
    final String value = _value(context, hit, hits);
    // In a plot too narrow for a line, the name is shortened and the value
    // moves below it.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        if (color != null || name != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (color != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: SizedBox.square(
                    dimension: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                  ),
                ),
              if (name != null)
                Flexible(
                  child: Text(
                    '$name: ',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        Text(place == null ? value : '$value ($place)'),
      ],
    );
  }
}

// How much of a moment a date has to tell.
enum _DatePrecision { seconds, minutes, days }

// The part of the view that the default content is written by.
@immutable
class _Style {
  const _Style(this.scales);

  final List<(ChartScale, int)> scales;

  @override
  bool operator ==(Object other) => other is _Style && listEquals(other.scales, scales);

  @override
  int get hashCode => Object.hashAll(scales);
}

// Shows [child] in the nearest Overlay, positioned relative to this widget
// (which is itself placed on the data point by the chart).
class _OverlayTooltip extends StatefulWidget {
  const _OverlayTooltip({required this.alignment, required this.offset, required this.child});

  final Alignment alignment;
  final Offset offset;
  final Widget child;

  @override
  State<_OverlayTooltip> createState() => _OverlayTooltipState();
}

class _OverlayTooltipState extends State<_OverlayTooltip> {
  final OverlayPortalController _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _portal.show();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _portal,
    overlayChildBuilder: (BuildContext context, OverlayChildLayoutInfo info) {
      final Offset anchor = MatrixUtils.transformPoint(info.childPaintTransform, Offset.zero);
      return Positioned.fill(
        child: CustomSingleChildLayout(
          delegate: _TooltipLayout(
            anchor: anchor,
            alignment: widget.alignment,
            offset: widget.offset,
          ),
          child: widget.child,
        ),
      );
    },
    child: const SizedBox.shrink(),
  );
}

class _TooltipLayout extends SingleChildLayoutDelegate {
  const _TooltipLayout({required this.anchor, required this.alignment, required this.offset});

  final Offset anchor;
  final Alignment alignment;
  final Offset offset;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    Offset place(Alignment a, Offset o) => anchor - a.alongSize(childSize) + o;
    Offset position = place(alignment, offset);
    if (position.dy < 0 || position.dy + childSize.height > size.height) {
      final Offset flipped = place(
        Alignment(alignment.x, -alignment.y),
        Offset(offset.dx, -offset.dy),
      );
      if (flipped.dy >= 0 && flipped.dy + childSize.height <= size.height) position = flipped;
    }
    if (position.dx < 0 || position.dx + childSize.width > size.width) {
      final Offset flipped = place(
        Alignment(-alignment.x, alignment.y),
        Offset(-offset.dx, offset.dy),
      );
      if (flipped.dx >= 0 && flipped.dx + childSize.width <= size.width) {
        position = Offset(flipped.dx, position.dy);
      }
    }
    return Offset(
      childSize.width <= size.width
          ? position.dx.clamp(0, size.width - childSize.width)
          : position.dx,
      childSize.height <= size.height
          ? position.dy.clamp(0, size.height - childSize.height)
          : position.dy,
    );
  }

  @override
  bool shouldRelayout(_TooltipLayout oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.alignment != alignment ||
      oldDelegate.offset != offset;
}
