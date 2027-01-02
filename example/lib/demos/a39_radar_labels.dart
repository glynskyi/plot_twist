import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A39 — Fit long category names around a comparison of two phones.
class RadarLabelsDemo extends StatefulWidget {
  const RadarLabelsDemo({super.key});

  @override
  State<RadarLabelsDemo> createState() => _RadarLabelsDemoState();
}

class _RadarLabelsDemoState extends State<RadarLabelsDemo> {
  static const names = [
    'Battery endurance',
    'Camera performance',
    'Outdoor brightness',
    'Charging speed',
    'Software support',
    'Repair options',
  ];
  static const blue = Color(0xFF2659C7), green = Color(0xFF008675);
  final pro = ChartData.fromValues([9, 9, 8, 6, 8, 4]);
  final mini = ChartData.fromValues([6, 7, 5, 9, 7, 8]);
  bool wrap = true, rose = false;

  @override
  void dispose() {
    pro.dispose();
    mini.dispose();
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
          spacing: 12,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Radar')),
                ButtonSegment(value: true, label: Text('Rose')),
              ],
              selected: {rose},
              onSelectionChanged: (value) => setState(() => rose = value.first),
            ),
            FilterChip(
              label: const Text('Wrap labels'),
              selected: wrap,
              onSelected: (value) => setState(() => wrap = value),
            ),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => PolarChart(
              semanticLabel: 'Phone features rated out of ten.',
              angle: const BandScale(labels: names, ticks: BandTicks(spacing: 1)),
              radius: const LinearScale(range: FixedRange(0, 10)),
              margin: EdgeInsets.symmetric(
                horizontal: (box.maxWidth * 0.26).clamp(0, 100),
                vertical: 52,
              ),
              top: const [ChartLegend(alignment: .center, spacing: 18)],
              children: [
                ChartPolarGrid(
                  shape: rose ? .circle : .polygon,
                  spokes: !rose,
                  color: const Color(0x558093AE),
                ),
                ChartPolarAxis.angle(
                  maxLabelWidth: 94,
                  labelFit: ChartLabelFit.shorten(maxLines: wrap ? 2 : 1),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                if (rose)
                  RoseSeries(data: pro, label: 'Pro', color: blue, gap: 5, cornerRadius: 8)
                else ...[
                  RadarSeries(data: pro, label: 'Pro', color: blue, width: 3, pointRadius: 5),
                  RadarSeries(data: mini, label: 'Mini', color: green, width: 3, pointRadius: 5),
                ],
                ChartCrosshair.point(showPoints: !rose),
                const ChartTooltip(alignment: .topLeft, offset: Offset(16, 16)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
