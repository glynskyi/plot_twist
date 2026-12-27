import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Where a [ChartDataLabels] layer puts the label of a data point.
enum ChartDataLabelPosition {
  /// Beyond the end of the mark: above a point, a candle or a bar that
  /// points up, below a bar that points down, beside the end of a bar that
  /// lies. Where the plot leaves no room there, the label moves inside the
  /// end of the bar, or below the point.
  ///
  /// In a polar chart, beyond the mark is away from the centre: outside the
  /// rim of a slice, and further out than a corner of a radar chart.
  outside,

  /// Inside a bar, at its end, or inside a slice, at its rim. A bar or slice
  /// too small for its label has none. On a point this is the same as
  /// [center].
  inside,

  /// Inside a bar, at its base: the end it grows from. For a bar that runs
  /// from a start to an end, as the bars of a timeline do, that is its start,
  /// where its name is read first. A bar too small for its label has none.
  ///
  /// The label keeps to the part of the bar that is on the plot: when the
  /// base is panned out of view, the label stays at the edge of the plot for
  /// as long as what is left of the bar has room for it.
  ///
  /// On a slice or a point this is the same as [center].
  insideBase,

  /// In the middle of a bar or a slice, which suits the layers of a stack,
  /// or centred on a point. A bar or slice too small for its label has none.
  center,
}

/// What a [ChartDataLabels] layer does with a label that is longer than the
/// bar it is written in.
enum ChartLabelOverflow {
  /// The bar has no label.
  hide,

  /// The label is cut short and ends in an ellipsis (…).
  ellipsis,
}

/// The line that joins a label beside a circle to its slice: a leader line.
///
/// Give one to `ChartDataLabels.leader`. The line leaves the rim in the
/// middle of the slice, [length] logical pixels straight out, and then runs
/// level for [run] logical pixels to the label.
@immutable
class ChartLabelLeader {
  /// Creates a leader line.
  const ChartLabelLeader({this.length = 12, this.run = 8, this.width = 1, this.color})
    : assert(length >= 0 && run >= 0 && width >= 0, 'Lengths and the width are not negative');

  /// How far the line leaves the rim, in logical pixels.
  final double length;

  /// Length of the level part that ends at the label, in logical pixels.
  final double run;

  /// Width of the line in logical pixels; zero draws none.
  final double width;

  /// Colour of the line. Defaults to the colour of the slice.
  final Color? color;

  @override
  bool operator ==(Object other) =>
      other is ChartLabelLeader &&
      other.length == length &&
      other.run == run &&
      other.width == width &&
      other.color == color;

  @override
  int get hashCode => Object.hash(length, run, width, color);
}

/// Writes the value of every visible data point next to it.
///
/// ```dart
/// Chart(children: [BarSeries(data: sales), const ChartDataLabels()])
/// ```
///
/// It is an ordinary layer: put it after the series it labels. It asks each
/// series for the data points it shows, so it works with bars in both
/// directions, lines, scatter plots, candlesticks, the slices of a pie, the
/// bars of a gauge, the corners of a radar chart and any series that
/// implements `ChartSeriesPainter.visitMarks`.
///
/// The labels are painted, not built as widgets, and their text is laid out
/// once and kept, so they follow a pan or an animation cheaply. Labels are
/// for a number of points that can be read: with more than [maxLabels] in
/// view, none is drawn.
///
/// With a [leader], the labels of a pie stand beside the circle, each joined
/// to its slice by a line:
///
/// ```dart
/// PolarChart(
///   margin: const EdgeInsets.symmetric(horizontal: 72, vertical: 24),
///   children: [
///     PieSeries(data: spending, labels: names),
///     ChartDataLabels(
///       leader: const ChartLabelLeader(),
///       format: (ChartHit mark) => '${mark.label}\n${mark.value.round()}',
///     ),
///   ],
/// )
/// ```
class ChartDataLabels extends StatefulWidget {
  /// Creates a layer of data labels.
  const ChartDataLabels({
    super.key,
    this.series,
    this.format,
    this.position = ChartDataLabelPosition.outside,
    this.leader,
    this.style,
    this.padding = 4,
    this.overflow = ChartLabelOverflow.hide,
    this.hideOverlapping = true,
    this.maxLabels = 250,
  });

  /// The `id` of the only series to label. Null labels every series the
  /// controller lists.
  final Object? series;

  /// Writes the text for a data point. Null or an empty text gives it no
  /// label. Defaults to the value, formatted as a tick is and written as the
  /// `ChartLocale` of the app says. A text may have
  /// more than one line.
  ///
  /// For one layer of a stack, `mark.value - mark.base!` is its own size.
  /// A 100% stack shows the layer's percentage by default. Its original
  /// value is available as `mark.share!.value`.
  final String? Function(ChartHit mark)? format;

  /// Where the labels sit.
  final ChartDataLabelPosition position;

  /// Joins the labels outside a pie to their slices, and lines them up
  /// beside the circle; null, the default, writes each label at its slice.
  ///
  /// It applies to marks on a circle that cover an area (the slices of a
  /// pie, and the bars of a gauge or a rose chart) when [position] is
  /// [ChartDataLabelPosition.outside]. The labels stand left and right of
  /// the circle at the height of their slices, and move apart where they
  /// would cover each other. Where one side has more labels than room, the
  /// narrowest slices have none. Give the chart a `margin` wide enough for
  /// the texts: a label that does not fit beside the circle is written as it
  /// is without a leader.
  final ChartLabelLeader? leader;

  /// Text style merged into the label style of the chart theme. Without a
  /// colour of its own, a label inside a bar is white or dark, whichever
  /// reads better on the colour of its series.
  final TextStyle? style;

  /// Space between a label and the end of its mark, in logical pixels.
  final double padding;

  /// What happens to a label inside a bar that is longer than the bar has
  /// room for. The default leaves it out.
  ///
  /// With [ChartLabelOverflow.ellipsis] the label is cut to the room and
  /// ends in an ellipsis, which keeps the names on the bars of a timeline.
  /// The room is the length of a bar that lies, less the [padding] at both
  /// ends, or the width of a bar that stands. A bar with room for less than
  /// 16 logical pixels of text still has no label, and of a text of several
  /// lines the lines after the one that is cut are left out. It applies to
  /// the positions inside a bar; labels outside bars and the labels of a
  /// polar chart are written whole or not at all.
  final ChartLabelOverflow overflow;

  /// Whether a label that would cover one already drawn is left out.
  final bool hideOverlapping;

  /// The largest number of visible data points that still get labels. With
  /// more of them in view, the layer draws nothing.
  final int maxLabels;

  @override
  State<ChartDataLabels> createState() => _ChartDataLabelsState();
}

class _ChartDataLabelsState extends State<ChartDataLabels> {
  final _LabelCache _cache = _LabelCache();

  @override
  void dispose() {
    _cache.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ChartController controller = ChartScope.of(context).controller;
    final TextStyle style = ChartTheme.of(context).labelStyle.merge(widget.style);
    _cache.configure(
      style,
      Directionality.maybeOf(context) ?? TextDirection.ltr,
      MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
    );
    return ChartPaint(
      // A label may reach over the edge of the plot beside its point.
      clip: false,
      painter: _DataLabelsPainter(
        controller: controller,
        polar: ChartPolarScope.maybeOf(context),
        cache: _cache,
        series: widget.series,
        format: widget.format,
        position: widget.position,
        leader: widget.leader,
        padding: widget.padding,
        overflow: widget.overflow,
        hideOverlapping: widget.hideOverlapping,
        maxLabels: widget.maxLabels,
        style: style,
        contrast: widget.style?.color == null,
        locale: ChartLocale.of(context),
      ),
    );
  }
}

// Laid-out texts by their string, colour and alignment, so a label that
// stays in view is laid out once.
class _LabelCache {
  static const int _capacity = 2000;

  final Map<(String, int, TextAlign), TextPainter> _painters =
      <(String, int, TextAlign), TextPainter>{};

  // Texts that were cut to a width, by their string, colour and that width.
  final Map<(String, int, double), TextPainter> _cut = <(String, int, double), TextPainter>{};
  TextStyle? _style;
  TextDirection _direction = TextDirection.ltr;
  TextScaler _scaler = TextScaler.noScaling;

  void configure(TextStyle style, TextDirection direction, TextScaler scaler) {
    if (style == _style && direction == _direction && scaler == _scaler) return;
    clear();
    _style = style;
    _direction = direction;
    _scaler = scaler;
  }

  // [align] matters to a text of several lines only.
  TextPainter painterFor(String text, Color color, [TextAlign align = TextAlign.left]) {
    final (String, int, TextAlign) key = (text, color.toARGB32(), align);
    final TextPainter? known = _painters[key];
    if (known != null) return known;
    if (_painters.length >= _capacity) clear();
    return _painters[key] = TextPainter(
      text: TextSpan(
        text: text,
        style: _style?.copyWith(color: color),
      ),
      textAlign: align,
      textDirection: _direction,
      textScaler: _scaler,
    )..layout();
  }

  // The sign a text that was cut ends in.
  static const String _ellipsis = '\u2026';

  // [text] cut to [width] logical pixels, ending in an ellipsis. The painter
  // is as wide as what is left of the text. Null when nothing is left of it
  // but the ellipsis.
  TextPainter? cutPainterFor(String text, Color color, double width) {
    // Whole pixels, so that a bar that grows a little does not lay its text
    // out again.
    final double room = width.floorToDouble();
    final (String, int, double) key = (text, color.toARGB32(), room);
    TextPainter? painter = _cut[key];
    if (painter == null) {
      if (_cut.length >= _capacity) _clearCut();
      painter = _cut[key] = TextPainter(
        text: TextSpan(
          text: text,
          style: _style?.copyWith(color: color),
        ),
        textDirection: _direction,
        textScaler: _scaler,
        ellipsis: _ellipsis,
        textWidthBasis: TextWidthBasis.longestLine,
      )..layout(maxWidth: room);
    }
    return painter.width > painterFor(_ellipsis, color).width + 0.5 ? painter : null;
  }

  void _clearCut() {
    for (final TextPainter painter in _cut.values) {
      painter.dispose();
    }
    _cut.clear();
  }

  void clear() {
    for (final TextPainter painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
    _clearCut();
  }
}

class _DataLabelsPainter extends ChartPainter {
  _DataLabelsPainter({
    required this.controller,
    required this.polar,
    required this.cache,
    required this.series,
    required this.format,
    required this.position,
    required this.leader,
    required this.padding,
    required this.overflow,
    required this.hideOverlapping,
    required this.maxLabels,
    required this.style,
    required this.contrast,
    required this.locale,
  }) : super(repaint: controller.seriesRepaint);

  static const Color _light = Color(0xFFFFFFFF);
  static const Color _dark = Color(0xFF1F1F1F);

  // A bar with less room than this for its text has no label, cut or not.
  static const double _leastRoom = 16;

  final ChartController controller;

  // The frame of the polar chart the layer is in, if it is in one.
  final ChartPolar? polar;
  final _LabelCache cache;
  final Object? series;
  final String? Function(ChartHit mark)? format;
  final ChartDataLabelPosition position;
  final ChartLabelLeader? leader;
  final double padding;
  final ChartLabelOverflow overflow;
  final bool hideOverlapping;
  final int maxLabels;
  final TextStyle style;

  // Writes a value where there is no format.
  final ChartLocaleData locale;

  // Whether a label inside a bar picks its colour by the colour of the bar.
  final bool contrast;

  // The value of [mark], written as the axis it is read from writes numbers.
  String _number(ChartHit mark, ChartView view) {
    final ChartShare? share = mark.share;
    if (share != null) return share.percent == 0 ? '' : '${locale.formatNumber(share.percent)}%';
    final ChartScaleView? scale = view.scales[mark.valueScale];
    return locale.formatNumber(
      mark.value,
      among: scale == null ? null : math.max(scale.min.abs(), scale.max.abs()),
    );
  }

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    final List<ChartHit> marks = <ChartHit>[];
    for (final ChartSeries s in controller.series) {
      if (series != null && s.id != series) continue;
      bool tooMany = false;
      s.visitMarks(view, (ChartHit mark) {
        marks.add(mark);
        return !(tooMany = marks.length > maxLabels);
      });
      // More points than can be read: no labels rather than some of them.
      if (tooMany) return;
    }
    final Rect plot = Offset.zero & view.size;
    final Offset? centre = polar?.resolve(view).center;
    final Color outsideColor = style.color ?? _dark;
    final List<Rect> drawn = <Rect>[];
    final List<(ChartHit, String)> labels = <(ChartHit, String)>[];
    for (final ChartHit mark in marks) {
      final String? text = format == null ? _number(mark, view) : format!(mark);
      if (text != null && text.isNotEmpty) labels.add((mark, text));
    }
    // The labels beside the circle come first: they are placed together, and
    // the others then keep clear of them.
    final ChartLabelLeader? leader = position == ChartDataLabelPosition.outside
        ? this.leader
        : null;
    if (leader != null) {
      final List<(ChartHit, String)> beside = <(ChartHit, String)>[
        for (final (ChartHit, String) label in labels)
          if (label.$1.sector != null) label,
      ];
      final Set<ChartHit> done = _paintBeside(context, beside, leader, plot, outsideColor, drawn);
      labels.removeWhere(((ChartHit, String) label) => done.contains(label.$1));
    }
    for (final (ChartHit mark, String text) in labels) {
      // Measured in the colour of a label outside a bar; one inside may need
      // the other colour, which is the same size.
      final Size size = cache.painterFor(text, outsideColor).size;
      final ChartSector? sector = mark.sector;
      (Rect, bool)? placed = sector != null
          ? _placeOnSector(sector, size, plot)
          : centre != null
          ? _placeAround(mark.position, centre, size, plot)
          : _place(mark, size, plot);
      // A label too long for its bar is cut to the room the bar has.
      TextPainter? cut;
      if (placed == null && sector == null && centre == null) {
        cut = _cut(mark, text, size, plot, outsideColor);
        if (cut != null) placed = _place(mark, cut.size, plot);
      }
      if (placed == null) continue;
      final (Rect rect, bool inside) = placed;
      if (hideOverlapping && drawn.any(rect.overlaps)) continue;
      drawn.add(rect);
      if (cut != null) {
        cut.paint(context.canvas, rect.topLeft);
        continue;
      }
      final Color color = inside && contrast
          ? _colorOn(mark.color ?? mark.series?.color)
          : outsideColor;
      cache.painterFor(text, color).paint(context.canvas, rect.topLeft);
    }
  }

  // [text], which is [size] when it is whole, cut to the room the bar of
  // [mark] has for it. Null when the label is not one to cut: it is not
  // inside a bar, it is short enough, or the bar has too little room.
  TextPainter? _cut(ChartHit mark, String text, Size size, Rect plot, Color outsideColor) {
    final Rect? whole = mark.rect;
    if (overflow != ChartLabelOverflow.ellipsis || whole == null) return null;
    if (position == ChartDataLabelPosition.outside) return null;
    final bool lying = mark.valueAxis == Axis.horizontal;
    final Rect bar = position == ChartDataLabelPosition.insideBase
        ? _onPlot(whole, plot, lying)
        : whole;
    final double room = lying ? bar.width - padding * 2 : bar.width;
    if (room < _leastRoom || size.width <= room) return null;
    final Color color = contrast ? _colorOn(mark.color ?? mark.series?.color) : outsideColor;
    return cache.cutPainterFor(text, color, room);
  }

  // The least distance between two labels on one side of a circle.
  static const double _between = 2;

  // Writes [labels] beside their circle, left and right of it, and joins
  // each to its sector with [leader]. Returns the marks it dealt with: the
  // ones it wrote a label for and the ones a crowded side has no room for.
  // The caller places the others, whose text is too wide for the room
  // beside the circle, as if there were no leader.
  Set<ChartHit> _paintBeside(
    ChartPaintContext context,
    List<(ChartHit, String)> labels,
    ChartLabelLeader leader,
    Rect plot,
    Color color,
    List<Rect> drawn,
  ) {
    final List<_Beside> left = <_Beside>[];
    final List<_Beside> right = <_Beside>[];
    for (final (ChartHit mark, String text) in labels) {
      final ChartSector sector = mark.sector!;
      final double angle = sector.middleAngle;
      // A slice that points straight up or down reads as one on the right.
      final bool onRight = math.cos(angle) >= -1e-9;
      final TextPainter painter = cache.painterFor(
        text,
        color,
        text.contains('\n') && !onRight ? TextAlign.right : TextAlign.left,
      );
      (onRight ? right : left).add(
        _Beside(
          mark: mark,
          painter: painter,
          onRight: onRight,
          // The line bends on this circle, at the height of the label.
          bend: sector.outerRadius + leader.length,
          wanted: sector.pointAt(angle, sector.outerRadius + leader.length).dy,
        ),
      );
    }
    final Set<ChartHit> done = <ChartHit>{for (final (ChartHit, String) label in labels) label.$1};
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = leader.width;
    for (final List<_Beside> side in <List<_Beside>>[left, right]) {
      _spread(side, plot);
      for (final _Beside label in side) {
        final ChartSector sector = label.mark.sector!;
        final Size size = label.painter.size;
        final double dy = label.centre - sector.center.dy;
        final double reach = math.sqrt(math.max(0, label.bend * label.bend - dy * dy));
        final double way = label.onRight ? 1 : -1;
        final Offset bend = Offset(sector.center.dx + way * reach, label.centre);
        final Offset end = bend + Offset(way * leader.run, 0);
        final double near = end.dx + way * padding;
        final Rect rect = Rect.fromLTWH(
          label.onRight ? near : near - size.width,
          label.centre - size.height / 2,
          size.width,
          size.height,
        );
        if (rect.left < plot.left || rect.right > plot.right) {
          done.remove(label.mark);
          continue;
        }
        drawn.add(rect);
        if (leader.width > 0) {
          final double angle = sector.middleAngle;
          final Offset rim = sector.pointAt(angle, sector.outerRadius);
          final Offset out = sector.pointAt(angle, label.bend);
          final Path path = Path()..moveTo(rim.dx, rim.dy);
          // A label that was moved has its bend away from the middle of its
          // slice: the line first leaves the rim straight, then turns.
          if ((out - bend).distance > 0.5) path.lineTo(out.dx, out.dy);
          path
            ..lineTo(bend.dx, bend.dy)
            ..lineTo(end.dx, end.dy);
          line.color = leader.color ?? label.mark.color ?? label.mark.series?.color ?? color;
          context.canvas.drawPath(path, line);
        }
        label.painter.paint(context.canvas, rect.topLeft);
      }
    }
    return done;
  }

  // Gives the labels of one side their heights: each at the height it wants
  // where there is room, moved down or up where there is not. While they do
  // not all fit between the top and the bottom of [plot], the label of the
  // narrowest sector is left out.
  static void _spread(List<_Beside> side, Rect plot) {
    side.sort((_Beside a, _Beside b) => a.wanted.compareTo(b.wanted));
    while (side.isNotEmpty) {
      double next = plot.top;
      for (final _Beside label in side) {
        final double height = label.painter.height;
        label.centre = math.max(label.wanted, next + height / 2);
        next = label.centre + height / 2 + _between;
      }
      double limit = plot.bottom;
      for (final _Beside label in side.reversed) {
        final double height = label.painter.height;
        label.centre = math.min(label.centre, limit - height / 2);
        limit = label.centre - height / 2 - _between;
      }
      final _Beside first = side.first;
      if (first.centre - first.painter.height / 2 >= plot.top - 0.01) return;
      _Beside narrowest = side.first;
      for (final _Beside label in side) {
        if (label.mark.sector!.sweepAngle.abs() < narrowest.mark.sector!.sweepAngle.abs()) {
          narrowest = label;
        }
      }
      side.remove(narrowest);
    }
  }

  // The part of [bar] that is on the plot along the direction of its value.
  // A bar that is not on the plot at all gives a rectangle without a size.
  static Rect _onPlot(Rect bar, Rect plot, bool lying) => lying
      ? Rect.fromLTRB(
          math.max(bar.left, plot.left),
          bar.top,
          math.min(bar.right, plot.right),
          bar.bottom,
        )
      : Rect.fromLTRB(
          bar.left,
          math.max(bar.top, plot.top),
          bar.right,
          math.min(bar.bottom, plot.bottom),
        );

  // Whether all of [rect] is on the plot.
  static bool _within(Rect rect, Rect plot) =>
      rect.left >= plot.left &&
      rect.right <= plot.right &&
      rect.top >= plot.top &&
      rect.bottom <= plot.bottom;

  // A label of [size] whose side facing against [away] touches [anchor].
  static Rect _touching(Offset anchor, Offset away, Size size) => Rect.fromCenter(
    center: anchor + Offset(away.dx * size.width / 2, away.dy * size.height / 2),
    width: size.width,
    height: size.height,
  );

  // Where a label of [size] goes on a slice or a bar around a circle, and
  // whether that is inside it.
  (Rect, bool)? _placeOnSector(ChartSector sector, Size size, Rect plot) {
    final double angle = sector.middleAngle;
    final Offset out = Offset(math.cos(angle), math.sin(angle));
    bool fits(Rect rect) =>
        sector.contains(rect.topLeft) &&
        sector.contains(rect.topRight) &&
        sector.contains(rect.bottomLeft) &&
        sector.contains(rect.bottomRight);
    final Rect beyond = _touching(sector.pointAt(angle, sector.outerRadius + padding), out, size);
    final Rect within = _touching(sector.pointAt(angle, sector.outerRadius - padding), -out, size);
    final Rect centred = Rect.fromCenter(
      center: sector.middle,
      width: size.width,
      height: size.height,
    );
    return switch (position) {
      ChartDataLabelPosition.outside =>
        _within(beyond, plot) ? (beyond, false) : (fits(within) ? (within, true) : null),
      ChartDataLabelPosition.inside => fits(within) ? (within, true) : null,
      ChartDataLabelPosition.insideBase ||
      ChartDataLabelPosition.center => fits(centred) ? (centred, true) : null,
    };
  }

  // Where a label of [size] goes for a point of a polar chart: beyond it is
  // away from [centre].
  (Rect, bool)? _placeAround(Offset point, Offset centre, Size size, Rect plot) {
    final Offset d = point - centre;
    final Offset out = d.distance > 0 ? d / d.distance : const Offset(0, -1);
    final Rect beyond = _touching(point + out * padding, out, size);
    final Rect result = switch (position) {
      ChartDataLabelPosition.outside =>
        _within(beyond, plot) ? beyond : _touching(point - out * padding, -out, size),
      ChartDataLabelPosition.inside ||
      ChartDataLabelPosition.insideBase ||
      ChartDataLabelPosition.center => Rect.fromCenter(
        center: point,
        width: size.width,
        height: size.height,
      ),
    };
    return _within(result, plot) ? (result, false) : null;
  }

  // White on a dark bar, dark on a light one.
  static Color _colorOn(Color? bar) =>
      bar == null || bar.computeLuminance() > 0.45 ? _dark : _light;

  // Where a label of [size] goes for [mark], and whether that is inside its
  // bar. Null when there is no place for it.
  (Rect, bool)? _place(ChartHit mark, Size size, Rect plot) {
    final Rect? bar = mark.rect;
    final bool lying = mark.valueAxis == Axis.horizontal;
    // The direction the value points in, from the base of the mark.
    final Offset tip = mark.position;
    final Offset towards = bar == null
        ? const Offset(0, -1)
        : lying
        ? Offset(tip.dx >= bar.center.dx ? 1 : -1, 0)
        : Offset(0, tip.dy <= bar.center.dy ? -1 : 1);
    // The end of the mark the value is at.
    final Offset end = bar == null
        ? tip
        : lying
        ? Offset(towards.dx > 0 ? bar.right : bar.left, bar.center.dy)
        : Offset(bar.center.dx, towards.dy < 0 ? bar.top : bar.bottom);
    // Half the label along the direction of the value, plus the gap.
    final double reach = (lying ? size.width : size.height) / 2 + padding;
    Rect at(Offset centre) =>
        Rect.fromCenter(center: centre, width: size.width, height: size.height);

    // The end it grows from, or where that end comes into the plot.
    final Rect? seen = bar == null ? null : _onPlot(bar, plot, lying);
    final Offset start = seen == null
        ? tip
        : lying
        ? Offset(towards.dx > 0 ? seen.left : seen.right, seen.center.dy)
        : Offset(seen.center.dx, towards.dy < 0 ? seen.bottom : seen.top);

    final Rect beyond = at(end + towards * reach);
    final Rect within = at(end - towards * reach);
    final Rect atBase = at(start + towards * reach);
    // A label inside a bar must fit in it, with the gap at both ends.
    final bool fits =
        bar != null &&
        (lying
            ? size.height <= bar.height && size.width + padding * 2 <= bar.width
            : size.width <= bar.width && size.height + padding * 2 <= bar.height);
    final bool fitsSeen =
        seen != null &&
        (lying
            ? size.height <= seen.height && size.width + padding * 2 <= seen.width
            : size.width <= seen.width && size.height + padding * 2 <= seen.height);
    final bool centred = bar != null && size.width <= bar.width && size.height <= bar.height;

    final (Rect, bool)? result = switch (position) {
      ChartDataLabelPosition.outside =>
        _inPlot(beyond, plot, lying)
            ? (beyond, false)
            // No room beyond the end: inside the bar, or on the other side
            // of the point.
            : (bar == null ? (within, false) : (fits ? (within, true) : null)),
      ChartDataLabelPosition.inside =>
        bar == null ? (at(tip), false) : (fits ? (within, true) : null),
      ChartDataLabelPosition.insideBase =>
        bar == null ? (at(tip), false) : (fitsSeen ? (atBase, true) : null),
      ChartDataLabelPosition.center =>
        bar == null ? (at(tip), false) : (centred ? (at(bar.center), true) : null),
    };
    if (result == null || !_inPlot(result.$1, plot, lying)) return null;
    return result;
  }

  // Whether a label at [rect] is on the plot: all of it along the direction
  // of the values, and its middle along the other one.
  static bool _inPlot(Rect rect, Rect plot, bool lying) => lying
      ? rect.left >= plot.left &&
            rect.right <= plot.right &&
            rect.center.dy >= plot.top &&
            rect.center.dy <= plot.bottom
      : rect.top >= plot.top &&
            rect.bottom <= plot.bottom &&
            rect.center.dx >= plot.left &&
            rect.center.dx <= plot.right;

  @override
  bool shouldRepaint(_DataLabelsPainter oldDelegate) =>
      !identical(oldDelegate.controller, controller) ||
      oldDelegate.polar != polar ||
      oldDelegate.series != series ||
      oldDelegate.format != format ||
      oldDelegate.position != position ||
      oldDelegate.leader != leader ||
      oldDelegate.padding != padding ||
      oldDelegate.overflow != overflow ||
      oldDelegate.hideOverlapping != hideOverlapping ||
      oldDelegate.maxLabels != maxLabels ||
      oldDelegate.style != style ||
      oldDelegate.contrast != contrast ||
      oldDelegate.locale != locale;
}

// A label beside a circle while it is being placed.
class _Beside {
  _Beside({
    required this.mark,
    required this.painter,
    required this.onRight,
    required this.bend,
    required this.wanted,
  });

  final ChartHit mark;
  final TextPainter painter;
  final bool onRight;

  // The radius of the circle the leader bends on.
  final double bend;

  // The height the label has when nothing is in its way.
  final double wanted;

  // The height it gets: the middle of the label.
  double centre = 0;
}
