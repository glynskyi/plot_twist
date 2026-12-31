import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A37 — Compare the effect of one slow request on two live averages.
class MovingAveragesDemo extends StatefulWidget {
  const MovingAveragesDemo({super.key});

  @override
  State<MovingAveragesDemo> createState() => _MovingAveragesDemoState();
}

class _MovingAveragesDemoState extends State<MovingAveragesDemo> {
  // One response time per minute from noon to 12:30.
  final latency = ChartData.fromValues(
    [
      64, 69, 60, 74, 66, 78, 105, 121, 112, 129, // 12:00–12:09
      118, 86, 74, 69, 81, 240, 76, 64, 68, 61, // 12:10–12:19
      72, 65, 78, 96, 142, 165, 154, 171, 148, 132, 141, // 12:20–12:30
    ],
    start: DateTime.utc(2026, 6, 12, 12).chartValue,
    step: 60000,
  );
  int period = 5;
  bool spike = true;

  @override
  void dispose() {
    latency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 12,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          children: [
            SegmentedButton<int>(
              segments: [
                for (final n in [3, 5, 9]) ButtonSegment(value: n, label: Text('$n min')),
              ],
              selected: {period},
              onSelectionChanged: (s) => setState(() => period = s.first),
            ),
            FilterChip(
              label: const Text('12:15 spike'),
              selected: spike,
              onSelected: (value) {
                // Edit the source. Both lines and the tooltip follow it.
                latency.setValue(15, value ? 240 : 72);
                setState(() => spike = value);
              },
            ),
          ],
        ),
        Expanded(
          child: Chart(
            semanticLabel:
                'Response times and their $period-minute simple and exponential averages.',
            x: const TimeScale(utc: true),
            y: const LinearScale(range: FixedRange(40, 260)),
            top: const [ChartLegend(alignment: .center, spacing: 18)],
            left: [ChartAxis(format: (tick) => '${tick.label} ms')],
            bottom: const [ChartAxis()],
            children: [
              const ChartGrid(vertical: false),
              LineSeries(
                data: latency,
                label: 'Latency',
                color: const Color(0xFF8093AE),
                fillColor: const Color(0x128093AE),
                pointRadius: 3,
              ),
              LineSeries(
                data: latency,
                label: 'SMA $period',
                movingAverage: period,
                color: const Color(0xFFB75619),
                width: 3,
                dash: const [7, 4],
              ),
              LineSeries(
                data: latency,
                label: 'EMA $period',
                exponentialMovingAverage: period,
                color: const Color(0xFF185BCB),
                width: 3.5,
              ),
              const ChartCrosshair(),
              ChartTooltip(
                alignment: .bottomLeft,
                offset: const Offset(14, -12),
                title: (hit) => '12:${hit.index.toString().padLeft(2, '0')}  ·  ms',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
