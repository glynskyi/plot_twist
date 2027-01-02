import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A38 — Compare bike rentals across a week, then zoom in on the weekend.
class BarWidthDemo extends StatefulWidget {
  const BarWidthDemo({super.key});

  @override
  State<BarWidthDemo> createState() => _BarWidthDemoState();
}

class _BarWidthDemoState extends State<BarWidthDemo> {
  static const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final members = ChartData.fromValues([58, 72, 66, 83, 74, 49, 37]);
  final passes = ChartData.fromValues([18, 24, 21, 33, 48, 92, 81]);
  final chart = ChartController();
  int mode = 1;

  @override
  void dispose() {
    chart.dispose();
    members.dispose();
    passes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = switch (mode) {
      1 => const BarWidth(max: 24),
      2 => const BarWidth.fixed(10),
      _ => null,
    };
    return Column(
      spacing: 12,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 18,
          children: [
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Auto')),
                ButtonSegment(value: 1, label: Text('Max 24 px')),
                ButtonSegment(value: 2, label: Text('Fixed 10 px')),
              ],
              selected: {mode},
              onSelectionChanged: (s) => setState(() => mode = s.first),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: () => chart.x.resetToAuto(), child: const Text('Full week')),
                TextButton(
                  onPressed: () => chart.x.animateTo(4.5, 6.5),
                  child: const Text('Weekend'),
                ),
              ],
            ),
          ],
        ),
        Expanded(
          child: Chart(
            controller: chart,
            semanticLabel: 'Daily bike rentals by members and day pass holders.',
            x: const BandScale(
              labels: days,
              ticks: BandTicks(spacing: 1),
              range: FixedRange(-0.5, 6.5),
              limits: ChartLimits(min: -0.5, max: 6.5, minSpan: 2),
            ),
            y: const LinearScale(range: FixedRange(0, 100)),
            top: const [ChartLegend(alignment: .center, spacing: 18)],
            left: const [ChartAxis()],
            bottom: const [ChartAxis()],
            children: [
              const ChartGrid(vertical: false),
              BarGroup(
                width: width,
                gap: 4,
                children: [
                  BarSeries(
                    data: members,
                    color: const Color(0xFF315CC4),
                    label: 'Members',
                    cornerRadius: 4,
                  ),
                  BarSeries(
                    data: passes,
                    color: const Color(0xFF009988),
                    label: 'Day passes',
                    cornerRadius: 4,
                  ),
                ],
              ),
              const ChartPanZoom(),
              const ChartCrosshair(tap: true, showPoints: false),
              ChartTooltip(
                alignment: .bottomLeft,
                offset: const Offset(14, -12),
                title: (hit) =>
                    '${days[hit.index!]}  ·  ${hit.rect!.width.toStringAsFixed(1)} px per bar',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
