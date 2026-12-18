import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

import '../shared/fake.dart';
import '../shared/ui.dart';

/// One task of the plan: its lane, its name, the day it starts on (counted
/// from the start of the plan) and how many days it takes.
typedef Task = (int lane, String name, int start, int days);

/// A32 — A timeline. Bars that lie, each from a start to an end on a time
/// scale, make a project plan: a `BarSeries` with `baseColumn` holding the
/// starts. Tasks in one lane share its row, a label sits at the start of
/// each bar and is cut to fit, and a line marks the day the plan stands at.
/// Drag or pinch along the time axis; hover or long-press a task for its
/// dates.
class TimelineDemo extends StatefulWidget {
  const TimelineDemo({super.key});

  @override
  State<TimelineDemo> createState() => _TimelineDemoState();
}

class _TimelineDemoState extends State<TimelineDemo> {
  static const List<String> lanes = <String>[
    'Design', 'Backend', 'Mobile', 'Web', 'Tests', 'Launch', //
  ];
  static const List<Task> tasks = <Task>[
    (0, 'Research', 0, 10), (0, 'Wireframes', 10, 12), (0, 'Visual design', 22, 16), //
    (1, 'API sketch', 6, 9), (1, 'Accounts', 15, 18), (1, 'Payments', 33, 21),
    (2, 'Navigation', 24, 14), (2, 'Checkout', 38, 18), (2, 'Offline mode', 56, 14),
    (3, 'Landing page', 28, 10), (3, 'Dashboard', 40, 22), (4, 'Test plan', 34, 7),
    (4, 'Beta', 60, 14), (4, 'Fixes', 74, 10), (5, 'Store review', 80, 6), (5, 'Release', 86, 3),
  ];
  static final DateTime begin = DateTime.utc(2027, 1, 4);
  static final DateTime today = begin.add(const Duration(days: 45));

  static DateTime startOf(Task t) => begin.add(Duration(days: t.$3));
  static DateTime endOf(Task t) => begin.add(Duration(days: t.$3 + t.$4));
  static DateTime lastDayOf(Task t) => begin.add(Duration(days: t.$3 + t.$4 - 1));

  // Where a task stands on the day of the plan; the tasks of each make a series.
  static String statusOf(Task t) => !endOf(t).isAfter(today)
      ? 'Done'
      : startOf(t).isAfter(today)
      ? 'Planned'
      : 'In progress';
  static final Map<String, List<Task>> byStatus = <String, List<Task>>{
    for (final String s in <String>['Done', 'In progress', 'Planned'])
      s: <Task>[
        for (final Task t in tasks)
          if (statusOf(t) == s) t,
      ],
  };

  final Map<String, ChartData> data = <String, ChartData>{
    for (final MapEntry<String, List<Task>> e in byStatus.entries)
      e.key: ChartData.from<Task>(
        e.value,
        x: (Task t) => t.$1.toDouble(),
        y: (Task t) => endOf(t).chartValue,
        more: <double Function(Task)>[(Task t) => startOf(t).chartValue],
      ),
  };

  static Task taskOf(ChartHit hit) => byStatus[hit.series!.label]![hit.index!];

  @override
  void dispose() {
    for (final ChartData d in data.values) {
      d.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Map<String, Color> colors = <String, Color>{
      'Done': scheme.outline,
      'In progress': scheme.primary,
      'Planned': scheme.tertiary.withValues(alpha: 0.55),
    };
    final ChartLocaleData locale = ChartLocale.of(context);
    String day(DateTime t) => locale.date(t, ChartLocaleData.monthDay);
    return Chart(
      x: ChartScale.time(utc: true, limits: ChartLimits.data(padding: 0.04, minSpan: 7 * dayMs)),
      y: const ChartScale.band(labels: lanes, reversed: true),
      left: const <Widget>[ChartAxis()],
      bottom: const <Widget>[
        ChartAxis(),
        ChartLegend(alignment: WrapAlignment.center),
      ],
      children: <Widget>[
        const ChartGrid(horizontal: false),
        for (final MapEntry<String, ChartData> e in data.entries)
          BarSeries(
            data: e.value,
            label: e.key,
            color: colors[e.key],
            baseColumn: 1,
            direction: .horizontal,
            step: 1,
            widthFactor: 0.6,
            cornerRadius: 4,
            roundBase: true,
          ),
        ChartDataLabels(
          position: ChartDataLabelPosition.insideBase,
          overflow: ChartLabelOverflow.ellipsis,
          format: (ChartHit mark) => taskOf(mark).$2,
        ),
        ChartReferenceLine.x(
          today.chartValue,
          color: scheme.error,
          dash: const <double>[4, 3],
          label: const Text('Today'),
        ),
        const ChartPanZoom(),
        const ChartCrosshair.point(snapDistance: 4),
        ChartTooltip(
          builder: (BuildContext context, List<ChartHit> hits) {
            final ChartHit hit = hits.reduce(
              (ChartHit a, ChartHit b) => a.distance <= b.distance ? a : b,
            );
            final Task t = taskOf(hit);
            return Pill(
              '${t.$2} · ${lanes[t.$1]}\n'
              '${day(startOf(t))} – ${day(lastDayOf(t))} · ${t.$4} days · ${hit.series!.label}',
            );
          },
        ),
      ],
    );
  }
}
