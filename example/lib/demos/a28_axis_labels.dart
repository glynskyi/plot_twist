import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A28 — Axis labels that fit. Twelve names under twelve bars have no room
/// beside each other. By default an axis hides the labels that would
/// collide. With a `labelFit` it turns them, stands them in rows or cuts
/// them short instead. The axis decides while it lays its labels out, so
/// the answer follows the chart: zoom in, or make the window wider, and the
/// labels lie level and whole again.
class AxisLabelsDemo extends StatefulWidget {
  const AxisLabelsDemo({super.key});

  @override
  State<AxisLabelsDemo> createState() => _AxisLabelsDemoState();
}

class _AxisLabelsDemoState extends State<AxisLabelsDemo> {
  static const List<String> teams = <String>[
    'Payments', 'Onboarding', 'Notifications', 'Search', 'Checkout', 'Infrastructure', //
    'Identity', 'Analytics', 'Billing', 'Design system', 'Localisation', 'Docs', //
  ];
  final ChartData closed = ChartData.fromValues(<double>[
    48, 31, 22, 57, 64, 19, 73, 35, 14, 27, 41, 52, //
  ]);

  @override
  void dispose() {
    closed.dispose();
    super.dispose();
  }

  // The same chart four times: only the axis below it differs. A band scale
  // labels a band every 56 pixels unless its ticks say otherwise; here every
  // bar gets a tick, and the axis deals with the labels.
  Widget _pane(String title, ChartAxis axis) => Column(
    crossAxisAlignment: .start,
    children: <Widget>[
      Text(title, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Expanded(
        child: Chart(
          x: const .band(labels: teams, ticks: .band(spacing: 1), limits: .data()),
          y: const .linear(range: FitDataRange(includeZero: true, padding: 0.1)),
          left: const <Widget>[ChartAxis()],
          bottom: <Widget>[axis],
          children: <Widget>[
            const ChartGrid(vertical: false),
            BarSeries(data: closed, label: 'Tickets closed', cornerRadius: 3),
            const ChartPanZoom(),
          ],
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final List<Widget> panes = <Widget>[
      _pane('By default: labels that collide are hidden', const ChartAxis()),
      _pane(
        'labelFit: .rotate() — turned while they collide',
        const ChartAxis(labelFit: .rotate()),
      ),
      _pane(
        'labelFit: .stagger() — in two rows while they collide',
        const ChartAxis(labelFit: .stagger()),
      ),
      _pane(
        'labelFit: .shorten() — each in the room of its bar',
        const ChartAxis(labelFit: .shorten(minWidth: 28)),
      ),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final int columns = box.maxWidth > 720 ? 2 : 1;
        return Column(
          children: <Widget>[
            for (int first = 0; first < panes.length; first += columns)
              Expanded(
                child: Row(
                  children: <Widget>[
                    for (final Widget pane in panes.skip(first).take(columns))
                      Expanded(
                        child: Padding(padding: const EdgeInsets.all(8), child: pane),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
