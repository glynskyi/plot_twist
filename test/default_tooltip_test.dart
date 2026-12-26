import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

/// What the default tooltip writes: the place of the data in the first line,
/// and values as the scales they are on write them.
void main() {
  ChartData points(List<(double, double)> list) =>
      ChartData.generate(list.length, (int i) => list[i]);

  List<String> texts(WidgetTester tester) => tester
      .widgetList<Text>(find.descendant(of: find.byType(ChartTooltip), matching: find.byType(Text)))
      .map((Text t) => t.data!)
      .toList();

  Future<ChartController> pump(
    WidgetTester tester, {
    ChartScale x = const LinearScale(),
    ChartScale y = const LinearScale(range: FitDataRange(includeZero: true)),
    required List<Widget> children,
    ChartFocus? focus,
    Size size = const Size(400, 300),
    ChartLocaleData? locale,
    ChartTooltip tooltip = const ChartTooltip(),
    TextDirection direction = TextDirection.ltr,
  }) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    Widget chart = Chart(controller: c, x: x, y: y, children: <Widget>[...children, tooltip]);
    if (locale != null) chart = ChartLocale(data: locale, child: chart);
    await tester.pumpWidget(
      host(
        Directionality(textDirection: direction, child: chart),
        size: size,
      ),
    );
    c.focus.value = focus;
    await tester.pump();
    return c;
  }

  double at(int day, [int hour = 0, int minute = 0, int second = 0]) =>
      DateTime(2026, 1, day, hour, minute, second).chartValue;

  group('the title', () {
    testWidgets('is the date of a point on a time scale', (WidgetTester tester) async {
      final ChartData data = points(<(double, double)>[
        for (int d = 1; d <= 10; d++) (at(d), d * 10),
      ]);
      await pump(
        tester,
        x: const TimeScale(),
        children: <Widget>[LineSeries(data: data, label: 'Sales')],
        focus: ChartFocus(x: at(5)),
      );
      expect(texts(tester), <String>['Jan 5, 2026', 'Sales: ', '50']);
    });

    testWidgets('tells the time where the point has one or the window is short', (
      WidgetTester tester,
    ) async {
      Future<String> title(double from, double to, double point) async {
        await pump(
          tester,
          x: TimeScale(range: FixedRange(from, to)),
          children: <Widget>[
            LineSeries(data: points(<(double, double)>[(from, 1), (point, 2), (to, 1)])),
          ],
          focus: ChartFocus(x: point),
        );
        return texts(tester).first;
      }

      expect(await title(at(1), at(20), at(5)), 'Jan 5, 2026');
      expect(await title(at(1), at(20), at(5, 15, 30)), 'Jan 5, 2026 15:30');
      expect(await title(at(4, 12), at(5, 12), at(5)), 'Jan 5, 2026 00:00');
      expect(await title(at(5, 9), at(5, 9, 5), at(5, 9, 1, 7)), 'Jan 5, 2026 09:01:07');
    });

    testWidgets('follows the window while the chart is zoomed', (WidgetTester tester) async {
      final ChartData data = points(<(double, double)>[
        for (int d = 1; d <= 10; d++) (at(d), d * 10),
      ]);
      final ChartController c = await pump(
        tester,
        x: const TimeScale(limits: ChartLimits()),
        children: <Widget>[LineSeries(data: data)],
        focus: ChartFocus(x: at(5)),
      );
      expect(texts(tester).first, 'Jan 5, 2026');
      c.x.jumpTo(at(4, 20), at(5, 4));
      await tester.pump();
      expect(texts(tester).first, 'Jan 5, 2026 00:00');
      c.x.jumpTo(at(1), at(10));
      await tester.pump();
      expect(texts(tester).first, 'Jan 5, 2026');
    });

    testWidgets('reads the date in UTC on a scale or with ticks in UTC', (
      WidgetTester tester,
    ) async {
      final double noon = DateTime.utc(2026, 7, 5, 12).chartValue;
      final ChartData data = points(<(double, double)>[
        for (int d = -4; d <= 4; d++) (noon + d * 86400000, 1),
      ]);
      for (final ChartScale x in const <ChartScale>[
        TimeScale(utc: true),
        TimeScale(ticks: TimeTicks(utc: true)),
        LinearScale(ticks: TimeTicks(utc: true)),
      ]) {
        await pump(
          tester,
          x: x,
          children: <Widget>[LineSeries(data: data)],
          focus: ChartFocus(x: noon),
        );
        expect(texts(tester).first, 'Jul 5, 2026 12:00');
      }
    });

    testWidgets('is the category of a point on a band scale', (WidgetTester tester) async {
      final ChartData data = ChartData.fromValues(const <double>[3, 5, 4]);
      const List<String> names = <String>['Mon', 'Tue', 'Wed'];
      for (final ChartScale x in const <ChartScale>[
        BandScale(labels: names),
        BandScale(ticks: BandTicks(labels: names)),
        LinearScale(
          range: FixedRange(-0.5, 2.5),
          ticks: BandTicks(labels: names),
        ),
      ]) {
        await pump(
          tester,
          x: x,
          children: <Widget>[BarSeries(data: data, label: 'Rain')],
          focus: const ChartFocus(x: 1),
        );
        expect(texts(tester), <String>['Tue', 'Rain: ', '5']);
      }
      // Bars that lie have their categories on the other scale.
      await pump(
        tester,
        x: const LinearScale(range: FitDataRange(includeZero: true)),
        y: const BandScale(labels: names),
        children: <Widget>[BarSeries(data: data, direction: Axis.horizontal, label: 'Rain')],
        focus: const ChartFocus(x: 0, y: 2, mode: ChartHitMode.nearestY),
      );
      expect(texts(tester), <String>['Wed', 'Rain: ', '4']);
    });

    testWidgets('is left out where the place is a number without a name', (
      WidgetTester tester,
    ) async {
      final ChartData data = ChartData.fromValues(const <double>[3, 5, 4]);
      for (final ChartScale x in const <ChartScale>[
        LinearScale(range: FixedRange(-0.5, 2.5)),
        BandScale(),
        BandScale(labels: <String>['a']),
        BandScale(labels: <String>['a', '', 'c']),
      ]) {
        await pump(
          tester,
          x: x,
          children: <Widget>[LineSeries(data: data)],
          focus: const ChartFocus(x: 1),
        );
        expect(texts(tester), <String>['5'], reason: '$x');
      }
    });

    testWidgets('changes with the labels of the scale', (WidgetTester tester) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      final ChartData data = ChartData.fromValues(const <double>[3, 5, 4]);
      Widget chart(List<String> names) => host(
        Chart(
          controller: c,
          x: BandScale(labels: names),
          children: <Widget>[
            BarSeries(data: data),
            const ChartTooltip(),
          ],
        ),
      );
      await tester.pumpWidget(chart(<String>['a', 'b', 'c']));
      c.focus.value = const ChartFocus(x: 1);
      await tester.pump();
      expect(texts(tester), <String>['b', '5']);
      await tester.pumpWidget(chart(<String>['x', 'y', 'z']));
      expect(texts(tester), <String>['y', '5']);
    });

    testWidgets('names the row and the column of a heatmap', (WidgetTester tester) async {
      final ChartData cells = ChartData.fromColumns(<List<double>>[
        <double>[1, 2, 3],
        <double>[4, 5, 6],
      ]);
      const ChartFocus focus = ChartFocus(x: 1, y: 1, mode: ChartHitMode.nearest);
      await pump(
        tester,
        x: const BandScale(labels: <String>['9 h', '10 h', '11 h']),
        y: const BandScale(labels: <String>['Mon', 'Tue']),
        children: <Widget>[HeatmapSeries(data: cells)],
        focus: focus,
      );
      expect(texts(tester), <String>['Tue · 10 h', '5']);
      // The series names its rows as well.
      await pump(
        tester,
        x: const BandScale(labels: <String>['9 h', '10 h', '11 h']),
        y: const BandScale(labels: <String>['Mon', 'Tue']),
        children: <Widget>[
          HeatmapSeries(data: cells, labels: const <String>['Mon', 'Tue']),
        ],
        focus: focus,
      );
      expect(texts(tester), <String>['10 h', 'Tue: ', '5']);
    });

    testWidgets('names the category of a radar chart, and leaves a pie alone', (
      WidgetTester tester,
    ) async {
      Future<void> polar(ChartScale angle, Widget series, Offset at) async {
        await tester.pumpWidget(
          host(
            PolarChart(
              angle: angle,
              children: <Widget>[series, const ChartCrosshair.point(), const ChartTooltip()],
            ),
          ),
        );
        final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(mouse.hover(at));
        await tester.pump();
        await tester.sendEventToBinding(mouse.removePointer());
      }

      final ChartData data = ChartData.fromValues(const <double>[3, 5, 4]);
      await polar(
        const BandScale(labels: <String>['Speed', 'Range', 'Price']),
        RadarSeries(data: data, label: 'A'),
        const Offset(200, 40),
      );
      expect(texts(tester), <String>['Speed', 'A: ', '3']);
      await polar(
        const LinearScale(),
        PieSeries(data: data, labels: const <String>['x', 'y', 'z']),
        const Offset(240, 100),
      );
      expect(texts(tester), <String>['x: ', '3']);
    });

    testWidgets('of your own replaces it, or takes it away', (WidgetTester tester) async {
      final ChartData data = ChartData.fromValues(const <double>[3, 5, 4]);
      await pump(
        tester,
        x: const BandScale(labels: <String>['a', 'b', 'c']),
        children: <Widget>[BarSeries(data: data)],
        focus: const ChartFocus(x: 1),
        tooltip: ChartTooltip(title: (ChartHit hit) => 'Week ${hit.argument.round()}'),
      );
      expect(texts(tester), <String>['Week 1', '5']);
      await pump(
        tester,
        x: const BandScale(labels: <String>['a', 'b', 'c']),
        children: <Widget>[BarSeries(data: data)],
        focus: const ChartFocus(x: 1),
        tooltip: ChartTooltip(title: (ChartHit hit) => null),
      );
      expect(texts(tester), <String>['5']);
      expect(
        () => ChartTooltip(
          title: (ChartHit hit) => null,
          builder: (BuildContext context, List<ChartHit> hits) => const SizedBox(),
        ),
        throwsAssertionError,
      );
    });

    testWidgets('is there for a builder that asks for it', (WidgetTester tester) async {
      await pump(
        tester,
        x: const BandScale(labels: <String>['a', 'b', 'c']),
        children: <Widget>[
          BarSeries(data: ChartData.fromValues(const <double>[3, 5, 4])),
        ],
        focus: const ChartFocus(x: 1),
        tooltip: ChartTooltip(
          builder: (BuildContext context, List<ChartHit> hits) => Column(
            children: <Widget>[
              ChartTooltip.defaultBuilder(context, hits),
              ChartTooltip.defaultBuilder(
                context,
                hits,
                title: '<${ChartTooltip.defaultTitle(context, hits.first)}>',
              ),
            ],
          ),
        ),
      );
      expect(texts(tester), <String>['5', '<b>', '5']);
    });
  });

  group('a line', () {
    testWidgets('that stands for another place says so', (WidgetTester tester) async {
      Future<void> show(ChartTooltip tooltip) => pump(
        tester,
        x: const BandScale(labels: <String>['Jan', 'Feb', 'Mar', 'Apr']),
        children: <Widget>[
          LineSeries(data: ChartData.fromValues(const <double>[3, 5, 4, 6]), label: 'North'),
          LineSeries(data: points(const <(double, double)>[(0, 8), (1, 9)]), label: 'South'),
        ],
        focus: const ChartFocus(x: 3),
        tooltip: tooltip,
      );
      await show(const ChartTooltip());
      expect(texts(tester), <String>['Apr', 'North: ', '6', 'South: ', '9 (Feb)']);
      await show(ChartTooltip(title: (ChartHit hit) => 'April'));
      expect(texts(tester), <String>['April', 'North: ', '6', 'South: ', '9']);
    });

    testWidgets('writes a value on a time scale as a date', (WidgetTester tester) async {
      final ChartData spans = ChartData.fromColumns(<List<double>>[
        <double>[at(8), at(5, 17), at(20, 12)],
        <double>[at(5), at(5, 9), at(18)],
      ]);
      Future<List<String>> row(double lane) async {
        await pump(
          tester,
          x: const TimeScale(),
          y: const BandScale(labels: <String>['Design', 'Build', 'Test']),
          children: <Widget>[
            BarSeries(data: spans, baseColumn: 1, direction: Axis.horizontal, label: 'Plan'),
          ],
          focus: ChartFocus(x: 0, y: lane, mode: ChartHitMode.nearestY),
        );
        return texts(tester);
      }

      expect(await row(0), <String>['Design', 'Plan: ', 'Jan 5, 2026 – Jan 8, 2026']);
      expect(await row(1), <String>['Build', 'Plan: ', 'Jan 5, 2026 09:00 – 17:00']);
      expect(await row(2), <String>['Test', 'Plan: ', 'Jan 18, 2026 – Jan 20, 2026 12:00']);
    });

    testWidgets('writes a value on a band scale by its name', (WidgetTester tester) async {
      await pump(
        tester,
        y: const BandScale(labels: <String>['low', 'medium', 'high']),
        children: <Widget>[
          ScatterSeries(data: ChartData.fromValues(const <double>[0, 2, 1.5]), label: 'Risk'),
        ],
        focus: const ChartFocus(x: 1),
      );
      expect(texts(tester), <String>['Risk: ', 'high']);
      await pump(
        tester,
        y: const BandScale(labels: <String>['low', 'medium', 'high']),
        children: <Widget>[
          ScatterSeries(data: ChartData.fromValues(const <double>[0, 2, 1.5]), label: 'Risk'),
        ],
        focus: const ChartFocus(x: 2),
      );
      expect(texts(tester), <String>['Risk: ', '1.50']);
    });

    testWidgets('groups the digits as the axis beside it does', (WidgetTester tester) async {
      final ChartData data = ChartData.fromValues(const <double>[4200, 31500, 900]);
      final ChartController c = await pump(
        tester,
        y: const LinearScale(range: FitDataRange(includeZero: true), limits: ChartLimits()),
        children: <Widget>[BarSeries(data: data)],
        focus: const ChartFocus(x: 0),
      );
      expect(texts(tester), <String>['4,200']);
      c.y.jumpTo(0, 5000);
      await tester.pump();
      expect(texts(tester), <String>['4200']);
    });

    testWidgets('and the title follow the locale of the app', (WidgetTester tester) async {
      await pump(
        tester,
        x: const TimeScale(),
        children: <Widget>[
          LineSeries(data: points(<(double, double)>[(at(1), 1234.5), (at(9), 99999)])),
        ],
        focus: ChartFocus(x: at(1)),
        locale: const ChartLocaleData.symbols(decimal: ',', group: '.', dayFirst: true),
      );
      expect(texts(tester), <String>['1 Jan 2026', '1.234,5']);
    });
  });

  group('the content', () {
    testWidgets('fits into a small plot', (WidgetTester tester) async {
      for (final double width in <double>[30, 40, 70, 120]) {
        await pump(
          tester,
          x: const BandScale(labels: <String>['A category with a long name', 'b']),
          children: <Widget>[
            BarSeries(
              data: ChartData.fromValues(const <double>[1234567, 2]),
              label: 'A series with a long name',
            ),
          ],
          focus: const ChartFocus(x: 0),
          size: Size(width, 40),
        );
        expect(tester.takeException(), isNull, reason: '$width wide');
      }
    });

    testWidgets('reads from right to left', (WidgetTester tester) async {
      await pump(
        tester,
        x: const BandScale(labels: <String>['a', 'b', 'c']),
        children: <Widget>[
          BarSeries(data: ChartData.fromValues(const <double>[3, 5, 4]), label: 'Rain'),
        ],
        focus: const ChartFocus(x: 1),
        direction: TextDirection.rtl,
      );
      expect(texts(tester), <String>['b', 'Rain: ', '5']);
      final Rect name = tester.getRect(find.text('Rain: '));
      final Rect value = tester.getRect(find.text('5'));
      expect(value.right, lessThanOrEqualTo(name.left));
      expect(tester.getRect(find.text('b')).right, greaterThan(name.right));
    });

    // A second scroll view on the controller of the page breaks its scroll bar.
    testWidgets('leaves the scroll controller of the page alone', (WidgetTester tester) async {
      final ScrollController page = ScrollController();
      addTearDown(page.dispose);
      for (final Widget chart in <Widget>[
        Chart(
          children: <Widget>[
            LineSeries(data: ChartData.fromValues(const <double>[1, 2, 3])),
            const ChartCrosshair(),
            const ChartTooltip(),
          ],
        ),
        const JsonChart(<String, Object?>{
          'series': <Object?>[
            <String, Object?>{
              'type': 'line',
              'data': <num>[1, 2, 3],
            },
          ],
        }),
      ]) {
        await tester.pumpWidget(
          host(
            PrimaryScrollController(
              controller: page,
              child: Column(
                children: <Widget>[
                  SizedBox(height: 150, child: chart),
                  Expanded(child: ListView(children: const <Widget>[SizedBox(height: 1000)])),
                ],
              ),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.tapAt(const Offset(200, 60));
        await tester.pump();
        expect(find.byType(ChartTooltip), findsOneWidget);
        expect(texts(tester).last, '2');
        expect(page.positions, hasLength(1));
      }
    }, variant: TargetPlatformVariant.mobile());

    testWidgets('is not built again while the chart is panned', (WidgetTester tester) async {
      int titles = 0;
      final ChartController c = await pump(
        tester,
        x: const TimeScale(limits: ChartLimits()),
        children: <Widget>[
          LineSeries(
            data: points(<(double, double)>[for (int d = 1; d <= 20; d++) (at(d), d * 1)]),
          ),
        ],
        focus: ChartFocus(x: at(10)),
        tooltip: ChartTooltip(
          title: (ChartHit hit) {
            titles++;
            return 'x';
          },
        ),
      );
      final int before = titles;
      for (int i = 0; i < 10; i++) {
        c.panByPixels(const Offset(4, 0), yScale: null);
        await tester.pump();
      }
      expect(titles, before);
    });
  });

  group('a tooltip whose data left the plot', () {
    testWidgets('is hidden, and comes back with it', (WidgetTester tester) async {
      for (final ChartTooltip tooltip in <ChartTooltip>[
        const ChartTooltip(),
        ChartTooltip(builder: (BuildContext context, List<ChartHit> hits) => const Text('own')),
      ]) {
        final ChartController c = await pump(
          tester,
          x: const LinearScale(range: FixedRange(0, 10), limits: ChartLimits()),
          children: <Widget>[
            LineSeries(data: ChartData.generate(40, (int i) => (i - 10, i * 1.0))),
          ],
          focus: const ChartFocus(x: 5),
          tooltip: tooltip,
        );
        expect(texts(tester), hasLength(1));
        c.x.jumpTo(7, 17);
        await tester.pump();
        expect(texts(tester), isEmpty);
        c.x.jumpTo(-7, 3);
        await tester.pump();
        expect(texts(tester), isEmpty);
        c.x.jumpTo(0, 10);
        await tester.pump();
        expect(texts(tester), hasLength(1));
      }
    });

    testWidgets('stays while a pointer at the edge would still pick it', (
      WidgetTester tester,
    ) async {
      final ChartController c = await pump(
        tester,
        x: const BandScale(limits: ChartLimits(), labels: <String>['a', 'b', 'c', 'd']),
        children: <Widget>[
          BarSeries(data: ChartData.fromValues(const <double>[3, 5, 4, 2])),
        ],
        focus: const ChartFocus(x: 1),
      );
      // The middle of the bar is out of sight, but a part of it is not.
      c.x.jumpTo(1.2, 3.5);
      await tester.pump();
      expect(texts(tester), <String>['b', '5']);
      c.x.jumpTo(1.7, 3.5);
      await tester.pump();
      expect(texts(tester), isEmpty);
    });

    testWidgets('is hidden along both axes where the point is picked by position', (
      WidgetTester tester,
    ) async {
      final ChartController c = await pump(
        tester,
        x: const LinearScale(range: FixedRange(0, 10), limits: ChartLimits()),
        y: const LinearScale(range: FixedRange(0, 10), limits: ChartLimits()),
        children: <Widget>[
          ScatterSeries(data: points(const <(double, double)>[(2, 2), (5, 5), (8, 8)])),
        ],
        focus: const ChartFocus(x: 5, y: 5, mode: ChartHitMode.nearest),
      );
      expect(texts(tester), <String>['5']);
      c.y.jumpTo(6, 16);
      await tester.pump();
      expect(texts(tester), isEmpty);
      // Along x, the value may lie above the plot.
      c.focus.value = const ChartFocus(x: 5);
      await tester.pump();
      expect(texts(tester), <String>['5']);
    });
  });
}
