import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:plot_twist/plot_twist.dart';

import '../example/quick_start.dart' as quick_start;
import 'test_utils.dart';

// The code samples of README.md, compiled and run. The last test fails when a
// sample drifts from the standalone quick start or the code in this file.

/// What a price feed delivers for one period.
typedef Bar = ({DateTime time, double open, double high, double low, double close});

class CandleChart extends StatelessWidget {
  const CandleChart({super.key, required this.candles});

  /// One row per candle, with four value columns: open, high, low, close.
  final ChartData candles;

  @override
  Widget build(BuildContext context) {
    return Chart(
      x: const .time(),
      y: const .linear(range: .fitVisible()),
      right: const <Widget>[ChartAxis()],
      bottom: const <Widget>[ChartAxis()],
      children: <Widget>[
        const ChartGrid(),
        CandlestickSeries(data: candles, label: 'ACME'),
        const ChartPanZoom(),
        const ChartCrosshair(),
        ChartTooltip(
          builder: (BuildContext context, List<ChartHit> hits) {
            final ChartCandle c = hits.first.datum! as ChartCandle;
            return Text('O ${c.open}  H ${c.high}  L ${c.low}  C ${c.close}');
          },
        ),
      ],
    );
  }
}

class Dot extends StatelessWidget {
  const Dot({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(width: 10, height: 10);
}

/// Lollipops: a stem from zero to each value, with a dot on top.
class LollipopPainter extends ChartSeriesPainter {
  const LollipopPainter(this.rows, this.color) : super(data: rows);

  final ChartData rows;
  final Color color;

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (int i = 0; i < rows.length; i++) {
      final Offset top = view.toPixel(rows.x(i), rows.y(i));
      context.canvas
        ..drawLine(view.toPixel(rows.x(i), 0), top, paint)
        ..drawCircle(top, 4, paint);
    }
  }

  // Feeds automatic ranges.
  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) =>
      rows.isEmpty ? null : ChartDataBounds(x: rows.xExtent, y: rows.valueExtent()!.include(0));

  // Feeds tooltips and the crosshair.
  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    if (rows.isEmpty) return;
    final int i = rows.nearestIndex(query.view.x.toValue(query.position.dx));
    final Offset p = query.view.toPixel(rows.x(i), rows.y(i));
    final double distance = (p - query.position).distance;
    if (distance > query.maxDistance) return;
    hits.add(ChartHit(x: rows.x(i), y: rows.y(i), position: p, distance: distance, index: i));
  }

  @override
  bool shouldRepaint(LollipopPainter oldDelegate) =>
      oldDelegate.rows != rows || oldDelegate.color != color;
}

/// A row of a table of stocks, for the treemap and the sparklines.
typedef Stock = ({
  String name,
  String sector,
  double worth,
  List<double> lastMonth,
  List<double> dailyChanges,
});

/// A task of a project plan, for the timeline.
typedef Task = ({int lane, String name, DateTime start, DateTime end});

// Stand-ins for the Material classes the theme sample reads: the package does
// not import Material, and neither do its tests.
class ColorScheme {
  const ColorScheme({
    required this.primary,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.inverseSurface,
    required this.onInverseSurface,
  });

  final Color primary;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color inverseSurface;
  final Color onInverseSurface;
}

class TextTheme {
  const TextTheme({this.bodySmall});

  final TextStyle? bodySmall;
}

class ThemeData {
  const ThemeData({required this.colorScheme, required this.textTheme});

  final ColorScheme colorScheme;
  final TextTheme textTheme;
}

ChartThemeData chartThemeOf(ThemeData theme) {
  final ColorScheme scheme = theme.colorScheme;
  return ChartThemeData.fromColors(
    foreground: scheme.onSurface,
    labelColor: scheme.onSurfaceVariant,
    axisColor: scheme.outline,
    gridColor: scheme.outlineVariant,
    seed: scheme.primary, // the series get colours that start from it
    tooltipColor: scheme.inverseSurface,
    tooltipForeground: scheme.onInverseSurface,
    textStyle: theme.textTheme.bodySmall,
  );
}

void main() {
  testWidgets('the standalone pub.dev example starts with eight daily prices', (
    WidgetTester tester,
  ) async {
    quick_start.main();
    await tester.pumpAndSettle();
    final LineSeries series = tester.widget<LineSeries>(find.byType(LineSeries));
    expect(series.data.length, 8);
    expect(series.data.x(7), DateTime.utc(2026, 1, 8).chartValue);
    // Tick labels share the chart's semantics node.
    expect(find.bySemanticsLabel(RegExp('^Daily closing prices')), findsOneWidget);
    expect(find.byType(ChartAxis), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick start: pans, and Y follows the visible window', (WidgetTester tester) async {
    final double day0 = DateTime.utc(2026).chartValue;
    final ChartData prices = ChartData.generate(200, (int i) => (day0 + i * 86400e3, i.toDouble()));
    await tester.pumpWidget(host(quick_start.priceChart(prices)));
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    expect(chart.view!.x.min, day0);
    expect(chart.view!.y.max, greaterThanOrEqualTo(199));

    await tester.sendEventToBinding(const PointerAddedEvent(position: Offset(200, 100)));
    await tester.sendEventToBinding(
      const PointerScrollEvent(position: Offset(200, 100), scrollDelta: Offset(0, -400)),
    );
    await tester.pump();
    final double zoomedSpan = chart.view!.x.max - chart.view!.x.min;
    expect(zoomedSpan, lessThan(199 * 86400e3));
    // Values grow with time, so a narrower window has a lower maximum.
    expect(chart.view!.y.max, lessThan(199));

    final double before = chart.view!.x.min;
    await tester.dragFrom(const Offset(200, 100), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(chart.view!.x.min, lessThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick start: a tap shows the date and the value of a price', (
    WidgetTester tester,
  ) async {
    quick_start.main();
    await tester.pumpAndSettle();
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
    final double x = chart.view!.x.toPixel(DateTime.utc(2026, 1, 4).chartValue);
    await tester.tapAt(plot + Offset(x, 40));
    await tester.pump();
    expect(
      tester
          .widgetList<Text>(
            find.descendant(of: find.byType(ChartTooltip), matching: find.byType(Text)),
          )
          .map((Text text) => text.data),
      <String>['Jan 4, 2026', 'Price: ', '48'],
    );
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('the room temperature rises two degrees above the target band', (tester) async {
    final ChartData room = ChartData.fromValues([19, 16, 23, 26, 22]);
    addTearDown(room.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          left: const [ChartAxis()],
          children: [
            const ChartReferenceBand.y(
              18,
              24,
              color: Color(0x3022C55E),
              borderColor: Color(0xFF008059),
              dash: [6, 4],
              label: Text('Comfort zone'),
              includeInRange: true,
            ),
            LineSeries(data: room, pointRadius: 3),
          ],
        ),
      ),
    );
    final ChartReferenceBand band = tester.widget(find.byType(ChartReferenceBand));
    expect(room.y(3) - band.to, 2);
    expect(find.text('Comfort zone'), findsOneWidget);
  });

  testWidgets('the crossing dot stays on the Y axis while the chart scrolls', (
    WidgetTester tester,
  ) async {
    final ChartData temperature = ChartData.generate(11, (int i) => (i.toDouble(), 2.0 * i));
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          y: const .linear(range: .fitVisible()),
          left: const <Widget>[ChartAxis()],
          children: <Widget>[
            LineSeries(id: 'temp', data: temperature),
            const ChartPanZoom(),
            ChartPositioned.resolve(
              // Runs in layout on every view change. The dot itself is never rebuilt.
              position: (ChartView view) {
                final double? y = chart.seriesById('temp')?.valueAt(view.x.min);
                return y == null ? null : view.toPixel(view.x.min, y);
              },
              overflow: .visible, // paint over the axis line
              child: const Dot(),
            ),
          ],
        ),
      ),
    );
    double axisLine() => tester.getTopRight(find.byType(ChartAxis)).dx;
    Offset dot() => tester.getCenter(find.byType(Dot));
    expect(dot().dx, moreOrLessEquals(axisLine()));
    expect(dot().dy, moreOrLessEquals(chart.view!.y.toPixel(0)));

    // The new window has longer labels, so the axis gets wider: the dot follows it.
    final double before = axisLine();
    chart.x.jumpTo(2.5, 8);
    await tester.pump();
    expect(axisLine(), greaterThan(before));
    expect(dot().dx, moreOrLessEquals(axisLine()));
    // Between two rows: the value is read off the drawn line.
    expect(dot().dy, moreOrLessEquals(chart.view!.y.toPixel(5)));

    chart.x.jumpTo(20, 30);
    await tester.pump();
    expect(chart.seriesById('temp')!.valueAt(20), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a custom series gets automatic ranges and hit testing', (WidgetTester tester) async {
    final ChartData steps = ChartData.fromXY(<double>[0, 1, 2, 3], <double>[40, 90, 60, 75]);
    const Color color = Color(0xFF4E79A7);
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          children: <Widget>[
            // In a chart:
            ChartPaint(
              id: 'steps',
              label: 'Steps',
              color: color,
              painter: LollipopPainter(steps, color),
            ),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    // The stems start at zero, which no row contains.
    expect(chart.view!.y.min, lessThanOrEqualTo(0));
    expect(chart.view!.y.max, greaterThanOrEqualTo(90));
    final ChartHit hit = chart.hitsAt(1.2).single;
    expect((hit.index, hit.y, hit.series?.label), (1, 90, 'Steps'));

    steps.add(4, 300);
    await tester.pump();
    expect(chart.view!.y.max, greaterThanOrEqualTo(300));
  });

  testWidgets('the daily value, SMA and EMA share a tooltip', (WidgetTester tester) async {
    final ChartData readings = ChartData.fromValues(<double>[1, 2, 3, 4, 5, 6, 7, 8]);
    await tester.pumpWidget(
      host(
        Chart(
          children: <Widget>[
            LineSeries(data: readings, label: 'Daily'),
            LineSeries(data: readings, movingAverage: 7, label: 'SMA 7'),
            LineSeries(data: readings, exponentialMovingAverage: 7, label: 'EMA 7'),
            const ChartCrosshair(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    final ChartController chart = ChartScope.of(
      tester.element(find.byType(ChartCrosshair)),
    ).controller;
    expect(chart.hitsAt(5), hasLength(1));
    expect(chart.hitsAt(6).map((hit) => hit.value), unorderedEquals(<double>[7, 4, 4]));
    readings.add(8, 37);
    await tester.pump();
    expect(chart.hitsAt(8).map((hit) => hit.value), unorderedEquals(<double>[37, 10, 13]));
    expect(tester.takeException(), isNull);
  });

  testWidgets('candlesticks: Y fits the visible candles and the tooltip shows four prices', (
    WidgetTester tester,
  ) async {
    final List<Bar> bars = <Bar>[
      for (int i = 0; i < 30; i++)
        (
          time: DateTime.utc(2026, 1, 1 + i),
          open: 100.0 + i,
          high: 103.0 + i,
          low: 99.0 + i,
          close: 102.0 + i,
        ),
    ];
    final double price = 135, time = DateTime.utc(2026, 1, 31).chartValue;
    final double open = 135, high = 136, low = 134, close = 134.5;

    final ChartData candles = ChartData.from<Bar>(
      bars,
      x: (b) => b.time.chartValue,
      y: (b) => b.open,
      more: [(b) => b.high, (b) => b.low, (b) => b.close],
    );
    await tester.pumpWidget(host(CandleChart(candles: candles)));
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    // From the lowest low to the highest high, plus the policy's padding.
    expect(chart.view!.y.min, inInclusiveRange(95, 99));
    expect(chart.view!.y.max, inInclusiveRange(132, 136));

    chart.focus.value = ChartFocus(x: candles.x(10));
    await tester.pump();
    expect(find.text('O 110.0  H 113.0  L 109.0  C 112.0'), findsOneWidget);

    candles.setValue(candles.length - 1, price, column: 3); // the last candle is still trading
    candles.addRow(time, <double>[open, high, low, close]); // the next candle opens
    await tester.pump();
    final ChartHit last = chart.hitsAt(time).single;
    expect(last.datum, const ChartCandle(open: 135, high: 136, low: 134, close: 134.5));
    expect(chart.hitsAt(candles.x(29)).single.y, 135);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bars: side by side in a group', (WidgetTester tester) async {
    final ChartData online = ChartData.fromValues(<double>[30, 45, 40, 60]);
    final ChartData retail = ChartData.fromValues(<double>[50, 40, 55, 45]);
    await tester.pumpWidget(
      host(
        Chart(
          x: const BandScale(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
          y: const LinearScale(range: FitDataRange(includeZero: true, padding: 0.1)),
          left: const <Widget>[ChartAxis()],
          bottom: const <Widget>[ChartAxis()],
          children: <Widget>[
            BarGroup(
              width: const BarWidth(min: 6, max: 24),
              gap: 4,
              children: <Widget>[
                BarSeries(data: online, label: 'Online'),
                BarSeries(data: retail, label: 'Retail'),
              ],
            ),
            const ChartCrosshair(),
            const ChartTooltip(), // Q2, and the value of each series
          ],
        ),
      ),
    );
    final ChartController chart = ChartScope.of(tester.element(find.byType(BarGroup))).controller;
    expect(chart.hitsAt(1).map((hit) => hit.rect!.width), everyElement(closeTo(24, 0.001)));
    final Offset plot = tester.getTopLeft(find.byType(BarGroup));
    await tester.tapAt(plot + Offset(chart.view!.x.toPixel(1.2), 100));
    await tester.pump();
    expect(
      tester
          .widgetList<Text>(
            find.descendant(of: find.byType(ChartTooltip), matching: find.byType(Text)),
          )
          .map((Text text) => text.data),
      <String>['Q2', 'Online: ', '45', 'Retail: ', '40'],
    );
  });

  testWidgets('100% stacked bars retain orders and show the share at each month', (
    WidgetTester tester,
  ) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    final ChartData online = ChartData.fromValues(<double>[30, 60, 10]);
    final ChartData retail = ChartData.fromValues(<double>[20, 40, 30]);
    final List<ChartData> shares = ChartData.stacked(<ChartData>[online, retail], percent: true);

    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          x: const BandScale(labels: <String>['Jan', 'Feb', 'Mar']),
          y: const LinearScale(range: FixedRange(0, 100)),
          left: <Widget>[ChartAxis(format: (ChartTick tick) => '${tick.label}%')],
          bottom: const <Widget>[ChartAxis()],
          children: <Widget>[
            BarSeries(data: shares[0], baseColumn: 1, label: 'Web'),
            BarSeries(data: shares[1], baseColumn: 1, label: 'Store'),
            const ChartDataLabels(position: ChartDataLabelPosition.center),
            const ChartCrosshair(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    expect(shares[0].shareAt(0), (value: 30.0, percent: 60.0));
    expect(shares[0].shareAt(1), (value: 60.0, percent: 60.0));
    chart.focus.value = const ChartFocus(x: 0);
    await tester.pump();
    expect(find.text('30 (60%)'), findsOneWidget);
    expect(find.text('20 (40%)'), findsOneWidget);
  });

  testWidgets('bars: lying, stacked, labelled, with a legend', (WidgetTester tester) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    final ChartData online = ChartData.fromValues(<double>[30, 45, 40, 60]);
    final ChartData retail = ChartData.fromValues(<double>[50, 40, 55, 45]);

    final List<ChartData> layers = ChartData.stacked(<ChartData>[online, retail]);

    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          x: const LinearScale(range: FitDataRange(includeZero: true, padding: 0.1)),
          y: const BandScale(labels: <String>['Q1', 'Q2', 'Q3', 'Q4'], reversed: true),
          left: const <Widget>[ChartAxis()],
          top: const <Widget>[ChartLegend()],
          children: <Widget>[
            for (final (int i, String name) in <String>['Online', 'Retail'].indexed)
              BarSeries(
                data: layers[i],
                baseColumn: 1, // where the layer below ends
                direction: Axis.horizontal,
                label: name,
              ),
            // The size of every layer, written in its middle.
            ChartDataLabels(
              position: ChartDataLabelPosition.center,
              format: (ChartHit mark) => '${(mark.value - mark.base!).round()}',
            ),
            const ChartCrosshair(mode: ChartHitMode.nearestY), // picks a row
            const ChartTooltip(),
          ],
        ),
      ),
    );
    // One frame: the legend is complete, in the colours of the palette.
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Retail'), findsOneWidget);
    expect(find.text('Q1'), findsOneWidget);
    expect(chart.series[1].color!.toARGB32(), ChartThemeData.defaultPalette[1].toARGB32());
    // The values run along x, from zero to the longest stack with its padding.
    expect(chart.x.range.min, 0);
    expect(chart.x.range.max, closeTo(105 * 1.1, 1e-9));
    expect(chart.y.range, const ChartRange(-0.5, 3.5));

    // Q1 is the first row, at the top: 30 online, then 50 retail up to 80.
    final ChartView view = chart.view!;
    final List<ChartHit> row = chart.hitTest(
      Offset(view.size.width - 5, view.y.toPixel(0)),
      mode: ChartHitMode.nearestY,
    );
    expect(view.y.toPixel(0), lessThan(view.y.toPixel(3)));
    expect(row.map((ChartHit hit) => (hit.series?.label, hit.value, hit.base)), <Object>{
      ('Online', 30.0, 0.0),
      ('Retail', 80.0, 30.0),
    });

    // Eight layers, eight labels.
    final TestRecordingCanvas canvas = TestRecordingCanvas();
    tester
        .renderObject(
          find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
        )
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    expect(
      canvas.invocations.where((RecordedInvocation i) => i.invocation.memberName == #drawParagraph),
      hasLength(8),
    );

    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    final Offset plot = -view.chartRect.topLeft;
    await tester.sendEventToBinding(mouse.hover(plot + Offset(40, view.y.toPixel(2) + 3)));
    await tester.pump();
    expect(chart.focus.value?.y, 2);
    expect(find.text('Retail: '), findsOneWidget);
    // Each layer with its own size, not with the running total of 95.
    expect(find.text('40'), findsOneWidget);
    expect(find.text('55'), findsOneWidget);
    expect(find.text('95'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('data: rows can be added at both ends', () {
    final List<({DateTime time, double celsius})> readings = <({DateTime time, double celsius})>[
      for (int i = 0; i < 150; i++) (time: DateTime.utc(2026, 1, 1, i), celsius: 20 + i % 7),
    ];
    final double x = DateTime.utc(2026, 1, 8).chartValue, y = 21;
    final List<double> xs = <double>[DateTime.utc(2025, 12, 31, 22).chartValue];
    final List<double> ys = <double>[19];

    final ChartData data = ChartData.from(
      readings,
      x: (r) => r.time.chartValue,
      y: (r) => r.celsius,
    );
    data.add(x, y); // live data: one notification, no widget rebuild
    data.prependAll(xs, ys); // older history
    data.removeFirst(100); // keep a window

    expect(data.length, 52);
    expect(data.isSorted, isTrue);
    expect(data.x(data.length - 1), x);
    // Row ordinals are stable: one row was prepended, then 100 removed.
    expect(data.firstOrdinal, 99);
  });

  testWidgets('pie, gauge and radar', (WidgetTester tester) async {
    final ChartData spending = ChartData.fromValues(<double>[1200, 640, 310]);
    final ChartData modelA = ChartData.fromValues(<double>[8, 6, 7, 4]);
    final ChartData modelB = ChartData.fromValues(<double>[5, 9, 6, 8]);
    final ChartController pie = ChartController();
    final ChartController gauge = ChartController();
    final ChartController radar = ChartController();
    addTearDown(pie.dispose);
    addTearDown(gauge.dispose);
    addTearDown(radar.dispose);
    // The samples, each with a controller to look at it by.
    Widget controlled(PolarChart chart, ChartController controller) => Expanded(
      child: PolarChart(
        controller: controller,
        angle: chart.angle,
        radius: chart.radius,
        startAngle: chart.startAngle,
        sweepAngle: chart.sweepAngle,
        innerRadius: chart.innerRadius,
        margin: chart.margin,
        bottom: chart.bottom,
        children: chart.children,
      ),
    );

    await tester.pumpWidget(
      host(
        size: const Size(900, 320),
        Row(
          children: <Widget>[
            controlled(
              // A doughnut with a total in its hole.
              PolarChart(
                innerRadius: 0.6,
                bottom: const <Widget>[ChartLegend()],
                children: <Widget>[
                  PieSeries(data: spending, labels: const <String>['Rent', 'Food', 'Fun'], gap: 2),
                  const ChartDataLabels(position: ChartDataLabelPosition.center),
                  const Center(child: Text('2,150')),
                  const ChartCrosshair.point(), // follows the slice under the pointer
                  const ChartTooltip(),
                ],
              ),
              pie,
            ),
            controlled(
              // A gauge: 72 of 100 on three quarters of a circle.
              PolarChart(
                angle: const LinearScale(range: FixedRange(0, 100)),
                startAngle: 0.75 * math.pi,
                sweepAngle: 1.5 * math.pi,
                innerRadius: 0.8,
                children: <Widget>[
                  const RadialBarSeries.value(72, track: true, cap: StrokeCap.round),
                  const ChartPolarAxis.angle(inside: true),
                ],
              ),
              gauge,
            ),
            controlled(
              // A radar chart: the categories around, the values outwards.
              PolarChart(
                angle: const ChartScale.band(
                  labels: <String>['Speed', 'Range', 'Comfort', 'Price'],
                ),
                radius: const LinearScale(range: FixedRange(0, 10)),
                margin: const EdgeInsets.symmetric(horizontal: 72, vertical: 42),
                children: <Widget>[
                  const ChartPolarGrid(shape: ChartPolarGridShape.polygon),
                  const ChartPolarAxis.angle(
                    maxLabelWidth: 96,
                    labelFit: ChartLabelFit.shorten(maxLines: 2),
                  ),
                  RadarSeries(data: modelA, label: 'Model A'),
                  RadarSeries(data: modelB, label: 'Model B'),
                ],
              ),
              radar,
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    // The doughnut: a legend item per slice on the first frame, three slices
    // that fill the circle, and the widget in the hole.
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Fun'), findsOneWidget);
    expect(find.text('2,150'), findsOneWidget);
    expect(pie.view!.scale(kChartAngle).range, const ChartRange(0, 2150));
    final List<ChartHit> slices = <ChartHit>[];
    pie.series.single.visitMarks(pie.view!, (ChartHit mark) {
      slices.add(mark);
      return true;
    });
    expect(slices.map((ChartHit mark) => mark.label), <String>['Rent', 'Food', 'Fun']);
    expect(
      slices.fold<double>(0, (double sum, ChartHit mark) => sum + mark.sector!.sweepAngle),
      closeTo(2 * math.pi, 1e-9),
    );
    expect(slices.first.sector!.innerRadius, closeTo(slices.first.sector!.outerRadius * 0.6, 1e-9));
    // Pointing at the first slice names it.
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    final Offset piePlot = tester.getTopLeft(
      find.ancestor(of: find.byType(PieSeries), matching: find.byType(ChartStack)),
    );
    await tester.sendEventToBinding(mouse.hover(piePlot + slices.first.position));
    await tester.pump();
    expect(find.text('Rent: '), findsOneWidget);
    expect(find.text('1200'), findsWidgets);

    // The gauge: 72 hundredths of three quarters of a circle, from the lower left.
    final List<ChartHit> bars = <ChartHit>[];
    gauge.series.single.visitMarks(gauge.view!, (ChartHit mark) {
      bars.add(mark);
      return true;
    });
    expect(bars.single.value, 72);
    expect(bars.single.sector!.startAngle, closeTo(0.75 * math.pi, 1e-9));
    expect(bars.single.sector!.sweepAngle, closeTo(0.72 * 1.5 * math.pi, 1e-9));

    // The radar: two series in two colours, hit at the same category.
    expect(radar.series.map((ChartSeries series) => series.label), <String>['Model A', 'Model B']);
    expect(radar.series[1].color, ChartThemeData.defaultPalette[1]);
    final ChartView view = radar.view!;
    final List<ChartHit> range = radar.hitTest(
      Offset(view.size.width / 2 + 40, view.size.height / 2),
      mode: ChartHitMode.nearest,
    );
    expect(range.map((ChartHit hit) => hit.value).toSet(), <double>{6, 9});
  });

  testWidgets('leader lines, a dial, progress rings and a rose chart', (WidgetTester tester) async {
    final ChartData spending = ChartData.fromValues(<double>[1200, 640, 310]);
    final ChartData wind = ChartData.fromValues(<double>[4, 9, 6, 2]);
    double volume = 40;
    final List<ChartController> controllers = List<ChartController>.generate(
      4,
      (_) => ChartController(),
    );
    for (final ChartController controller in controllers) {
      addTearDown(controller.dispose);
    }
    // The samples, each with a controller to look at it by.
    Widget controlled(PolarChart chart, int index) => Expanded(
      child: PolarChart(
        controller: controllers[index],
        angle: chart.angle,
        radius: chart.radius,
        startAngle: chart.startAngle,
        sweepAngle: chart.sweepAngle,
        innerRadius: chart.innerRadius,
        margin: chart.margin,
        children: chart.children,
      ),
    );

    await tester.pumpWidget(
      host(
        size: const Size(1200, 320),
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) => Row(
            children: <Widget>[
              controlled(
                // A pie with its labels beside it, each joined to its slice by a line.
                PolarChart(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 72,
                    vertical: 24,
                  ), // room for the labels
                  children: <Widget>[
                    PieSeries(data: spending, labels: const <String>['Rent', 'Food', 'Fun']),
                    ChartDataLabels(
                      leader: const ChartLabelLeader(),
                      format: (ChartHit mark) => '${mark.label}\n${mark.value.round()}',
                    ),
                  ],
                ),
                0,
              ),
              controlled(
                // A dial: zones, a needle, and a drag or a tap that turns it.
                PolarChart(
                  angle: const LinearScale(range: FixedRange(0, 100)),
                  startAngle: 0.75 * math.pi,
                  sweepAngle: 1.5 * math.pi,
                  innerRadius: 0.85,
                  children: <Widget>[
                    const ChartPolarZones(
                      zones: <ChartPolarZone>[
                        ChartPolarZone(0, 60, Color(0xFF59A14F)),
                        ChartPolarZone(60, 85, Color(0xFFEDC948)),
                        ChartPolarZone(85, 100, Color(0xFFE15759)),
                      ],
                    ),
                    ChartNeedle(value: volume),
                    ChartPolarDrag(
                      value: volume,
                      onChanged: (double value) => setState(() => volume = value),
                    ),
                  ],
                ),
                1,
              ),
              controlled(
                // Progress rings: a number each.
                PolarChart(
                  angle: const LinearScale(range: FixedRange(0, 100)),
                  radius: const ChartScale.band(),
                  innerRadius: 0.4,
                  children: const <Widget>[
                    RadialBarSeries.value(
                      64,
                      at: 0,
                      label: 'Exercise',
                      track: true,
                      cap: StrokeCap.round,
                    ),
                    RadialBarSeries.value(
                      82,
                      at: 1,
                      label: 'Move',
                      track: true,
                      cap: StrokeCap.round,
                    ),
                  ],
                ),
                2,
              ),
              controlled(
                // A rose chart: a bar for each category, around the centre.
                PolarChart(
                  angle: const ChartScale.band(labels: <String>['N', 'E', 'S', 'W']),
                  children: <Widget>[
                    const ChartPolarGrid(),
                    RoseSeries(data: wind, gap: 2),
                  ],
                ),
                3,
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    // The pie: three labels of two lines beside the circle, each with a line.
    final TestRecordingCanvas labels = TestRecordingCanvas();
    tester
        .renderObject(
          find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
        )
        .paint(TestRecordingPaintingContext(labels), Offset.zero);
    final List<ui.Paragraph> texts = <ui.Paragraph>[
      for (final RecordedInvocation call in labels.invocations)
        if (call.invocation.memberName == #drawParagraph)
          call.invocation.positionalArguments[0] as ui.Paragraph,
    ];
    expect(texts, hasLength(3));
    expect(texts.every((ui.Paragraph text) => text.computeLineMetrics().length == 2), isTrue);
    expect(
      labels.invocations.where((RecordedInvocation c) => c.invocation.memberName == #drawPath),
      hasLength(3),
    );

    // The dial: a tap at twelve o'clock, half way round, sets the value, and
    // the needle points there.
    final ChartView dialView = controllers[1].view!;
    final ChartPolarView dial = const ChartPolar(
      startAngle: 0.75 * math.pi,
      sweepAngle: 1.5 * math.pi,
      innerRadius: 0.85,
    ).resolve(dialView);
    final Offset dialPlot = tester.getTopLeft(
      find.ancestor(of: find.byType(ChartNeedle), matching: find.byType(ChartStack)),
    );
    expect(tester.widget<ChartNeedle>(find.byType(ChartNeedle)).value, 40);
    await tester.tapAt(dialPlot + dial.pointAt(dial.angleOf(50), dial.radius * 0.5));
    await tester.pump();
    expect(volume, closeTo(50, 1e-6));
    expect(tester.widget<ChartNeedle>(find.byType(ChartNeedle)).value, closeTo(50, 1e-6));

    // The rings: two series, one number each.
    expect(controllers[2].series.map((ChartSeries series) => series.label), <String>[
      'Exercise',
      'Move',
    ]);
    expect(controllers[2].series.map((ChartSeries series) => series.bounds()!.x!.max), <double>[
      64,
      82,
    ]);

    // The rose: four bars around the centre, the longest to the east.
    final List<ChartHit> bars = <ChartHit>[];
    controllers[3].series.single.visitMarks(controllers[3].view!, (ChartHit mark) {
      bars.add(mark);
      return true;
    });
    expect(bars.map((ChartHit mark) => mark.value), <double>[4, 9, 6, 2]);
    expect(bars[1].sector!.middleAngle, closeTo(0, 1e-9), reason: 'three o\'clock');
    expect(bars[1].sector!.outerRadius, greaterThan(bars[0].sector!.outerRadius));
  });

  testWidgets('axis labels that fit: turned while they collide, level when they have room', (
    WidgetTester tester,
  ) async {
    const List<String> teams = <String>[
      'Payments', 'Onboarding', 'Notifications', 'Search', 'Checkout', 'Infrastructure', //
      'Identity', 'Analytics', 'Billing', 'Design system', 'Localisation', 'Docs', //
    ];
    final ChartData closed = ChartData.fromValues(<double>[
      48, 31, 22, 57, 64, 19, 73, 35, 14, 27, 41, 52, //
    ]);
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          // A band scale labels a band every 56 pixels; here every band has a tick.
          x: const BandScale(labels: teams, ticks: BandTicks(spacing: 1)),
          left: const <Widget>[ChartAxis()],
          bottom: const <Widget>[
            // Turned while they would collide, level again when they have room.
            ChartAxis(labelFit: ChartLabelFit.rotate()),
          ],
          children: <Widget>[
            BarSeries(data: closed),
            const ChartPanZoom(),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // Every name is painted where it can be hit, and none is level: its end
    // is higher than its start, and under its bar.
    Offset corner(String team, Alignment at) {
      final RenderBox box = tester.renderObject(find.text(team));
      return box.localToGlobal(at.alongSize(box.size));
    }

    final Offset plot = -chart.view!.chartRect.topLeft;
    for (final (int i, String team) in teams.indexed) {
      expect(find.text(team).hitTestable(), findsOneWidget, reason: team);
      expect(
        corner(team, Alignment.centerRight).dy,
        lessThan(corner(team, Alignment.centerLeft).dy),
      );
      expect(
        corner(team, Alignment.centerRight).dx,
        moreOrLessEquals(plot.dx + chart.view!.x.toPixel(i.toDouble()), epsilon: 0.01),
      );
    }
    final double turned = tester.getSize(find.byType(ChartAxis).last).height;

    // Zoomed in on two bars, the names have room and lie level.
    chart.scale(kChartX).jumpTo(-0.5, 1.5);
    await tester.pump();
    expect(
      corner('Onboarding', Alignment.centerRight).dy,
      corner('Onboarding', Alignment.centerLeft).dy,
    );
    expect(tester.getSize(find.byType(ChartAxis).last).height, lessThan(turned));
  });

  testWidgets('heatmaps: a table of cells, and a calendar', (WidgetTester tester) async {
    const List<String> weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final List<List<double>> visitsByWeekday = <List<double>>[
      for (int day = 0; day < 7; day++)
        <double>[for (int hour = 0; hour < 6; hour++) day * 10.0 + hour],
    ];
    final ChartController week = ChartController();
    addTearDown(week.dispose);

    // One list per weekday, with a value for each hour.
    final ChartData visits = ChartData.fromColumns(visitsByWeekday);

    await tester.pumpWidget(
      host(
        Chart(
          controller: week,
          x: const BandScale(),
          y: const BandScale(labels: weekdays, reversed: true),
          left: const <Widget>[ChartAxis()],
          bottom: const <Widget>[ChartAxis(), ChartLegend()],
          children: <Widget>[
            HeatmapSeries(data: visits, labels: weekdays, steps: 5, gap: 2),
            const ChartDataLabels(position: ChartDataLabelPosition.center),
            const ChartCrosshair.point(), // picks the cell under the pointer
            const ChartTooltip(),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // Six hours along x, seven days along y with Monday on top.
    expect(week.x.range, const ChartRange(-0.5, 5.5));
    expect(week.y.range, const ChartRange(-0.5, 6.5));
    expect(week.view!.y.toPixel(0), lessThan(week.view!.y.toPixel(6)));
    // The legend lists the five bands of the values, 0 to 65.
    expect(find.text('0 – 13'), findsOneWidget);
    expect(find.text('52 – 65'), findsOneWidget);
    // 42 cells, each with its value written in it.
    final TestRecordingCanvas canvas = TestRecordingCanvas();
    tester
        .renderObject(
          find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
        )
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    expect(
      canvas.invocations.where((RecordedInvocation i) => i.invocation.memberName == #drawParagraph),
      hasLength(42),
    );
    // Pointing at Wednesday, hour 4.
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    final Offset plot = -week.view!.chartRect.topLeft;
    await tester.sendEventToBinding(
      mouse.hover(plot + Offset(week.view!.x.toPixel(4), week.view!.y.toPixel(2))),
    );
    await tester.pump();
    expect(find.text('Wed: '), findsOneWidget);
    expect(find.text('24'), findsWidgets);
    expect(week.hitsFor(week.focus.value!).single.value, 24);

    // A calendar: March 2026, which begins on a Sunday.
    final Map<DateTime, double> commitsByDay = <DateTime, double>{
      for (int day = 1; day <= 31; day++) DateTime(2026, 3, day): day.toDouble(),
    };
    final ChartController year = ChartController();
    addTearDown(year.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: year,
          x: const TimeScale(utc: true), // writes the months above the weeks
          y: const BandScale(labels: weekdays, reversed: true),
          left: const <Widget>[ChartAxis()],
          top: const <Widget>[ChartAxis()],
          children: <Widget>[
            HeatmapSeries(
              data: ChartData.calendar(commitsByDay),
              step: ChartData.millisecondsPerWeek,
              gap: 3,
              cornerRadius: 2,
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // Six weeks, from Monday 23 February to Sunday 5 April.
    final ChartRange weeks = year.x.range;
    DateTime at(double x) => DateTime.fromMillisecondsSinceEpoch(x.round(), isUtc: true);
    expect(at(weeks.min), DateTime.utc(2026, 2, 23));
    expect(at(weeks.max), DateTime.utc(2026, 4, 6));
    // The first week has one day of the month, its Sunday.
    final ChartView view = year.view!;
    final double first = weeks.min + ChartData.millisecondsPerWeek / 2;
    Offset cell(double week, int day) =>
        Offset(view.x.toPixel(week), view.y.toPixel(day.toDouble()));
    expect(year.hitTest(cell(first, 5), mode: ChartHitMode.nearest, maxDistance: 1), isEmpty);
    final ChartHit hit = year.hitTest(cell(first, 6), mode: ChartHitMode.nearest).single;
    expect(hit.value, 1);
    expect(ChartData.calendarDay(hit.x, hit.y.round()), DateTime.utc(2026, 3));
  });

  testWidgets('charts from JSON: the description is drawn, and its problems are lines', (
    WidgetTester tester,
  ) async {
    // The first JSON block of the section.
    final String readme = File('README.md').readAsStringSync();
    final String section = readme.substring(readme.indexOf('## Charts from JSON'));
    Object answer = RegExp(r'```json\n(.*?)```', dotAll: true).firstMatch(section)![1]!;
    String? sent;
    void reply(String text) => sent = text;

    await tester.pumpWidget(
      host(
        Center(
          child:
              // `answer` is the JSON above: a string, or the map it decodes to.
              SizedBox(height: 280, child: JsonChart(answer)),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(JsonChart)), const Size(400, 280));
    expect(find.byType(BarSeries), findsNWidgets(2));
    expect(find.byType(ChartReferenceLine), findsOneWidget);
    expect(find.text('Revenue by quarter'), findsOneWidget);
    expect(find.text(r'$10m'), findsOneWidget);

    void check() {
      final List<ChartSpecError> errors = ChartSpec.check(answer);
      if (errors.isNotEmpty) {
        // One line for each problem, to send back to the model that wrote it.
        reply('This chart cannot be drawn:\n${errors.join('\n')}');
      }
    }

    check();
    expect(sent, isNull);
    // The two messages the section quotes.
    answer = (answer as String)
        .replaceFirst('"categories"', '"categorys"')
        .replaceFirst('[12, 15, 14, 19]', '[12, "15", 14, 19]');
    check();
    expect(sent!.split('\n'), <String>[
      'This chart cannot be drawn:',
      'categorys: unknown property; did you mean "categories"?',
      'series[1].data[1]: expected a number or null, got the string "15"',
    ]);
    for (final String line in sent!.split('\n').skip(1)) {
      expect(section, contains('`$line`'));
    }
    // The types the section lists are the types of the format.
    final Map<String, Object?> series =
        (ChartSpec.schema['properties']! as Map<String, Object?>)['series']!
            as Map<String, Object?>;
    final Object? types =
        (((series['items']! as Map<String, Object?>)['properties']!
                as Map<String, Object?>)['type']!
            as Map<String, Object?>)['enum'];
    final String listed = RegExp(
      r'fourteen series types are (.*?)\.',
      dotAll: true,
    ).firstMatch(section)![1]!;
    expect(RegExp(r'`(\w+)`').allMatches(listed).map((RegExpMatch m) => m[1]), types);
  });

  testWidgets('treemaps: tiles in groups, and a zoom into the group of a tile', (
    WidgetTester tester,
  ) async {
    final List<Stock> stocks = <Stock>[
      for (final (String, String, double) s in <(String, String, double)>[
        ('Cobalt', 'Software', 400),
        ('Lumen', 'Software', 200),
        ('Vantage', 'Chips', 300),
        ('Harbor', 'Banks', 100),
      ])
        (
          name: s.$1,
          sector: s.$2,
          worth: s.$3,
          lastMonth: const <double>[],
          dailyChanges: const <double>[],
        ),
    ];
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          bottom: const <Widget>[ChartLegend()],
          children: <Widget>[
            TreemapSeries(
              data: ChartData.fromValues(<double>[for (final Stock s in stocks) s.worth]),
              labels: <String>[for (final Stock s in stocks) s.name],
              groups: <List<String>>[
                for (final Stock s in stocks) <String>[s.sector],
              ],
            ),
            const ChartCrosshair.point(), // picks the tile under the pointer
            const ChartTooltip(),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // The legend lists the groups.
    for (final String sector in <String>['Software', 'Chips', 'Banks']) {
      expect(find.text(sector), findsOneWidget);
    }
    expect(chart.x.range, const ChartRange(0, 1));
    expect(chart.y.range, const ChartRange(0, 1));
    // Software is half of the whole; a tap on one of its tiles zooms into it.
    final ChartView view = chart.view!;
    final ChartHit hit = <ChartHit>[
      for (double x = 0.05; x < 1; x += 0.1)
        ...chart.hitTest(Offset(view.x.toPixel(x), view.y.toPixel(0.5)), mode: .nearest),
    ].firstWhere((ChartHit h) => (h.datum! as ChartTreemapTile).groups.first == 'Software');
    final ChartTreemapTile tile = hit.datum! as ChartTreemapTile;
    final ChartDataBounds sector = tile.groupBounds.first;
    // The README calls these from a tap handler, which does not wait for them.
    // ignore: unawaited_futures
    chart.x.animateTo(sector.x!.min, sector.x!.max);
    // ignore: unawaited_futures
    chart.y.animateTo(sector.y!.min, sector.y!.max);
    await tester.pumpAndSettle();
    expect(chart.x.range, sector.x);
    expect(chart.y.range, sector.y);
    // Half of the worth, and the header and the gaps of the group as well.
    expect(sector.x!.span * sector.y!.span, closeTo(0.5, 0.1));
  });

  testWidgets('timelines: tasks share the row of their lane, with labels at their starts', (
    WidgetTester tester,
  ) async {
    const List<String> lanes = <String>['Design', 'Build'];
    final DateTime today = DateTime.utc(2027, 1, 15);
    final List<Task> tasks = <Task>[
      (lane: 0, name: 'Sketch', start: DateTime.utc(2027, 1, 4), end: DateTime.utc(2027, 1, 11)),
      (lane: 0, name: 'Polish', start: DateTime.utc(2027, 1, 11), end: DateTime.utc(2027, 1, 25)),
      (lane: 1, name: 'Code', start: DateTime.utc(2027, 1, 8), end: DateTime.utc(2027, 1, 29)),
    ];
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);

    final ChartData plan = ChartData.from<Task>(
      tasks,
      x: (Task t) => t.lane.toDouble(),
      y: (Task t) => t.end.chartValue,
      more: <double Function(Task)>[(Task t) => t.start.chartValue],
    );

    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          x: const TimeScale(utc: true),
          y: const BandScale(labels: lanes, reversed: true),
          left: const <Widget>[ChartAxis()],
          bottom: const <Widget>[ChartAxis()],
          children: <Widget>[
            BarSeries(
              data: plan,
              baseColumn: 1, // the starts
              direction: Axis.horizontal,
              cornerRadius: 4,
              roundBase: true,
            ),
            ChartDataLabels(
              position: ChartDataLabelPosition.insideBase,
              overflow: ChartLabelOverflow.ellipsis,
              format: (ChartHit bar) => tasks[bar.index!].name,
            ),
            ChartReferenceLine.x(today.chartValue, label: const Text('Today')),
            const ChartPanZoom(),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Design'), findsOneWidget);
    // From the first start to the last end.
    expect(chart.x.min, lessThanOrEqualTo(DateTime.utc(2027, 1, 4).chartValue));
    expect(chart.x.max, greaterThanOrEqualTo(DateTime.utc(2027, 1, 29).chartValue));
    // Each of the two tasks of the first lane answers on its own bar.
    final ChartView view = chart.view!;
    Offset at(DateTime time, int lane) =>
        Offset(view.x.toPixel(time.chartValue), view.y.toPixel(lane.toDouble()));
    expect(chart.hitTest(at(DateTime.utc(2027, 1, 7), 0), mode: .nearest).single.index, 0);
    expect(chart.hitTest(at(DateTime.utc(2027, 1, 20), 0), mode: .nearest).single.index, 1);
    // A label for each bar.
    final TestRecordingCanvas canvas = TestRecordingCanvas();
    tester
        .renderObject(
          find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
        )
        .paint(TestRecordingPaintingContext(canvas), Offset.zero);
    expect(
      canvas.invocations.where((RecordedInvocation i) => i.invocation.memberName == #drawParagraph),
      hasLength(3),
    );
  });

  testWidgets('sparklines: a line and bars in a row', (WidgetTester tester) async {
    const Color green = Color(0xFF59A14F);
    const Color red = Color(0xFFE15759);
    final Stock stock = (
      name: 'Cobalt',
      sector: 'Software',
      worth: 400,
      lastMonth: <double>[for (int i = 0; i < 30; i++) 50 + math.sin(i / 3) * 5],
      dailyChanges: <double>[1, -2, 0.5, 3, -1],
    );
    await tester.pumpWidget(
      host(
        Row(
          children: <Widget>[
            Expanded(child: Text(stock.name)),
            SizedBox(
              width: 96,
              height: 28,
              child: Sparkline(stock.lastMonth, fill: true, points: SparklinePoints.last),
            ),
            SizedBox(
              width: 64,
              height: 28,
              child: Sparkline.bars(stock.dailyChanges, color: green, negativeColor: red),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Sparkline).first), const Size(96, 28));
    expect(tester.getSize(find.byType(Sparkline).last), const Size(64, 28));
    expect(find.byType(LineSeries), findsOneWidget);
    expect(find.byType(BarSeries), findsOneWidget);
  });

  testWidgets('languages: the intl formatters write the labels; the theme from Material colours', (
    WidgetTester tester,
  ) async {
    const String tag = 'de';
    await initializeDateFormatting(tag);
    final ChartData data = ChartData.fromXY(
      <double>[for (int d = 1; d <= 5; d++) DateTime.utc(2026, 3, d).chartValue],
      <double>[0, 1200.5, 800, 2500, 1900],
    );
    final Widget app = Chart(
      x: const TimeScale(utc: true),
      left: const <Widget>[ChartAxis()],
      bottom: const <Widget>[ChartAxis()],
      children: <Widget>[LineSeries(data: data)],
    );
    await tester.pumpWidget(
      host(
        ChartLocale(
          data: ChartLocaleData(
            number: (double value, int decimals) => NumberFormat.decimalPatternDigits(
              locale: tag,
              decimalDigits: decimals,
            ).format(value),
            date: (DateTime time, String pattern) => DateFormat(pattern, tag).format(time),
          ),
          child: app,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('2.000'), findsOneWidget);
    expect(find.text('2. März'), findsOneWidget);

    const ColorScheme scheme = ColorScheme(
      primary: Color(0xFF3F6FB5),
      onSurface: Color(0xFF1A1C1E),
      onSurfaceVariant: Color(0xFF43474E),
      outline: Color(0xFF73777F),
      outlineVariant: Color(0xFFC3C6CF),
      inverseSurface: Color(0xFF2F3033),
      onInverseSurface: Color(0xFFF1F0F4),
    );
    final ChartThemeData theme = chartThemeOf(
      const ThemeData(
        colorScheme: scheme,
        textTheme: TextTheme(bodySmall: TextStyle(fontSize: 12)),
      ),
    );
    expect(theme.palette.first, scheme.primary);
    expect(theme.palette, ChartThemeData.seededPalette(scheme.primary));
    expect(theme.axisColor, scheme.outline);
    expect(theme.gridColor, scheme.outlineVariant);
    expect(theme.labelStyle.color, scheme.onSurfaceVariant);
    expect(theme.tooltipColor, scheme.inverseSurface);
    expect(theme.tooltipTextStyle.color, scheme.onInverseSurface);
  });

  testWidgets('a histogram from seven support calls', (WidgetTester tester) async {
    final ChartData waits = ChartData.fromValues([10, 2, 15, 5, 6, 3, 5]);
    final Chart histogram = Chart(
      left: const [ChartAxis()],
      bottom: const [ChartAxis()],
      children: [
        HistogramSeries(data: waits, binWidth: 5, label: 'Calls'),
        const ChartCrosshair(),
        const ChartTooltip(),
      ],
    );
    addTearDown(waits.dispose);
    await tester.pumpWidget(host(histogram));
    final chart = ChartScope.of(tester.element(find.byType(HistogramSeries))).controller;
    expect(
      [
        for (final x in [2.0, 5.0, 10.0]) chart.hitsAt(x).single.value,
      ],
      [2, 3, 2],
    );
    waits.add(7, 5);
    await tester.pump();
    expect(chart.hitsAt(5).single.value, 4);
  });

  test('the README shows the code that is tested here', () {
    // Ignores layout: white space, and the commas the formatter adds and removes.
    String normalise(String s) =>
        s.replaceAll(RegExp(r'\s+'), '').replaceAll(RegExp(r',(?=[)\]}])|,$'), '');
    final String tested = normalise(File('test/readme_test.dart').readAsStringSync());
    final Iterable<RegExpMatch> samples = RegExp(
      r'```dart\n(.*?)```',
      dotAll: true,
    ).allMatches(File('README.md').readAsStringSync());
    expect(samples.length, 25);
    final String source = File('example/quick_start.dart').readAsStringSync().trim();
    expect(samples.first[1]!.trim(), source);
    expect(File('example/example.md').readAsStringSync(), contains('```dart\n$source\n```'));
    final List<String> untested = <String>[
      for (final RegExpMatch sample in samples.skip(1))
        for (final String line in sample[1]!.split('\n'))
          if (!tested.contains(normalise(line))) line,
    ];
    expect(untested, isEmpty);
  });
}
