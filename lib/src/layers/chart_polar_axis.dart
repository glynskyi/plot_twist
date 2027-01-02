import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// The labels of one scale of a polar chart, painted in the plot.
///
/// [ChartPolarAxis.angle] writes around the circle, at the ticks of the angle
/// scale: the categories of a radar chart or the numbers of a gauge. Give
/// the chart a `margin` so they have room. [ChartPolarAxis.radius] writes
/// along a line from the centre, at the ticks of the radius scale.
///
/// ```dart
/// PolarChart(
///   margin: const EdgeInsets.all(28),
///   children: [const ChartPolarGrid(), const ChartPolarAxis.angle(), …],
/// )
/// ```
///
/// A label that would cover one already written is left out. For labels that
/// are widgets, use `ChartPolarPositioned`.
class ChartPolarAxis extends StatelessWidget {
  /// Labels around the circle, at the ticks of the angle scale.
  ///
  /// They stand outside the circle, [padding] away from it. With [inside]
  /// they stand inside it: within the inner radius of a chart that has one,
  /// so they clear the ring of a gauge, and else within the circle. A
  /// [tickLength] draws a short mark at each tick, on the same side.
  ///
  /// For longer category names, reserve space with `PolarChart.margin` and
  /// use `labelFit: const ChartLabelFit.shorten(maxLines: 2)`. The lines
  /// face the circle on either side and centre above and below it.
  const ChartPolarAxis.angle({
    super.key,
    this.format,
    this.style,
    this.padding = 6,
    this.tickLength = 0,
    this.inside = false,
    this.color,
    this.maxLabelWidth,
    this.labelFit = const ChartLabelFit.hide(),
  }) : assert(maxLabelWidth == null || maxLabelWidth > 0),
       assert(labelFit is HideLabelFit || labelFit is ShortenLabelFit),
       _around = true,
       angle = null;

  /// Labels along a line from the centre, at the ticks of the radius scale.
  ///
  /// The line runs at [angle], in radians as `Canvas.drawArc` counts them;
  /// null is the start angle of the chart. The labels stand [padding] beside
  /// it, on its clockwise side.
  const ChartPolarAxis.radius({super.key, this.format, this.style, this.padding = 4, this.angle})
    : _around = false,
      labelFit = const ChartLabelFit.hide(),
      maxLabelWidth = null,
      tickLength = 0,
      inside = false,
      color = null;

  final bool _around;

  /// Writes the text of a tick. An empty text leaves the tick without a
  /// label. Defaults to the label the scale gives the tick.
  final String Function(ChartTick tick)? format;

  /// Text style merged into the label style of the chart theme.
  final TextStyle? style;

  /// Space between a label and the circle or the line, in logical pixels.
  final double padding;

  /// Length of the mark at each tick of the angle scale; zero draws none.
  final double tickLength;

  /// Whether the labels and marks of the angle scale are inside the ring
  /// instead of outside the circle.
  final bool inside;

  /// Caps the width of an angle label in logical pixels. A long label ends
  /// in an ellipsis. Use [labelFit] to let it wrap before shortening.
  final double? maxLabelWidth;

  /// An angle axis supports [ChartLabelFit.hide] (the default) and
  /// [ChartLabelFit.shorten]. The latter fits the available space up to
  /// [maxLabelWidth], using fewer lines when two labels would overlap.
  final ChartLabelFit labelFit;

  /// Colour of the tick marks. Defaults to the axis colour of the chart
  /// theme.
  final Color? color;

  /// The angle of the line the radius labels run along.
  final double? angle;

  @override
  Widget build(BuildContext context) {
    final ChartThemeData theme = ChartTheme.of(context);
    return ChartPaint(
      clip: false,
      painter: _PolarAxisPainter(
        polar: ChartPolarScope.of(context),
        around: _around,
        format: format,
        style: theme.labelStyle.merge(style),
        padding: padding,
        tickLength: tickLength,
        inside: inside,
        color: color ?? theme.axisColor,
        angle: angle,
        labelFit: labelFit,
        maxLabelWidth: maxLabelWidth,
        textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
        textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      ),
    );
  }
}

class _PolarAxisPainter extends ChartPainter {
  const _PolarAxisPainter({
    required this.polar,
    required this.around,
    required this.format,
    required this.style,
    required this.padding,
    required this.tickLength,
    required this.inside,
    required this.color,
    required this.angle,
    required this.labelFit,
    required this.maxLabelWidth,
    required this.textDirection,
    required this.textScaler,
  });

  final ChartPolar polar;
  final bool around;
  final String Function(ChartTick tick)? format;
  final TextStyle style;
  final double padding;
  final double tickLength;
  final bool inside;
  final Color color;
  final double? angle;
  final ChartLabelFit labelFit;
  final double? maxLabelWidth;
  final TextDirection textDirection;
  final TextScaler textScaler;

  @override
  void paint(ChartPaintContext context) {
    final ChartPolarView circle = polar.resolve(context.view);
    if (!(circle.radius > 0)) return;
    final List<Rect> drawn = <Rect>[];
    final Size size = context.view.size;
    // Writes [tick] in a box whose side facing against [away] touches
    // [anchor].
    void write(ChartTick tick, Offset anchor, Offset away) {
      final String text = format == null ? tick.label : format!(tick);
      if (text.isEmpty) return;
      final ChartLabelFit fit = labelFit;
      if (fit is ShortenLabelFit || maxLabelWidth != null) {
        // Anchor the near edge of a side label at the spoke. Near the
        // vertical axis the label instead straddles the spoke.
        final double dx = away.dx.abs() < 0.25 ? 0 : away.dx.sign;
        final double dy = away.dy.abs() < 0.25 ? 0 : away.dy.sign;
        double room(double at, double extent, double side) =>
            side == 0 ? 2 * math.min(at, extent - at) : (side < 0 ? at : extent - at);
        final double width = math.min(
          maxLabelWidth ?? double.infinity,
          room(anchor.dx, size.width, dx),
        );
        final double height = room(anchor.dy, size.height, dy);
        if (width <= 0 || height <= 0) return;
        final int lines = fit is ShortenLabelFit ? fit.maxLines : 1;
        final TextPainter painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: textDirection,
          textAlign: dx == 0 ? TextAlign.center : (dx < 0 ? TextAlign.right : TextAlign.left),
          textScaler: textScaler,
          maxLines: lines,
          ellipsis: '…',
          textWidthBasis: TextWidthBasis.longestLine,
        );
        for (final int limit in [lines, if (lines > 1) 1]) {
          painter.maxLines = limit;
          painter.layout(maxWidth: width);
          if (painter.height > height) continue;
          if (fit is ShortenLabelFit && width < fit.minWidth && painter.didExceedMaxLines) break;
          final Rect rect = Rect.fromCenter(
            center: anchor + Offset(dx * painter.width / 2, dy * painter.height / 2),
            width: painter.width,
            height: painter.height,
          );
          if (drawn.any(rect.overlaps)) continue;
          drawn.add(rect);
          painter.paint(context.canvas, rect.topLeft);
          break;
        }
        painter.dispose();
        return;
      }
      final TextPainter painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final Rect rect = Rect.fromCenter(
        center: anchor + Offset(away.dx * painter.width / 2, away.dy * painter.height / 2),
        width: painter.width,
        height: painter.height,
      );
      if (!drawn.any(rect.overlaps)) {
        drawn.add(rect);
        painter.paint(context.canvas, rect.topLeft);
      }
      painter.dispose();
    }

    if (around) {
      final double side = inside ? -1 : 1;
      // Outside the circle, or inside the ring of a chart that has a hole.
      final double edge = inside && circle.innerRadius > 0 ? circle.innerRadius : circle.radius;
      final Paint mark = Paint()
        ..color = color
        ..strokeWidth = 1;
      for (final ChartTick tick in circle.angleTicks) {
        final double a = circle.angleOf(tick.value);
        final Offset out = Offset(math.cos(a), math.sin(a));
        if (tickLength > 0) {
          context.canvas.drawLine(
            circle.pointAt(a, edge),
            circle.pointAt(a, edge + side * tickLength),
            mark,
          );
        }
        write(tick, circle.pointAt(a, edge + side * (tickLength + padding)), out * side);
      }
    } else {
      final double a = angle ?? polar.startAngle;
      // Beside the line, on its clockwise side.
      final Offset beside = Offset(-math.sin(a), math.cos(a));
      for (final ChartTick tick in circle.radiusTicks) {
        final double r = circle.radiusOf(tick.value);
        if (r < -0.5 || r > circle.radius + 0.5) continue;
        write(tick, circle.pointAt(a, r) + beside * padding, beside);
      }
    }
  }

  @override
  bool shouldRepaint(_PolarAxisPainter oldDelegate) =>
      oldDelegate.polar != polar ||
      oldDelegate.around != around ||
      oldDelegate.format != format ||
      oldDelegate.style != style ||
      oldDelegate.padding != padding ||
      oldDelegate.tickLength != tickLength ||
      oldDelegate.inside != inside ||
      oldDelegate.color != color ||
      oldDelegate.angle != angle ||
      oldDelegate.labelFit != labelFit ||
      oldDelegate.maxLabelWidth != maxLabelWidth ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.textScaler != textScaler;
}
