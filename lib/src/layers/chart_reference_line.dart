import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// A line across the plot at one value of a scale: a threshold, a target, an
/// average, "now".
///
/// ```dart
/// ChartReferenceLine.y(30, dash: [6, 4], label: Text('limit'))
/// ```
///
/// It is an ordinary layer: put it in `Chart.children`, after the series to
/// draw it on top of them. It is not a series, so no legend lists it. With
/// [includeInRange], automatic ranges make room for it. To shade the interval
/// between two values, use [ChartReferenceBand].
class ChartReferenceLine extends StatelessWidget {
  /// A horizontal line at [value] on a vertical scale.
  const ChartReferenceLine.y(
    this.value, {
    super.key,
    this.scale = kChartY,
    this.color,
    this.width = 1,
    this.dash,
    this.label,
    this.labelAlignment = Alignment.topRight,
    this.labelPadding = const EdgeInsets.all(4),
    this.includeInRange = false,
  }) : direction = Axis.horizontal;

  /// A vertical line at [value] on a horizontal scale.
  const ChartReferenceLine.x(
    this.value, {
    super.key,
    this.scale = kChartX,
    this.color,
    this.width = 1,
    this.dash,
    this.label,
    this.labelAlignment = Alignment.topRight,
    this.labelPadding = const EdgeInsets.all(4),
    this.includeInRange = false,
  }) : direction = Axis.vertical;

  /// The value the line is drawn at.
  final double value;

  /// The direction the line runs in.
  final Axis direction;

  /// Id of the scale [value] is on.
  final Object scale;

  /// Line colour. Defaults to the crosshair colour of the chart theme.
  final Color? color;

  /// Line width in logical pixels.
  final double width;

  /// Dash pattern: lengths of alternating dashes and gaps. Null draws a solid
  /// line.
  final List<double>? dash;

  /// A widget shown at the line, usually a short `Text`. It gets the label
  /// style of the chart theme, follows the line without being rebuilt, moves
  /// to the other side of the line where it would leave the plot, and is
  /// hidden while the line is outside the plot.
  final Widget? label;

  /// Where the label sits. Along the line it is an alignment within the
  /// plot; across the line it is a side.
  ///
  /// For a horizontal line, `Alignment.topRight` (the default) puts the label
  /// above the right end and `Alignment.bottomLeft` below the left end. For a
  /// vertical line, `Alignment.topRight` puts it at the top, to the right of
  /// the line. A `0` across the line centres the label on it.
  final Alignment labelAlignment;

  /// Space around the label, which keeps it off the line and the plot edge.
  final EdgeInsets labelPadding;

  /// Whether automatic ranges are widened to show the line.
  final bool includeInRange;

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    final bool horizontal = direction == Axis.horizontal;
    final Widget line = ChartPaint(
      listed: false,
      painter: _ReferencePainter(
        value: value,
        direction: direction,
        scale: scale,
        color: color ?? theme.crosshairColor,
        width: width,
        dash: dash,
        includeInRange: includeInRange,
      ),
    );
    final Widget? content = label;
    if (content == null) return line;
    final Alignment at = labelAlignment;
    final Widget child = Padding(
      padding: labelPadding,
      child: DefaultTextStyle(style: theme.labelStyle, child: content),
    );
    return ChartStack(
      children: <Widget>[
        line,
        // The anchor is on the line; the alignment says which point of the
        // label sits there, which is the corner facing the line.
        if (horizontal)
          ChartPositioned(
            x: ChartAnchor.fraction((at.x + 1) / 2),
            y: ChartAnchor.value(value),
            yScale: scale,
            alignment: Alignment(at.x, -at.y),
            fit: ChartPositionedFit.flip,
            child: child,
          )
        else
          ChartPositioned(
            x: ChartAnchor.value(value),
            y: ChartAnchor.fraction((at.y + 1) / 2),
            xScale: scale,
            alignment: Alignment(-at.x, at.y),
            fit: ChartPositionedFit.flip,
            child: child,
          ),
      ],
    );
  }
}

/// A shaded interval across the plot, such as a target range or a weekend.
///
/// ```dart
/// ChartReferenceBand.y(18, 24, color: Color(0x3022C55E), label: Text('Comfort zone'))
/// ```
///
/// Put the band before the series in [Chart.children] to draw it behind
/// them. Like [ChartReferenceLine], it has no legend entry or tooltip value.
/// The ends are data coordinates, in either order. Equal ends, non-finite
/// ends and ends outside the domain of the scale hide the whole band.
class ChartReferenceBand extends StatelessWidget {
  /// Shades the plot between two values of a vertical scale.
  const ChartReferenceBand.y(
    this.from,
    this.to, {
    super.key,
    this.scale = kChartY,
    this.color,
    this.borderColor,
    this.borderWidth,
    this.dash,
    this.label,
    this.labelAlignment = Alignment.centerRight,
    this.labelPadding = const EdgeInsets.all(4),
    this.includeInRange = false,
  }) : direction = Axis.horizontal;

  /// Shades the plot between two values of a horizontal scale.
  ///
  /// For times use [ChartDateTime.chartValue]. On a [BandScale], use
  /// `i - 0.5` and `i + 0.5` to cover the whole category at index `i`.
  const ChartReferenceBand.x(
    this.from,
    this.to, {
    super.key,
    this.scale = kChartX,
    this.color,
    this.borderColor,
    this.borderWidth,
    this.dash,
    this.label,
    this.labelAlignment = Alignment.topCenter,
    this.labelPadding = const EdgeInsets.all(4),
    this.includeInRange = false,
  }) : direction = Axis.vertical;

  /// First edge, in data units.
  final double from;

  /// Second edge, in data units.
  final double to;

  /// Direction the strip runs in.
  final Axis direction;

  /// Id of the scale both edges are on.
  final Object scale;

  /// Fill colour. Defaults to the theme's crosshair colour at 12% opacity.
  final Color? color;

  /// Colour of the two edges. Setting this, [borderWidth] or a non-empty
  /// [dash] draws the edges. The default stroke uses the crosshair colour.
  final Color? borderColor;

  /// Edge width in logical pixels. Defaults to 1. Zero hides both edges.
  final double? borderWidth;

  /// Alternating dash and gap lengths in logical pixels. Defaults to solid.
  final List<double>? dash;

  /// A widget positioned in the visible part of the band. It inherits the
  /// theme's label style and follows the band without rebuilding on pan.
  final Widget? label;

  /// Alignment within the visible part, even when one edge is off screen.
  final Alignment labelAlignment;

  /// Space around [label].
  final EdgeInsets labelPadding;

  /// Whether automatic ranges should include both edges. Defaults to false.
  final bool includeInRange;

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    final bool stroke = borderColor != null || borderWidth != null || (dash?.isNotEmpty ?? false);
    final _ReferencePainter painter = _ReferencePainter(
      value: from,
      end: to,
      direction: direction,
      scale: scale,
      fill: color ?? theme.crosshairColor.withValues(alpha: 0.12),
      color: stroke ? borderColor ?? theme.crosshairColor : null,
      width: borderWidth ?? 1,
      dash: dash,
      includeInRange: includeInRange,
    );
    final Widget band = ChartPaint(listed: false, painter: painter);
    final Widget? content = label;
    if (content == null) return band;
    return ChartStack(
      children: <Widget>[
        band,
        ChartPositioned.resolve(
          position: (ChartView view) {
            final Rect? rect = painter.bandRect(view);
            return rect == null ? null : labelAlignment.withinRect(rect);
          },
          alignment: labelAlignment,
          fit: ChartPositionedFit.clamp,
          child: Padding(
            padding: labelPadding,
            child: DefaultTextStyle(style: theme.labelStyle, child: content),
          ),
        ),
      ],
    );
  }
}

// Lines and bands are unlisted series so they can contribute to automatic
// ranges without using a palette colour or a place in the legend.
class _ReferencePainter extends ChartSeriesPainter {
  const _ReferencePainter({
    required this.value,
    this.end,
    this.fill,
    required this.direction,
    required Object scale,
    required this.color,
    required this.width,
    required this.dash,
    required this.includeInRange,
  }) : super(
         xScale: direction == Axis.vertical ? scale : kChartX,
         yScale: direction == Axis.horizontal ? scale : kChartY,
       );

  final double value;
  final double? end;
  final Color? fill;
  final Axis direction;
  final Color? color;
  final double width;
  final List<double>? dash;
  final bool includeInRange;

  bool get _horizontal => direction == Axis.horizontal;
  Object get _scale => _horizontal ? yScale : xScale;

  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) {
    final double other = end ?? value;
    if (!includeInRange || !value.isFinite || !other.isFinite || end == value) return null;
    // A window on this dimension is what the scale can show at all.
    final ChartRange? window = _horizontal ? yWindow : xWindow;
    if (window != null && (!window.contains(value) || !window.contains(other))) return null;
    final ChartRange range = ChartRange.of(value, other);
    return _horizontal ? ChartDataBounds(y: range) : ChartDataBounds(x: range);
  }

  // Clip before passing coordinates to the canvas. A band can be much wider
  // than the screen when zoomed in. The label uses the same visible interval.
  Rect? bandRect(ChartView view) {
    final ChartScaleView? along = view.scales[_scale];
    if (along == null || !value.isFinite || !end!.isFinite) return null;
    final double a = along.toPixel(value);
    final double b = along.toPixel(end!);
    if (!a.isFinite || !b.isFinite) return null;
    final Rect full = _horizontal
        ? Rect.fromPoints(Offset(0, a), Offset(view.size.width, b))
        : Rect.fromPoints(Offset(a, 0), Offset(b, view.size.height));
    final Rect visible = full.intersect(view.plotRect);
    return visible.isEmpty ? null : visible;
  }

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    final ChartScaleView? along = view.scales[_scale];
    if (along == null) return;
    if (end != null) {
      final Rect? rect = bandRect(view);
      if (rect == null) return;
      context.canvas.drawRect(rect, Paint()..color = fill!);
      if (width <= 0 || !width.isFinite) return;
    }
    final Color? stroke = color;
    if (stroke == null) return;
    final Paint paint = Paint()
      ..color = stroke
      ..strokeWidth = width;
    final List<double> pattern = dash ?? const <double>[];
    // Dashes are anchored to the other scale, so they move with the data.
    final ChartScaleView? across = view.scales[_horizontal ? kChartX : kChartY];
    final double phase = pattern.isEmpty || across == null ? 0 : -across.scaledToPixel(0);
    // Draw only the real edges. Clipping a band must not create a new rule
    // at the side of the plot.
    void rule(double at) {
      final double pixel = along.toPixel(at);
      if (!pixel.isFinite || pixel < -width || pixel > along.extent + width) return;
      ChartPainter.drawDashedLine(
        context.canvas,
        _horizontal ? Offset(0, pixel) : Offset(pixel, 0),
        _horizontal ? Offset(view.size.width, pixel) : Offset(pixel, view.size.height),
        paint,
        pattern,
        phase: phase,
      );
    }

    rule(value);
    if (end != null) rule(end!);
  }

  @override
  bool shouldRepaint(_ReferencePainter oldDelegate) =>
      shouldRescale(oldDelegate) ||
      oldDelegate.fill != fill ||
      oldDelegate.color != color ||
      oldDelegate.width != width ||
      !listEquals(oldDelegate.dash, dash);

  @override
  bool shouldRescale(_ReferencePainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.end != end ||
      oldDelegate._scale != _scale ||
      oldDelegate.direction != direction ||
      oldDelegate.includeInRange != includeInRange;
}
