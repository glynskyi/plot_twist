import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'demos/a01_viewport_inspector.dart';
import 'demos/a02_star_map.dart';
import 'demos/a03_edge_crossing.dart';
import 'demos/a04_rich_tooltip.dart';
import 'demos/a05_infinite_history.dart';
import 'demos/a06_photo_pins.dart';
import 'demos/a07_widget_axis.dart';
import 'demos/a08_custom_series.dart';
import 'demos/a09_coexistence.dart';
import 'demos/a10_million_points.dart';
import 'demos/a11_weather_combo.dart';
import 'demos/a12_crosshair.dart';
import 'demos/a13_auto_fit.dart';
import 'demos/a14_scales.dart';
import 'demos/a15_live.dart';
import 'demos/a16_linked_panes.dart';
import 'demos/a17_annotations.dart';
import 'demos/a18_accessibility.dart';
import 'demos/a19_transitions.dart';
import 'demos/a20_legend.dart';
import 'demos/a21_polar.dart';
import 'demos/a22_styling.dart';
import 'demos/a23_navigator.dart';
import 'demos/a24_sparklines.dart';
import 'demos/a25_export.dart';
import 'demos/a26_candlesticks.dart';
import 'demos/a27_dials.dart';
import 'demos/a28_axis_labels.dart';
import 'demos/a29_heatmaps.dart';
import 'demos/a30_json_chart.dart';
import 'demos/a31_treemap.dart';
import 'demos/a32_timeline.dart';
import 'demos/a33_locale.dart';
import 'demos/a34_nearest_point.dart' show NearestPointDemo;
import 'demos/a35_percent_stack.dart';
import 'demos/a36_target_bands.dart';
import 'demos/a37_moving_averages.dart';
import 'demos/a38_bar_width.dart';
import 'demos/a39_radar_labels.dart';
import 'demos/a40_histogram.dart';
import 'shared/ui.dart';

/// One demo per aspect a chart package has to get right.
final List<Demo> demos = <Demo>[
  Demo(
    'A34',
    'Nearest point on an area chart',
    'Tap or hover near any of the three curves to see the closest hourly visit count. '
        'Open Source to copy this entire app.',
    'a34_nearest_point.dart',
    (_) => const NearestPointDemo(),
    standalone: true,
  ),
  Demo(
    'A35',
    '100% stacked bars and areas',
    'February had twice as many orders as January. Switch off 100% to see the counts, '
        'or tap a month to see each channel’s orders and share.',
    'a35_percent_stack.dart',
    (_) => const PercentStackDemo(),
  ),
  Demo(
    'A36',
    'Target bands',
    'Change the comfort range or hide the hours the fan ran. Tap a reading to see how far '
        'it was from the target.',
    'a36_target_bands.dart',
    (_) => const TargetBandsDemo(),
  ),
  Demo(
    'A37',
    'Exponential moving average',
    'Toggle the slow request at 12:15. Compare how quickly the exponential average (EMA) '
        'and simple average (SMA) respond over the same period.',
    'a37_moving_averages.dart',
    (_) => const MovingAveragesDemo(),
  ),
  Demo(
    'A38',
    'Bar width in pixels',
    'Compare daily bike rentals. Choose a width and zoom to the weekend. '
        'Tap a bar to see its width in logical pixels.',
    'a38_bar_width.dart',
    (_) => const BarWidthDemo(),
  ),
  Demo(
    'A39',
    'Adaptive radar labels',
    'Compare two phones or view the Pro as a rose chart. Turn wrapping off to see which labels get cut short.',
    'a39_radar_labels.dart',
    (_) => const RadarLabelsDemo(),
  ),
  Demo(
    'A40',
    'Histogram',
    'How long did callers wait for support? Change the interval or add ten calls. '
        'Tap a bar for its range and call count.',
    'a40_histogram.dart',
    (_) => const HistogramDemo(),
  ),
  Demo(
    'A1',
    'Viewport controller',
    'The visible range is a value you can read, set, animate and listen to.',
    'a01_viewport_inspector.dart',
    (_) => const ViewportInspectorDemo(),
  ),
  Demo(
    'A2',
    '2D pan and zoom',
    'Drag, pinch or scroll, drag an axis to stretch it, double-tap to reset. Hover picks the nearest star.',
    'a02_star_map.dart',
    (_) => const StarMapDemo(),
  ),
  Demo(
    'A3',
    'Edge-crossing marker',
    'A dot where the line crosses the Y axis. It stays on the axis while you scroll.',
    'a03_edge_crossing.dart',
    (_) => const EdgeCrossingDemo(),
  ),
  Demo(
    'A4',
    'Widgets as tooltips',
    'Tap a point: the tooltip is a card with an avatar, a chart and a working button.',
    'a04_rich_tooltip.dart',
    (_) => const RichTooltipDemo(),
  ),
  Demo(
    'A5',
    'Infinite history',
    'Scroll left: older data loads before you get there, and nothing jumps when it arrives.',
    'a05_infinite_history.dart',
    (_) => const InfiniteHistoryDemo(),
  ),
  Demo(
    'A6',
    'Lazy widget markers',
    'Forty widget pins on 2,000 points; only the visible ones exist.',
    'a06_photo_pins.dart',
    (_) => const PhotoPinsDemo(),
  ),
  Demo(
    'A7',
    'Widgets as axis labels',
    'Tick labels are widgets, and the axis sizes itself to fit them.',
    'a07_widget_axis.dart',
    (_) => const WidgetAxisDemo(),
  ),
  Demo(
    'A8',
    'Custom series',
    'A sleep hypnogram written in the app. Tooltip and automatic ranges just work.',
    'a08_custom_series.dart',
    (_) => const CustomSeriesDemo(),
  ),
  Demo(
    'A9',
    'Gestures that coexist',
    'Charts inside a scrolling page and a PageView, plus a custom long-press measure tool.',
    'a09_coexistence.dart',
    (_) => const CoexistenceDemo(),
  ),
  Demo(
    'A10',
    'One million points',
    'Pan and zoom a million-point line.',
    'a10_million_points.dart',
    (_) => const MillionPointsDemo(),
  ),
  Demo(
    'A11',
    'Mixed series, two Y axes',
    'Bars, a line and floating bars in one plot, on two scales. They grow in when first shown.',
    'a11_weather_combo.dart',
    (_) => const WeatherComboDemo(),
  ),
  Demo(
    'A12',
    'Crosshair as shared state',
    'Hover or long-press: crosshair, axis badges, tooltip and the table follow one value.',
    'a12_crosshair.dart',
    (_) => const CrosshairDemo(),
  ),
  Demo(
    'A13',
    'Auto-fit Y',
    'Y fits the visible data as you pan. Drag the Y axis to take over.',
    'a13_auto_fit.dart',
    (_) => const AutoFitDemo(),
  ),
  Demo(
    'A14',
    'Pluggable scales',
    'Time ticks that change unit, a log toggle with minor ticks, and a custom scale that skips weekends.',
    'a14_scales.dart',
    (_) => const ScalesDemo(),
  ),
  Demo(
    'A15',
    'Live data',
    'An ECG at 250 Hz that follows the newest sample until you pan away.',
    'a15_live.dart',
    (_) => const LiveDemo(),
  ),
  Demo(
    'A16',
    'Linked charts',
    'Three charts sharing one X scale, one crosshair and one gutter width.',
    'a16_linked_panes.dart',
    (_) => const LinkedPanesDemo(),
  ),
  Demo(
    'A17',
    'Editable annotations',
    'Drag the threshold and the ends of the trend line.',
    'a17_annotations.dart',
    (_) => const AnnotationsDemo(),
  ),
  Demo(
    'A18',
    'Accessibility',
    'A summary label, a semantics node per bar, and arrow-key navigation.',
    'a18_accessibility.dart',
    (_) => const AccessibilityDemo(),
  ),
  Demo(
    'A19',
    'Animated transitions',
    'Switch the period and the bars morph into the new data. Lay them down; their labels follow.',
    'a19_transitions.dart',
    (_) => const TransitionsDemo(),
  ),
  Demo(
    'A20',
    'Legend outside the chart',
    'Tap a legend item to hide a series, long-press to show only that one.',
    'a20_legend.dart',
    (_) => const LegendDemo(),
  ),
  Demo(
    'A21',
    'Pie, gauge and radar',
    'A doughnut, a gauge and a radar chart with the legend, tooltip and labels of the others.',
    'a21_polar.dart',
    (_) => const PolarDemo(),
  ),
  Demo(
    'A22',
    'Data-driven styling',
    'Colour by value, a dashed forecast and theme switching.',
    'a22_styling.dart',
    (_) => const StylingDemo(),
  ),
  Demo(
    'A23',
    'Navigator by composition',
    'A range selector made from a second chart and one positioned widget.',
    'a23_navigator.dart',
    (_) => const NavigatorDemo(),
  ),
  Demo(
    'A24',
    'Many small charts',
    'Five hundred rows in a scrolling list, each with a line and bars of its own.',
    'a24_sparklines.dart',
    (_) => const SparklinesDemo(),
  ),
  Demo(
    'A25',
    'Export',
    'Capture the chart, widgets included, as a 3× PNG.',
    'a25_export.dart',
    (_) => const ExportDemo(),
  ),
  Demo(
    'A26',
    'Candlesticks',
    'Live candles, volume and a 20-day moving average. Zoom out to see 5,000 trading days.',
    'a26_candlesticks.dart',
    (_) => const CandlesticksDemo(),
  ),
  Demo(
    'A27',
    'Dials, rings and a rose chart',
    'A dial whose needle follows a drag, progress rings from a number each, and a rose chart.',
    'a27_dials.dart',
    (_) => const DialsDemo(),
  ),
  Demo(
    'A28',
    'Axis labels that fit',
    'Labels with no room beside each other are turned, stood in rows or cut short. Zoom in '
        'and they lie level again.',
    'a28_axis_labels.dart',
    (_) => const AxisLabelsDemo(),
  ),
  Demo(
    'A29',
    'Heatmaps',
    'A week of hours and a year of days, each cell coloured by its value, with a legend, '
        'labels and a tooltip.',
    'a29_heatmaps.dart',
    (_) => const HeatmapsDemo(),
  ),
  Demo(
    'A30',
    'A chart from JSON',
    'Edit the JSON to update the chart. Copy main.dart to run it in your own Flutter app.',
    'a30_json_chart.dart',
    (_) => const JsonChartDemo(),
  ),
  Demo(
    'A31',
    'Treemap',
    'A market as tiles sized by worth, grouped by sector and coloured by the change of the '
        'day. Tap a sector to zoom into it.',
    'a31_treemap.dart',
    (_) => const TreemapDemo(),
  ),
  Demo(
    'A32',
    'Timeline',
    'A project plan: tasks as bars from their start to their end, in lanes, with a line '
        'for today. Drag along the time axis.',
    'a32_timeline.dart',
    (_) => const TimelineDemo(),
  ),
  Demo(
    'A33',
    'Locale, right to left and theme',
    'Numbers and dates in English, German or Arabic; in Arabic the chart reads from the '
        'right. The series colours come from one seed.',
    'a33_locale.dart',
    (_) => const LocaleDemo(),
  ),
];

void main() => runApp(const GalleryApp());

/// The index of the demo a route such as `/a10` names, or null.
int? demoIndexOf(String? route) {
  final int index = demos.indexWhere((Demo demo) => demo.route == route);
  return index < 0 ? null : index;
}

class GalleryApp extends StatelessWidget {
  const GalleryApp({super.key});

  static Route<void> _route(String? name) {
    final int? index = demoIndexOf(name);
    return MaterialPageRoute<void>(
      settings: RouteSettings(name: index == null ? '/' : name),
      builder: (_) => Gallery(initial: index),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'plot_twist gallery',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5)),
    darkTheme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), brightness: Brightness.dark),
    // On the web, a link such as `#/a10` opens that demo.
    onGenerateInitialRoutes: (String name) => <Route<void>>[_route(name)],
    onGenerateRoute: (RouteSettings settings) => _route(settings.name),
  );
}

class Gallery extends StatefulWidget {
  const Gallery({super.key, this.initial});

  /// The index of the demo a link asked for, if any.
  final int? initial;

  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  late int selected = widget.initial ?? 0;

  // On a narrow screen, a link to a demo opens that demo's page once.
  late bool _openLinkedDemo = widget.initial != null;

  void _select(int index) {
    setState(() => selected = index);
    SystemNavigator.routeInformationUpdated(uri: Uri(path: demos[index].route), replace: true);
  }

  void _open(Demo demo) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: demo.route),
        builder: (_) => DemoPage(demo: demo),
      ),
    );
  }

  Widget _list(BuildContext context, {required bool wide}) => ListView.builder(
    itemCount: demos.length,
    itemBuilder: (BuildContext context, int index) {
      final Demo demo = demos[index];
      return ListTile(
        dense: true,
        selected: wide && index == selected,
        leading: SizedBox(width: 32, child: Text(demo.id)),
        title: Text(demo.title),
        onTap: () => wide ? _select(index) : _open(demo),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 900;
        if (!wide && _openLinkedDemo) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _open(demos[selected]);
          });
        }
        _openLinkedDemo = false;
        if (!wide) {
          return Scaffold(
            appBar: AppBar(title: const Text('plot_twist'), actions: const [PubLink()]),
            body: _list(context, wide: false),
          );
        }
        final Demo demo = demos[selected];
        return Scaffold(
          appBar: AppBar(
            title: Text('plot_twist  ·  ${demo.id} ${demo.title}'),
            actions: const [PubLink()],
          ),
          body: Row(
            children: <Widget>[
              SizedBox(width: 280, child: _list(context, wide: true)),
              const VerticalDivider(width: 1),
              Expanded(child: DemoPage(demo: demo, showAppBar: false)),
            ],
          ),
        );
      },
    );
  }
}
