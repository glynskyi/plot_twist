import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A35 — Orders doubled in February, but the three channels kept their
/// shares. Switch between counts and shares to see both stories.
class PercentStackDemo extends StatefulWidget {
  const PercentStackDemo({super.key});

  @override
  State<PercentStackDemo> createState() => _PercentStackDemoState();
}

class _PercentStackDemoState extends State<PercentStackDemo> {
  static const channels = ['Web', 'App', 'Store'];
  static const colors = [Color(0xFF2456AD), Color(0xFF00877D), Color(0xFFFFBD59)];
  static const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];
  bool percent = true;
  bool areas = false;

  // Stacking takes a snapshot. Both views use the same source rows.
  late final List<ChartData> counts, shares;

  @override
  void initState() {
    super.initState();
    final orders = [
      ChartData.fromValues([30, 60, 54, 60, 36, 40]),
      ChartData.fromValues([15, 30, 48, 60, 63, 88]),
      ChartData.fromValues([5, 10, 18, 30, 21, 32]),
    ];
    counts = ChartData.stacked(orders);
    shares = ChartData.stacked(orders, percent: true);
    for (final data in orders) {
      data.dispose();
    }
  }

  @override
  void dispose() {
    for (final data in [...counts, ...shares]) {
      data.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final layers = percent ? shares : counts;
    return Column(
      spacing: 12,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Bars')),
                ButtonSegment(value: true, label: Text('Areas')),
              ],
              selected: {areas},
              onSelectionChanged: (s) => setState(() => areas = s.first),
            ),
            FilterChip(
              label: const Text('100%'),
              selected: percent,
              onSelected: (value) => setState(() => percent = value),
            ),
          ],
        ),
        Expanded(
          child: Chart(
            semanticLabel: percent ? 'Share of orders by channel' : 'Orders by channel',
            x: BandScale(
              labels: months,
              ticks: const BandTicks(spacing: 1),
              range: areas ? const FixedRange(0, 5) : const FitBandsRange(),
            ),
            y: LinearScale(
              range: percent ? const FixedRange(0, 100) : const FitDataRange(includeZero: true),
            ),
            top: const [ChartLegend()],
            left: [ChartAxis(format: percent ? (tick) => '${tick.label}%' : null)],
            bottom: const [ChartAxis()],
            children: [
              const ChartGrid(vertical: false),
              for (final (i, data) in layers.indexed)
                if (areas)
                  LineSeries(
                    data: data,
                    baseColumn: 1,
                    label: channels[i],
                    color: colors[i],
                    fillColor: colors[i].withValues(alpha: 0.88),
                  )
                else
                  BarSeries(data: data, baseColumn: 1, label: channels[i], color: colors[i]),
              if (!areas)
                ChartDataLabels(
                  position: ChartDataLabelPosition.center,
                  format: percent ? null : (mark) => '${(mark.value - mark.base!).round()}',
                ),
              const ChartCrosshair(),
              const ChartTooltip(),
            ],
          ),
        ),
      ],
    );
  }
}
