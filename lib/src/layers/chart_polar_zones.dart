import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// A part of the angle scale and its colour: one zone of a gauge.
@immutable
class ChartPolarZone {
  /// A zone between the values [from] and [to] of the angle scale.
  const ChartPolarZone(this.from, this.to, this.color);

  /// The value of the angle scale the zone starts at.
  final double from;

  /// The value of the angle scale the zone ends at.
  final double to;

  /// The colour of the zone.
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is ChartPolarZone && other.from == from && other.to == to && other.color == color;

  @override
  int get hashCode => Object.hash(from, to, color);

  @override
  String toString() => 'ChartPolarZone($from..$to, $color)';
}

/// Coloured arcs along the angle scale of a polar chart: the green, amber
/// and red of a gauge.
///
/// ```dart
/// PolarChart(
///   angle: const LinearScale(range: FixedRange(0, 100)),
///   startAngle: 0.75 * math.pi,
///   sweepAngle: 1.5 * math.pi,
///   innerRadius: 0.85,
///   children: [
///     const ChartPolarZones(
///       zones: [
///         ChartPolarZone(0, 60, Color(0xFF59A14F)),
///         ChartPolarZone(60, 85, Color(0xFFEDC948)),
///         ChartPolarZone(85, 100, Color(0xFFE15759)),
///       ],
///     ),
///     ChartNeedle(value: load),
///   ],
/// )
/// ```
///
/// An ordinary layer, drawn in the order of the children: put it before a
/// needle or a bar that goes over it. It is not a series, so a legend does
/// not list it and it does not widen a range. What lies beyond the angle
/// scale is cut off at its ends.
///
/// The arcs fill the ring of the chart, from its inner radius to the circle.
/// [inner] and [outer] put them elsewhere: with `inner: 0.94` they are a
/// narrow band along the circle.
class ChartPolarZones extends StatelessWidget {
  /// Creates a layer of zones.
  const ChartPolarZones({
    super.key,
    required this.zones,
    this.inner,
    this.outer = 1,
    this.gap = 0,
    this.cornerRadius = 0,
  }) : assert(inner == null || inner >= 0, 'inner is a fraction of the outer radius'),
       assert(outer >= 0, 'outer is a fraction of the outer radius');

  /// The zones, drawn in this order.
  final List<ChartPolarZone> zones;

  /// Where the arcs start, as a fraction of the outer radius of the chart.
  /// Null is the inner radius of the chart.
  final double? inner;

  /// Where the arcs end, as a fraction of the outer radius of the chart.
  final double outer;

  /// Space between two zones that touch, in logical pixels.
  final double gap;

  /// Radius of the corners of each arc, in logical pixels.
  final double cornerRadius;

  @override
  Widget build(BuildContext context) {
    return ChartPaint(
      clip: false,
      painter: _PolarZonesPainter(
        polar: ChartPolarScope.of(context),
        zones: zones,
        inner: inner,
        outer: outer,
        gap: gap,
        cornerRadius: cornerRadius,
      ),
    );
  }
}

class _PolarZonesPainter extends ChartPainter {
  const _PolarZonesPainter({
    required this.polar,
    required this.zones,
    required this.inner,
    required this.outer,
    required this.gap,
    required this.cornerRadius,
  });

  final ChartPolar polar;
  final List<ChartPolarZone> zones;
  final double? inner;
  final double outer;
  final double gap;
  final double cornerRadius;

  @override
  void paint(ChartPaintContext context) {
    final ChartPolarView circle = polar.resolve(context.view);
    if (!(circle.radius > 0) || circle.angleScale == null) return;
    final double r0 = circle.radius * (inner ?? polar.innerRadius);
    final double r1 = circle.radius * outer;
    if (!(r1 > r0)) return;
    final Paint paint = Paint()..style = PaintingStyle.fill;
    for (final ChartPolarZone zone in zones) {
      if (!zone.from.isFinite || !zone.to.isFinite) continue;
      final double a = circle.angleFraction(zone.from).clamp(0.0, 1.0);
      final double b = circle.angleFraction(zone.to).clamp(0.0, 1.0);
      if (a == b) continue;
      final ChartSector sector = ChartSector(
        center: circle.center,
        innerRadius: r0,
        outerRadius: r1,
        startAngle: polar.startAngle + polar.sweepAngle * a,
        sweepAngle: polar.sweepAngle * (b - a),
      );
      paint.color = zone.color;
      context.canvas.drawPath(sector.toPath(gap: gap, cornerRadius: cornerRadius), paint);
    }
  }

  @override
  bool shouldRepaint(_PolarZonesPainter oldDelegate) =>
      oldDelegate.polar != polar ||
      !listEquals(oldDelegate.zones, zones) ||
      oldDelegate.inner != inner ||
      oldDelegate.outer != outer ||
      oldDelegate.gap != gap ||
      oldDelegate.cornerRadius != cornerRadius;
}
