import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A40 — Each observation is the wait in minutes for one support call.
class HistogramDemo extends StatefulWidget {
  const HistogramDemo({super.key});

  @override
  State<HistogramDemo> createState() => _HistogramDemoState();
}

class _HistogramDemoState extends State<HistogramDemo> {
  final waits = ChartData.fromValues([
    11, 6, 13, 26, 22, 19, 10, 5, 15, 11, 29, 18, 12, 31, 8, 17, // 1–16
    16, 8, 21, 33, 14, 11, 10, 47, 21, 24, 14, 11, 44, 13, 6, 18, // 17–32
    3, 27, 21, 17, 16, 30, 12, 7, 2, 12, 11, 41, 28, 10, 12, 18, // 33–48
    38, 17, 8, 22, 9, 7, 14, 14, 21, 6, 19, 22, 15, 14, 5, 1, // 49–64
  ]);
  int minutes = 5;
  bool busy = false;

  @override
  void dispose() {
    waits.dispose();
    super.dispose();
  }

  void rush(bool add) {
    const extra = [24.0, 29.0, 31.0, 27.0, 23.0, 36.0, 32.0, 28.0, 25.0, 31.0];
    if (add) {
      waits.addAll(List.generate(extra.length, (i) => waits.length + i.toDouble()), extra);
    } else {
      waits.removeLast(extra.length);
    }
    setState(() => busy = add);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 12,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Auto')),
                ButtonSegment(value: 5, label: Text('5 min')),
                ButtonSegment(value: 10, label: Text('10 min')),
              ],
              selected: {minutes},
              onSelectionChanged: (s) => setState(() => minutes = s.first),
            ),
            FilterChip(label: const Text('Add 10 calls'), selected: busy, onSelected: rush),
          ],
        ),
        Expanded(
          child: Chart(
            semanticLabel: 'Wait times for ${waits.length} support calls in minutes.',
            x: const LinearScale(range: FitDataRange(padding: 0.02)),
            y: const LinearScale(
              range: FitDataRange(includeZero: true, padding: 0.16),
              ticks: LinearTicks(spacing: 100),
            ),
            left: const [ChartAxis()],
            bottom: [ChartAxis(format: (tick) => '${tick.label} min')],
            top: [Center(heightFactor: 1.6, child: Text('Wait times for ${waits.length} calls'))],
            children: [
              const ChartGrid(vertical: false),
              HistogramSeries(
                data: waits,
                label: 'Calls',
                binWidth: minutes == 0 ? null : minutes.toDouble(),
                color: const Color(0xFF315CC4),
                colorOf: (i, x, count) => i.isOdd ? const Color(0xFF5983DE) : null,
              ),
              const ChartDataLabels(style: TextStyle(fontWeight: FontWeight.w600)),
              const ChartCrosshair(showPoints: false),
              ChartTooltip(
                alignment: .bottomLeft,
                offset: const Offset(12, -28),
                title: (hit) => '${hit.bin!.interval(locale: ChartLocale.of(context))} min',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
