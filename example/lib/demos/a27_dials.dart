import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A27 — A dial, progress rings and a rose chart are a `PolarChart` with
/// other children. The dial is zones, a needle and a behavior that reports
/// the value under a drag. A ring needs only its number. The rose is a bar
/// series whose bars stand around the centre, with the grid, the labels and
/// the tooltip of the other polar charts.
class DialsDemo extends StatefulWidget {
  const DialsDemo({super.key});

  @override
  State<DialsDemo> createState() => _DialsDemoState();
}

class _DialsDemoState extends State<DialsDemo> {
  static const List<String> months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];
  static const List<(String, double)> goals = <(String, double)>[
    ('Stand', 45),
    ('Exercise', 64),
    ('Move', 82),
  ];
  final ChartData rain = ChartData.fromValues(<double>[
    78, 62, 55, 41, 48, 36, 30, 42, 58, 84, 96, 90, //
  ]);
  double target = 21;

  @override
  void dispose() {
    rain.dispose();
    super.dispose();
  }

  // Zones, a needle and a drag. Drag or tap anywhere on the dial: the needle
  // follows the pointer and stops at the ends of the scale.
  Widget _dial(TextTheme text) => PolarChart(
    angle: const LinearScale(range: FixedRange(10, 30), ticks: LinearTicks(spacing: 36)),
    startAngle: 0.75 * math.pi,
    sweepAngle: 1.5 * math.pi,
    innerRadius: 0.86,
    margin: const EdgeInsets.all(10),
    children: <Widget>[
      const ChartPolarZones(
        gap: 3,
        cornerRadius: 4,
        zones: <ChartPolarZone>[
          ChartPolarZone(10, 18, Color(0xFF4E79A7)),
          ChartPolarZone(18, 24, Color(0xFF59A14F)),
          ChartPolarZone(24, 30, Color(0xFFE15759)),
        ],
      ),
      const ChartPolarAxis.angle(inside: true),
      ChartNeedle(value: target, length: 0.72, tail: 0.12),
      Align(
        alignment: const Alignment(0, 0.72),
        child: Text('${target.toStringAsFixed(1)} °C', style: text.titleLarge),
      ),
      ChartPolarDrag(
        value: target,
        step: 0.5,
        semanticLabel: 'Target temperature',
        onChanged: (double value) => setState(() => target = value),
      ),
    ],
  );

  // A ring needs only its number. Each is a series, so the legend lists
  // them and the tooltip names the one under the pointer.
  Widget _rings() => PolarChart(
    angle: const LinearScale(range: FixedRange(0, 100)),
    radius: const ChartScale.band(),
    innerRadius: 0.3,
    margin: const EdgeInsets.all(10),
    bottom: const <Widget>[ChartLegend(alignment: .center)],
    children: <Widget>[
      for (final (int i, (String name, double value)) in goals.indexed)
        RadialBarSeries.value(
          value,
          at: i.toDouble(),
          label: name,
          track: true,
          cap: .round,
          duration: const Duration(milliseconds: 700),
        ),
      const ChartCrosshair.point(),
      const ChartTooltip(),
    ],
  );

  // A bar per month around the centre, as long as its value.
  Widget _rose() => PolarChart(
    angle: const ChartScale.band(labels: months),
    radius: const LinearScale(range: FixedRange(0, 100)),
    innerRadius: 0.12,
    margin: const EdgeInsets.all(26),
    children: <Widget>[
      const ChartPolarGrid(spokes: false),
      const ChartPolarAxis.angle(),
      ChartAppear(
        child: RoseSeries(
          data: rain,
          label: 'Rain, mm',
          gap: 2,
          cornerRadius: 3,
          colorOf: (int index, double x, double y) => y > 80 ? Colors.indigo : null,
        ),
      ),
      const ChartCrosshair.point(),
      const ChartTooltip(),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => Flex(
        direction: box.maxWidth > box.maxHeight ? .horizontal : .vertical,
        children: <Widget>[
          for (final Widget chart in <Widget>[_dial(text), _rings(), _rose()])
            Expanded(
              child: Center(child: AspectRatio(aspectRatio: 0.85, child: chart)),
            ),
        ],
      ),
    );
  }
}
