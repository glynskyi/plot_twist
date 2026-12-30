import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A36 — Compare one day's readings with two temperature targets. The
/// vertical band marks the four hours the fan ran, even while zoomed in.
class TargetBandsDemo extends StatefulWidget {
  const TargetBandsDemo({super.key});

  @override
  State<TargetBandsDemo> createState() => _TargetBandsDemoState();
}

class _TargetBandsDemoState extends State<TargetBandsDemo> {
  static const hour = 3600000.0;
  static double at(int h) => DateTime.utc(2026, 6, 12, h).chartValue;
  final room = ChartData.fromValues(
    [
      18.3, 17.4, 16.8, 17.3, 19, 20.7, 21.3, 22.9, 24.7, // 05:00–13:00
      26.2, 25.7, 23.8, 22.4, 21.2, 21.6, 22, 21, 20.5, 19.8, // 14:00–23:00
    ],
    start: at(5),
    step: hour,
  );
  bool narrow = false, showFan = true;

  @override
  void dispose() {
    room.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (low, high) = narrow ? (20.0, 22.0) : (18.0, 24.0);
    const alert = Color(0xFFAF3945), normal = Color(0xFF077457), fan = Color(0xFF345FC5);
    Widget tag(String text, Color color) => Text(
      text,
      style: TextStyle(color: color, fontWeight: FontWeight.w600),
    );
    Widget outside(double a, double b, String label, Alignment at) => ChartReferenceBand.y(
      a,
      b,
      color: const Color(0x1FED5362),
      label: tag(label, alert),
      labelAlignment: at,
    );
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
                ButtonSegment(value: false, label: Text('18–24 °C')),
                ButtonSegment(value: true, label: Text('20–22 °C')),
              ],
              selected: {narrow},
              onSelectionChanged: (s) => setState(() => narrow = s.first),
            ),
            FilterChip(
              label: const Text('Fan hours'),
              selected: showFan,
              onSelected: (value) => setState(() => showFan = value),
            ),
          ],
        ),
        Expanded(
          child: Chart(
            semanticLabel: 'Room temperature in Celsius. Target ${low.round()} to ${high.round()}.',
            x: const TimeScale(utc: true, limits: ChartLimits.data(minSpan: 3 * hour)),
            y: const LinearScale(range: FixedRange(14, 28)),
            left: [ChartAxis(format: (tick) => '${tick.label}°')],
            bottom: const [ChartAxis()],
            children: [
              outside(high, 28, 'Too warm', .topLeft),
              outside(14, low, 'Too cool', .bottomLeft),
              ChartReferenceBand.y(
                low,
                high,
                color: const Color(0x2722C88B),
                borderColor: normal,
                borderWidth: 1.5,
                dash: const [6, 4],
                label: tag('Comfort zone', normal),
                labelAlignment: .topLeft,
              ),
              if (showFan)
                ChartReferenceBand.x(
                  at(14),
                  at(18),
                  color: const Color(0x224A79EF),
                  label: tag('Fan on', fan),
                  labelAlignment: .bottomCenter,
                ),
              const ChartGrid(),
              LineSeries(data: room, color: fan, curve: .smooth, pointRadius: 3.5, width: 3),
              const ChartPanZoom(),
              const ChartCrosshair(),
              ChartTooltip(
                builder: (_, hits) {
                  final value = hits.first.value;
                  final delta = value - value.clamp(low, high);
                  final status = delta == 0
                      ? 'In range'
                      : '${delta.abs().toStringAsFixed(1)}° ${delta > 0 ? 'above' : 'below'} target';
                  final h = (hits.first.index! + 5).toString().padLeft(2, '0');
                  return Container(
                    color: delta == 0 ? normal : alert,
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      '$h:00  ·  ${value.toStringAsFixed(1)} °C\n$status',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
