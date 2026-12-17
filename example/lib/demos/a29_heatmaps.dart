import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

import '../shared/fake.dart';

/// A29 — Heatmaps. A `HeatmapSeries` reads a table: a row of the data for
/// each position along x, a value column for each along y. It is a series
/// like the others: its colours are the entries of a legend, the cell under
/// the pointer is a hit for a tooltip, and data labels write the values.
/// `ChartData.calendar` lays a year of days out in weeks, and the same
/// series draws a calendar.
class HeatmapsDemo extends StatefulWidget {
  const HeatmapsDemo({super.key});

  @override
  State<HeatmapsDemo> createState() => _HeatmapsDemoState();
}

class _HeatmapsDemoState extends State<HeatmapsDemo> {
  // Visits by weekday and hour: an office peak before noon on working days
  // and an evening peak that is higher at the weekend. One list per weekday.
  static ChartData _visits() {
    final math.Random random = math.Random(4);
    return ChartData.fromColumns(<List<double>>[
      for (int day = 0; day < 7; day++)
        <double>[
          for (int hour = 0; hour < 24; hour++)
            (4 +
                    (day < 5 ? 70 : 25) * math.exp(-math.pow(hour - 11, 2) / 14) +
                    (day < 5 ? 45 : 70) * math.exp(-math.pow(hour - 20, 2) / 8) +
                    random.nextInt(9))
                .roundToDouble(),
        ],
    ]);
  }

  // A year of days, with more on working days: 1 January 2026 is a Thursday.
  static ChartData _commits() {
    final math.Random random = math.Random(9);
    return ChartData.calendar(<DateTime, double>{
      for (int day = 0; day < 365; day++)
        DateTime.utc(2026, 1, 1 + day): math
            .max(0, random.nextInt(14) - (day % 7 == 2 || day % 7 == 3 ? 10 : 4))
            .toDouble(),
    });
  }

  final ChartData visits = _visits();
  final ChartData commits = _commits();

  @override
  void dispose() {
    visits.dispose();
    commits.dispose();
    super.dispose();
  }

  Widget _tip(String title, String text) => Card(
    child: Padding(padding: const EdgeInsets.all(8), child: Text('$title\n$text')),
  );

  // Seven lines of 24 cells. The values are in five bands, which the legend
  // lists; on a narrow screen the hours turn (A28).
  Widget _week(Color color) => Chart(
    x: ChartScale.band(
      labels: <String>[for (int hour = 0; hour < 24; hour++) '$hour:00'],
      ticks: const .band(spacing: 1),
    ),
    y: const .band(labels: weekdays, ticks: .band(spacing: 1), reversed: true),
    left: const <Widget>[ChartAxis(showLine: false, tickLength: 0)],
    bottom: const <Widget>[
      ChartAxis(showLine: false, tickLength: 0, labelFit: .rotate()),
      ChartLegend(alignment: .center),
    ],
    children: <Widget>[
      HeatmapSeries(data: visits, color: color, steps: 5, gap: 2, cornerRadius: 3),
      const ChartDataLabels(position: .center),
      const ChartCrosshair.point(),
      ChartTooltip(
        builder: (BuildContext context, List<ChartHit> hits) => _tip(
          '${weekdays[hits.first.y.round()]} ${hits.first.x.round()}:00',
          '${hits.first.value.round()} visits',
        ),
      ),
    ],
  );

  // A row of the data is a week and a value column a day of the week. The
  // rows stand on a time scale, which writes the months above them.
  Widget _year() => Chart(
    x: const .time(utc: true, ticks: TimeTicks(spacing: 56)),
    y: const .band(labels: weekdays, reversed: true),
    left: const <Widget>[ChartAxis(showLine: false, tickLength: 0)],
    top: const <Widget>[ChartAxis(showLine: false, tickLength: 0)],
    children: <Widget>[
      HeatmapSeries(
        data: commits,
        step: ChartData.millisecondsPerWeek,
        color: Colors.green.shade700,
        steps: 4,
        gap: 3,
        cornerRadius: 2,
      ),
      const ChartCrosshair.point(),
      ChartTooltip(
        builder: (BuildContext context, List<ChartHit> hits) {
          final DateTime day = ChartData.calendarDay(hits.first.x, hits.first.y.round());
          return _tip(
            '${weekdays[day.weekday - 1]} ${day.day} ${months[day.month - 1]}',
            '${hits.first.value.round()} commits',
          );
        },
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: .start,
      children: <Widget>[
        Text('Visits by weekday and hour', style: theme.textTheme.labelLarge),
        Expanded(flex: 3, child: _week(theme.colorScheme.primary)),
        const SizedBox(height: 12),
        Text('Commits in 2026', style: theme.textTheme.labelLarge),
        Expanded(flex: 2, child: _year()),
      ],
    );
  }
}
