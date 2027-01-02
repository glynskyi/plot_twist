import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'spec_samples.dart';
import 'test_utils.dart';

Future<void> pumpChart(
  WidgetTester tester,
  Object? source, {
  Size size = const Size(400, 300),
  ChartController? controller,
  JsonChartErrorBuilder? errorBuilder,
}) async {
  await tester.pumpWidget(
    host(
      JsonChart(source, controller: controller, errorBuilder: errorBuilder),
      size: size,
    ),
  );
  // Let the series finish appearing.
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

T only<T extends Widget>(WidgetTester tester) => tester.widget<T>(find.byType(T));

List<T> all<T extends Widget>(WidgetTester tester) => tester.widgetList<T>(find.byType(T)).toList();

Future<void> hover(WidgetTester tester, Offset position) async {
  final TestPointer mouse = TestPointer(7, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(position));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  for (final MapEntry<String, String> sample in specSamples.entries) {
    testWidgets('${sample.key} is drawn at every size, hovered and disposed', (
      WidgetTester tester,
    ) async {
      for (final Size size in const <Size>[Size(400, 300), Size(180, 120), Size(900, 240)]) {
        await pumpChart(tester, sample.value, size: size);
        expect(tester.takeException(), isNull, reason: 'at $size');
        expect(find.byType(Chart), findsOneWidget);
        expect(find.textContaining('cannot be shown'), findsNothing);
        await hover(tester, tester.getCenter(find.byType(Chart)));
        await hover(tester, tester.getCenter(find.byType(Chart)) + const Offset(31, 17));
        expect(tester.takeException(), isNull, reason: 'hovered at $size');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('histogram tooltips show decorated intervals and counts', (tester) async {
    final c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, specSamples['histogram'], controller: c);
    expect(only<HistogramSeries>(tester).binWidth, 5);
    expect(c.hitsAt(5).single.value, 3);
    c.focus.value = const ChartFocus(x: 6);
    await tester.pumpAndSettle();
    expect(find.text('[5 min, 10 min)'), findsOneWidget);
    c.focus.value = const ChartFocus(x: 13);
    await tester.pumpAndSettle();
    expect(find.text('[10 min, 15 min]'), findsOneWidget);
    await pumpChart(tester, specSamples['histogram bins'], controller: c);
    expect(only<HistogramSeries>(tester).bins, 3);
    expect(c.hitsAt(9).single.value, 1);
  });

  testWidgets('radar and rose charts pass adaptive settings to their angle axis', (tester) async {
    for (final kind in ['radar', 'rose']) {
      await pumpChart(
        tester,
        specSamples['wrapped radar']!.replaceFirst('radar', kind),
        size: const Size(180, 120),
      );
      final axis = only<ChartPolarAxis>(tester);
      expect(axis.labelFit, const ChartLabelFit.shorten(maxLines: 2));
      expect(axis.maxLabelWidth, 88);
      expect(only<PolarChart>(tester).margin.horizontal, lessThan(180));
    }
  });

  testWidgets('pixel widths keep two bars together with a line painted between them', (
    tester,
  ) async {
    final c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, specSamples['sized bars'], controller: c);
    expect(c.series.map((s) => s.id), [0, 1, 2]);
    void check(double width) {
      final rects = c.hitsAt(1).map((h) => h.rect).whereType<Rect>().toList();
      expect(rects, hasLength(2));
      expect(rects.map((r) => r.width), everyElement(closeTo(width, 0.001)));
      expect(rects.first.right, closeTo(c.view!.x.toPixel(1), 0.001));
      expect(rects.last.left, closeTo(rects.first.right, 0.001));
    }

    check(14);
    await pumpChart(
      tester,
      specSamples['sized bars']!.replaceFirst('": 14', '": 9'),
      controller: c,
    );
    check(9);
  });

  testWidgets('reference bands sit behind the data and keep their CSS colours and labels', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, specSamples['bands']);
    final Chart chart = only<Chart>(tester);
    final bands = all<ChartReferenceBand>(tester);
    expect(chart.children.take(2), bands);
    expect(bands.first.direction, Axis.horizontal);
    expect((bands.first.from, bands.first.to), (18.0, 24.0));
    expect(bands.first.color, const Color(0x3022C55E));
    expect(bands.first.borderColor, const Color(0xFF008059));
    expect(bands.first.borderWidth, 1.5);
    expect(bands.first.dash, isNotEmpty);
    expect(find.text('Comfort zone'), findsOneWidget);
    expect(bands.last.direction, Axis.vertical);
    expect((bands.last.from, bands.last.to), (0.5, 1.5));
    expect(bands.last.includeInRange, isFalse);
    expect(bands.last.dash, isNull);
  });

  testWidgets('a date band and a target on y2 leave the primary range and hits alone', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, {
      'series': [
        {
          'type': 'line',
          'data': [
            ['2026-03-01', 10],
            ['2026-03-04', 20],
          ],
        },
        {
          'type': 'line',
          'axis': 'y2',
          'data': [
            ['2026-03-01', 5],
            ['2026-03-04', 9],
          ],
        },
      ],
      'referenceBands': [
        {
          'x': ['2026-03-02', '2026-03-03'],
        },
        {
          'y': [100, 120],
          'axis': 'y2',
        },
        {
          'y': [50, 80],
          'includeInRange': false,
        },
      ],
      'referenceLines': [
        {'y': 12},
      ],
    }, controller: c);
    final bands = all<ChartReferenceBand>(tester);
    expect(bands[0].from, DateTime(2026, 3, 2).chartValue);
    expect(bands[0].to, DateTime(2026, 3, 3).chartValue);
    expect(bands[1].scale, 'y2');
    expect(c.scale('y2').range.max, greaterThanOrEqualTo(120));
    expect(c.y.range.max, lessThan(30));
    expect(c.hitsAt(DateTime(2026, 3, 1).chartValue), hasLength(2));
    expect(only<ChartReferenceLine>(tester).value, 12);
  });

  testWidgets('horizontal 100% bars turn both bands with the axes', (tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, {
      'horizontal': true,
      'stacked': 'percent',
      'series': [
        {
          'type': 'bar',
          'data': [2, 3, 4],
        },
        {
          'type': 'bar',
          'data': [8, 7, 6],
        },
      ],
      'referenceBands': [
        {
          'x': ['2', '3'],
        },
        {
          'y': [20, 40],
        },
      ],
    }, controller: c);
    final bands = all<ChartReferenceBand>(tester);
    expect(bands[0].direction, Axis.horizontal);
    expect(bands[0].scale, kChartY);
    expect((bands[0].from, bands[0].to), (0.5, 2.5));
    expect(bands[1].direction, Axis.vertical);
    expect(bands[1].scale, kChartX);
    expect((bands[1].from, bands[1].to), (20.0, 40.0));
    expect(c.x.range, const ChartRange(0, 100));
  });

  testWidgets('a JSON line averages sorted samples and shows the mean in its tooltip', (
    WidgetTester tester,
  ) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    await pumpChart(
      tester,
      '{"series":[{"type":"line","name":"Mean","movingAverage":2,'
      '"data":[[4,14],[1,8],[3,null],[2,4],[5,18],[6,12]]}]}',
      controller: chart,
    );
    expect(only<LineSeries>(tester).movingAverage, 2);
    expect(chart.hitsAt(1), isEmpty);
    expect(chart.hitsAt(2).single.value, 6);
    expect(chart.hitsAt(4), isEmpty);
    expect(chart.hitsAt(5).single.value, 16);
    chart.focus.value = const ChartFocus(x: 5);
    await tester.pump();
    expect(
      find.descendant(of: find.byType(ChartTooltip), matching: find.text('16')),
      findsOneWidget,
    );
  });

  testWidgets('a JSON EMA seeds in x order and reports its weighted value in the tooltip', (
    tester,
  ) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    await pumpChart(tester, specSamples['exponential moving average'], controller: chart);
    expect(only<LineSeries>(tester).exponentialMovingAverage, 3);
    expect(chart.hitsAt(2), isEmpty);
    expect(chart.hitsAt(3).single.value, 4);
    expect(chart.hitsAt(4).single.value, 12);
    expect(chart.hitsAt(7), isEmpty);
    expect(chart.hitsAt(8).single.value, 6);
    chart.focus.value = const ChartFocus(x: 4);
    await tester.pump();
    expect(
      find.descendant(of: find.byType(ChartTooltip), matching: find.text('12')),
      findsOneWidget,
    );
  });

  testWidgets('bars of two series stand side by side on a category axis', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, specSamples['bars']);
    final Chart chart = only<Chart>(tester);
    expect(
      chart.x,
      isA<BandScale>()
          .having((BandScale s) => s.labels, 'labels', <String>['Q1', 'Q2', 'Q3', 'Q4'])
          .having((BandScale s) => s.range, 'range', const FixedRange(-0.5, 3.5)),
    );
    expect(chart.y, isA<LinearScale>());
    expect(chart.semanticLabel, startsWith('Revenue grew in every quarter'));
    final List<BarSeries> bars = all<BarSeries>(tester);
    expect(bars.map((BarSeries b) => b.label), <String>['2025', '2026']);
    expect(bars.map((BarSeries b) => b.widthFactor), <double>[0.4, 0.4]);
    expect(bars.map((BarSeries b) => b.offset), <double>[-0.2, 0.2]);
    expect(bars.map((BarSeries b) => b.step), <double>[1, 1]);
    // The colours of the description, in the order of the series.
    expect(bars.map((BarSeries b) => b.color), const <Color>[Color(0xFF4E79A7), Color(0xFFF28E2B)]);
    expect(only<ChartDataLabels>(tester).series, 1);
    expect(only<ChartReferenceLine>(tester).value, 16);
    expect(only<ChartReferenceLine>(tester).dash, isNull);
    expect(find.text('Revenue by quarter'), findsOneWidget);
    expect(find.text('Revenue'), findsOneWidget);
    // The legend is above the plot, where the description puts it.
    expect(
      tester.getCenter(find.byType(ChartLegend)).dy,
      lessThan(tester.getTopLeft(find.byType(ChartGrid)).dy),
    );
    // Tick labels carry the prefix and the suffix of the axis.
    expect(find.text(r'$10m'), findsOneWidget);
    expect(find.text('Q3'), findsOneWidget);
  });

  testWidgets('a tooltip names the position and writes the values as the axis does', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await pumpChart(tester, specSamples['bars'], controller: controller);
    final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
    final ChartView view = controller.view!;
    await hover(tester, plot + Offset(view.x.toPixel(1), view.size.height / 2));
    expect(find.text('Q2'), findsNWidgets(2), reason: 'the axis label and the tooltip');
    expect(find.text('2025: '), findsOneWidget);
    expect(find.text(r'$11m'), findsOneWidget);
    expect(find.text(r'$15m'), findsWidgets);
  });

  testWidgets('a tooltip says where the value of a series without a point there is from', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await pumpChart(
      tester,
      '{"x": {"type": "time"}, "series": ['
      '{"type": "line", "name": "A", "data": [["2026-01-01", 1], ["2026-01-02", 2]]}, '
      '{"type": "line", "name": "B", "data": '
      '[["2026-01-01", 5], ["2026-01-02", 6], ["2026-01-03", 7], ["2026-01-04", 12500]]}]}',
      controller: controller,
    );
    final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
    final ChartView view = controller.view!;
    await tester.tapAt(plot + Offset(view.size.width - 4, view.size.height / 2));
    await tester.pump();
    final Iterable<String?> texts = tester
        .widgetList<Text>(
          find.descendant(of: find.byType(ChartTooltip), matching: find.byType(Text)),
        )
        .map((Text text) => text.data);
    // The title is the place of the closest point; the series keep their order.
    expect(texts, <String>['2026-01-04', 'A: ', '2 (2026-01-02)', 'B: ', '12,500']);
  });

  testWidgets('stacked bars that lie: values along x, the first category on top', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, specSamples['stacked']);
    final Chart chart = only<Chart>(tester);
    expect(chart.x, isA<LinearScale>());
    expect(chart.y, isA<BandScale>().having((BandScale s) => s.reversed, 'reversed', isTrue));
    final List<BarSeries> bars = all<BarSeries>(tester);
    expect(bars, hasLength(3));
    for (final BarSeries bar in bars) {
      expect(bar.direction, Axis.horizontal);
      expect(bar.baseColumn, 1);
      expect(bar.widthFactor, 0.7);
      expect(bar.offset, 0);
    }
    // Partners in Q4 stands on Online and Retail: from 17 to 20.
    expect(bars[2].data.value(3), 20);
    expect(bars[2].data.value(3, 1), 17);
    expect(only<ChartCrosshair>(tester).mode, ChartHitMode.nearestY);
    for (final ChartDataLabels labels in all<ChartDataLabels>(tester)) {
      expect(labels.position, ChartDataLabelPosition.center);
    }
    // A layer is labelled with its own size.
    final ChartHit mark = ChartHit(
      x: 20,
      y: 3,
      position: Offset.zero,
      distance: 0,
      index: 3,
      valueAxis: Axis.horizontal,
    );
    expect(all<ChartDataLabels>(tester)[2].format!(mark), '3');
  });

  testWidgets('100% horizontal bars label shares and show counts with units', (tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, specSamples['percent'], controller: c);
    expect(c.x.range, const ChartRange(0, 100));
    expect(find.text('100%'), findsOneWidget);
    final List<ChartHit> hits = c.hitTest(
      Offset(c.view!.x.toPixel(80), c.view!.y.toPixel(0)),
      mode: ChartHitMode.nearestY,
    );
    final ChartHit retail = hits.singleWhere((hit) => hit.series!.id == 1);
    expect(retail.share, (value: 20.0, percent: 40.0));
    expect(all<ChartDataLabels>(tester).last.format!(retail), '40%');
    await hover(
      tester,
      tester.getTopLeft(find.byType(BarSeries).first) +
          Offset(c.view!.x.toPixel(80), c.view!.y.toPixel(0)),
    );
    expect(find.text('20 orders (40%)'), findsOneWidget);
    expect(find.text('30 orders (60%)'), findsOneWidget);
  });

  testWidgets('percent stacks align gaps and normalize bars and areas on each axis separately', (
    tester,
  ) async {
    await pumpChart(tester, '''
      {"stacked":"percent","series":[
        {"type":"area","data":[[2,3],[1,1],[3,null]]},
        {"type":"area","data":[[1,3],[3,0]]},
        {"type":"bar","data":[[1,1],[2,2]]},
        {"type":"bar","data":[[1,1],[2,8]]},
        {"type":"bar","axis":"y2","data":[[1,99]]}
      ]}
    ''');
    final List<LineSeries> areas = all<LineSeries>(tester);
    expect(areas.first.data.y(0), 25);
    expect(areas.last.data.y(0), 100);
    expect(areas.last.data.shareAt(1), (value: 0.0, percent: 0.0));
    expect(areas.last.data.value(1, 1), 100);
    expect(areas.last.data.y(2), 0);
    final bars = all<BarSeries>(tester);
    expect(bars[0].data.y(0), 50);
    expect(bars[0].data.y(1), 20);
    expect(bars[2].data.shareAt(0), (value: 99.0, percent: 100.0));
  });

  testWidgets('percent axes respect explicit ends and leave an ordinary second axis alone', (
    tester,
  ) async {
    final c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, '''
      {"stacked":"percent","y":{"max":120},"y2":{"suffix":" m","min":0,"max":1000},
       "series":[{"type":"bar","data":[1,3]},{"type":"bar","data":[1,1]},
                 {"type":"line","axis":"y2","data":[400,700]}]}
    ''', controller: c);
    final chart = only<Chart>(tester);
    expect(c.y.range, const ChartRange(0, 120));
    expect(chart.yScales['y2']!.range, const FixedRange(0, 1000));
    expect(only<LineSeries>(tester).data.shareAt(0), isNull);
    final other = all<ChartAxis>(tester).singleWhere((axis) => axis.scale == 'y2');
    expect(other.format!(const ChartTick(400, '400')), '400 m');
  });

  testWidgets('rose labels use their own share of the radius', (tester) async {
    final c = ChartController();
    addTearDown(c.dispose);
    await pumpChart(tester, '''
      {"stacked":"percent","categories":["Jan","Feb","Mar"],"series":[
        {"type":"rose","data":[3,1,1]},
        {"type":"rose","data":[1,1,2],"labels":true}
      ]}
    ''', controller: c);
    final roses = all<RoseSeries>(tester);
    expect(roses.last.data.value(0, 1), 75);
    expect(roses.last.data.y(0), 100);
    expect(roses.last.data.shareAt(0), (value: 1.0, percent: 25.0));
    final marks = <ChartHit>[];
    c.series.last.visitMarks(c.view!, (mark) {
      marks.add(mark);
      return true;
    });
    expect(only<ChartDataLabels>(tester).format!(marks.first), '25%');
    final sector = marks.first.sector!;
    await hover(
      tester,
      tester.getTopLeft(find.byType(RoseSeries).last) +
          sector.pointAt(sector.middleAngle, sector.middleRadius),
    );
    expect(find.text('1 (25%)'), findsOneWidget);
  });

  testWidgets('only series of the same type and axis share a stack and its rows', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, '''
      {"stacked": true, "series": [
        {"type": "bar", "axis": "y2", "data": [[1, 50]]},
        {"type": "bar", "data": [[2, 4], [1, 3]]},
        {"type": "area", "data": [[3, 10]]},
        {"type": "bar", "data": [[2, 5]]},
        {"type": "area", "data": [[3, 6]]}
      ]}
    ''');
    final List<BarSeries> bars = all<BarSeries>(tester);
    expect(bars.map((BarSeries b) => b.offset), <double>[-0.2, 0.2, 0.2]);
    expect(bars[0].baseColumn, isNull);
    expect(bars[0].data.length, 1);
    expect(bars[2].data.length, 2);
    expect(bars[2].data.value(0), 3);
    expect(bars[2].data.value(1), 9);
    expect(bars[2].data.value(1, 1), 4);
    final LineSeries top = all<LineSeries>(tester).last;
    expect(top.data.length, 1);
    expect(top.data.x(0), 3);
    expect(top.data.value(0), 16);
    expect(top.data.value(0, 1), 10);
  });

  testWidgets('a second value axis, and a bar from a low to a high value', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, specSamples['combo']);
    final Chart chart = only<Chart>(tester);
    expect(chart.yScales.keys, <Object>['y2']);
    expect(chart.yScales['y2']!.range, const FixedRange(0, 10));
    expect(chart.right, hasLength(1));
    final List<BarSeries> bars = all<BarSeries>(tester);
    expect(bars[0].yScale, 'y2');
    expect(bars[0].baseColumn, isNull);
    expect(bars[1].yScale, kChartY);
    expect(bars[1].baseColumn, 1);
    expect(bars[1].data.value(0), 19);
    expect(bars[1].data.value(0, 1), 11);
    final LineSeries line = only<LineSeries>(tester);
    expect(line.curve, LineCurve.smooth);
    expect(line.pointRadius, 3);
    expect(only<ChartReferenceLine>(tester).scale, 'y2');
    expect(find.text('Rain: '), findsNothing);
    expect(find.byType(ChartLegend), findsOneWidget);
  });

  testWidgets('dates lie on a time axis that can be panned and zoomed', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, specSamples['time']);
    final Chart chart = only<Chart>(tester);
    expect(
      chart.x,
      isA<TimeScale>().having(
        (TimeScale s) => s.range,
        'range',
        FixedRange(
          DateTime(2026, 3).millisecondsSinceEpoch.toDouble(),
          DateTime(2026, 3, 9).millisecondsSinceEpoch.toDouble(),
        ),
      ),
    );
    expect(chart.x.limits, const ChartLimits.data(padding: 0.02));
    expect(chart.y.range, isA<FitVisibleRange>());
    expect(find.byType(ChartPanZoom), findsOneWidget);
    final LineSeries area = only<LineSeries>(tester);
    expect(area.fillColor, isNotNull);
    expect(area.baseline, 0);
    final ChartReferenceLine line = only<ChartReferenceLine>(tester);
    expect(line.direction, Axis.vertical);
    expect(line.value, DateTime(2026, 3, 5).millisecondsSinceEpoch.toDouble());
    expect(find.byType(ChartLegend), findsNothing, reason: 'one series needs no legend');
  });

  testWidgets('stacked areas stand on each other', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['areas']);
    final List<LineSeries> areas = all<LineSeries>(tester);
    expect(areas, hasLength(3));
    expect(areas.map((LineSeries s) => s.baseColumn), <int>[1, 1, 1]);
    // 2024: solar 17, wind on it to 35, hydro on that to 57.
    expect(areas[2].data.value(4), 57);
    expect(areas[2].data.value(4, 1), 35);
    expect(only<Chart>(tester).x, isA<LinearScale>());
  });

  testWidgets('what a description turns off is not there', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['lines']);
    expect(find.byType(ChartGrid), findsNothing);
    expect(find.byType(ChartAppear), findsNothing);
    expect(find.byType(ChartCrosshair), findsNothing);
    expect(find.byType(ChartTooltip), findsNothing);
    expect(find.byType(ChartLegend), findsNothing);
    final Chart chart = only<Chart>(tester);
    expect(chart.bottom, isEmpty, reason: 'the x axis is hidden');
    expect(chart.y, isA<LogScale>().having((LogScale s) => s.reversed, 'reversed', isTrue));
    final List<LineSeries> lines = all<LineSeries>(tester);
    expect(lines[0].width, 3);
    expect(lines[0].dash, isNull);
    expect(lines[1].dash, isNotNull);
    expect(lines[1].curve, LineCurve.step);
  });

  testWidgets('a scatter plot: bubbles sized by their third value', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['scatter']);
    final List<ScatterSeries> dots = all<ScatterSeries>(tester);
    expect(dots[0].sizeColumn, 1);
    expect(dots[1].sizeColumn, isNull);
    // The largest size, 12, is the largest radius; the others follow by area.
    expect(dots[0].data.value(3, 1), 22);
    expect(dots[0].data.value(0, 1), moreOrLessEquals(3 + 19 * 0.5));
    expect(find.byType(ChartCrosshair), findsOneWidget);
    expect(only<ChartCrosshair>(tester).mode, ChartHitMode.nearest);
  });

  testWidgets('candlesticks', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['candles']);
    final CandlestickSeries candles = only<CandlestickSeries>(tester);
    expect(candles.style, CandleStyle.hollow);
    expect(candles.upColor, const Color(0xFF26A69A));
    expect(candles.downColor, const Color(0xFFEF5350));
    expect(candles.data.valueColumns, 4);
    expect(candles.data.value(0, 1), 12);
    expect(only<Chart>(tester).x, isA<TimeScale>());
  });

  testWidgets('a doughnut with names, shares and a legend', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['pie']);
    final PolarChart chart = only<PolarChart>(tester);
    expect(chart.innerRadius, 0.6);
    final PieSeries pie = only<PieSeries>(tester);
    expect(pie.labels, <String>['Rent', 'Food', 'Travel', 'Savings', 'Fun']);
    expect(pie.data.value(1), 640);
    expect(find.byType(ChartLegend), findsOneWidget);
    final ChartDataLabels labels = only<ChartDataLabels>(tester);
    expect(labels.leader, isNotNull);
    const ChartHit rent = ChartHit(x: 0, y: 0, position: Offset.zero, distance: 0, value: 1200);
    expect(labels.format!(rent), '41%');
    // The tooltip adds the unit and the share.
    await hover(tester, tester.getCenter(find.byType(PieSeries)) + const Offset(60, 0));
    expect(find.text('Rent: '), findsOneWidget);
    expect(find.text('€1200 (41%)'), findsOneWidget);
  });

  testWidgets('radar series around the categories, on the range of y', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['radar']);
    final PolarChart chart = only<PolarChart>(tester);
    expect(chart.angle, isA<BandScale>().having((BandScale s) => s.labels, 'labels', hasLength(5)));
    expect(chart.radius.range, const FixedRange(0, 10));
    final List<RadarSeries> series = all<RadarSeries>(tester);
    expect(series.map((RadarSeries s) => s.fill), <bool>[true, false]);
    expect(only<ChartPolarGrid>(tester).shape, ChartPolarGridShape.polygon);
    expect(find.byType(ChartLegend), findsOneWidget);
  });

  testWidgets('a rose chart', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['rose']);
    expect(only<PolarChart>(tester).innerRadius, 0.12);
    expect(only<RoseSeries>(tester).data.length, 12);
    expect(only<ChartPolarGrid>(tester).spokes, isFalse);
  });

  testWidgets('a gauge is a ring with its value in the middle', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['gauge']);
    final PolarChart chart = only<PolarChart>(tester);
    expect(chart.angle.range, const FixedRange(0, 100));
    expect(only<RadialBarSeries>(tester).value, 72);
    expect(find.byType(ChartNeedle), findsNothing);
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('Load'), findsOneWidget);
    expect(find.text('CPU load'), findsOneWidget);
  });

  testWidgets('a gauge with zones is a dial with a needle', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['dial']);
    expect(only<PolarChart>(tester).angle.range, const FixedRange(10, 30));
    expect(only<ChartNeedle>(tester).value, 21);
    expect(only<ChartPolarZones>(tester).zones, hasLength(3));
    expect(find.byType(RadialBarSeries), findsNothing);
    expect(find.text('21 °C'), findsOneWidget);
    expect(only<PolarChart>(tester).semanticLabel, 'Target: 21 °C');
  });

  testWidgets('a value beyond the ends of a gauge stops there but is written as it is', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, '{"series": [{"type": "gauge", "value": 140}]}');
    expect(only<RadialBarSeries>(tester).value, 100);
    expect(find.text('140'), findsOneWidget);
  });

  testWidgets('several gauges are rings with a legend', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['rings']);
    final List<RadialBarSeries> rings = all<RadialBarSeries>(tester);
    expect(rings.map((RadialBarSeries r) => r.value), <double>[45, 64, 82]);
    expect(rings.map((RadialBarSeries r) => r.at), <double>[0, 1, 2]);
    expect(only<PolarChart>(tester).radius, isA<BandScale>());
    expect(find.byType(ChartLegend), findsOneWidget);
  });

  testWidgets('a heatmap with named rows and columns', (WidgetTester tester) async {
    await pumpChart(tester, specSamples['heatmap']);
    final Chart chart = only<Chart>(tester);
    expect((chart.x as BandScale).labels, hasLength(6));
    expect((chart.y as BandScale).labels, <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri']);
    expect(chart.y.reversed, isTrue);
    final HeatmapSeries heatmap = only<HeatmapSeries>(tester);
    expect(heatmap.steps, 4);
    expect(heatmap.min, 0);
    expect(heatmap.max, 80);
    expect(heatmap.colors, const <Color>[Color(0xFFEEF3F9), Color(0xFF4E79A7)]);
    expect(heatmap.data.valueColumns, 5);
    expect(heatmap.data.value(2, 4), 50, reason: 'Friday at 12:00');
    expect(find.byType(ChartLegend), findsOneWidget, reason: 'the bands of colour');
    expect(find.byType(ChartDataLabels), findsOneWidget);
  });

  testWidgets('a heatmap without names numbers its rows and columns', (WidgetTester tester) async {
    await pumpChart(tester, '{"series": [{"type": "heatmap", "data": [[1, 2, 3], [4, 5, 6]]}]}');
    final Chart chart = only<Chart>(tester);
    expect((chart.x as BandScale).labels, <String>['1', '2', '3']);
    expect((chart.y as BandScale).labels, <String>['1', '2']);
    expect(find.byType(ChartLegend), findsNothing);
  });

  testWidgets('the days of a calendar are squares, also where the height is free', (
    WidgetTester tester,
  ) async {
    Future<Size> sizeIn(Widget Function(Widget chart) parent) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: parent(JsonChart(specSamples['calendar'])),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(Chart));
    }

    HeatmapSeries series() => only<HeatmapSeries>(tester);
    // From Sunday 4 January to Tuesday 31 March 2026: 13 weeks.
    final Size inBox = await sizeIn(
      (Widget chart) => SizedBox(width: 400, height: 300, child: chart),
    );
    expect(series().data.length, 13);
    expect(series().step, ChartData.millisecondsPerWeek);
    const double cell = (400 - 36) / 13;
    expect(inBox.width, 400);
    expect(inBox.height, moreOrLessEquals(20 + 28 + 26 + 7 * cell));

    // In a list the height follows from the width.
    final Size inList = await sizeIn(
      (Widget chart) =>
          SizedBox(width: 400, height: 600, child: ListView(children: <Widget>[chart])),
    );
    expect(inList, inBox);

    // A low box makes the days smaller. The chart keeps its width, for the title and the
    // legend, and its weeks stand at the start of a plot with room for more of them.
    final Size inLowBox = await sizeIn(
      (Widget chart) => SizedBox(width: 400, height: 144, child: chart),
    );
    expect(inLowBox, const Size(400, 144));
    final FixedRange shown = only<Chart>(tester).x.range as FixedRange;
    const double week = ChartData.millisecondsPerWeek;
    expect(shown.min, series().data.x(0) - week / 2);
    expect((shown.max - shown.min) / week, moreOrLessEquals((400 - 36) / 10));

    // A day that is not listed counts as 0; a day outside the range is left out.
    final ChartData data = series().data;
    expect(data.value(0, 0), isNaN, reason: 'Sunday 4 January is before the first day');
    expect(data.value(0, 1), 3, reason: 'Monday 5 January');
    expect(data.value(0, 4), 0, reason: 'Thursday 8 January is not listed');
  });

  testWidgets('a calendar of one week has a whole title and legend', (WidgetTester tester) async {
    await pumpChart(
      tester,
      '{"title": "Commits this week", "series": [{"type": "calendar", "name": "Commits", '
      '"steps": 4, "data": [["2026-01-26", 4], ["2026-01-27", 1], ["2026-01-30", 7]]}]}',
      size: const Size(700, 200),
    );
    expect(tester.takeException(), isNull);
    expect(only<HeatmapSeries>(tester).data.length, 1);
    // The title is on one line, and the bands of the legend are side by side.
    expect(tester.getSize(find.text('Commits this week')).height, lessThan(24));
    final Finder bands = find.descendant(of: find.byType(ChartLegend), matching: find.byType(Text));
    expect(bands, findsNWidgets(4));
    expect(tester.getTopLeft(bands.at(3)).dy, tester.getTopLeft(bands.at(0)).dy);
    // No month is named past the week.
    final ChartAxis months = tester.widgetList<ChartAxis>(find.byType(ChartAxis)).last;
    expect(months.format!(const ChartTick(1e15, 'Mar')), '');
  });

  testWidgets('a description that cannot be drawn shows its problems and never throws', (
    WidgetTester tester,
  ) async {
    await pumpChart(tester, '{"series": [{"type": "bars", "data": [1]}], "titel": "x"}');
    expect(tester.takeException(), isNull);
    expect(find.byType(Chart), findsNothing);
    final Text text = only<Text>(tester);
    expect(text.data, startsWith('This chart cannot be shown.\ntitel: unknown property; did you'));
    expect(text.data, contains('\nseries[0].type: expected one of "line"'));

    // Only the first four problems are listed.
    await pumpChart(tester, '{"a": 1, "b": 2, "c": 3, "d": 4, "e": 5, "f": 6}');
    expect(only<Text>(tester).data, endsWith('\nAnd 3 more.'));

    for (final Object? source in <Object?>[null, 42, 'not json', <Object?>[]]) {
      await pumpChart(tester, source);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('cannot be shown'), findsOneWidget);
    }
  });

  testWidgets('errorBuilder replaces the list of problems', (WidgetTester tester) async {
    List<ChartSpecError>? seen;
    await pumpChart(
      tester,
      '{"series": []}',
      errorBuilder: (BuildContext context, List<ChartSpecError> errors) {
        seen = errors;
        return const SizedBox(key: Key('quiet'));
      },
    );
    expect(find.byKey(const Key('quiet')), findsOneWidget);
    expect(find.textContaining('cannot be shown'), findsNothing);
    expect(seen!.single.path, 'series');
  });

  testWidgets('the same description again keeps the chart; another one is a new chart', (
    WidgetTester tester,
  ) async {
    final String text = specSamples['bars']!;
    await pumpChart(tester, jsonDecode(text));
    final State<Chart> first = tester.state(find.byType(Chart));
    final ChartData data = all<BarSeries>(tester).first.data;

    // An equal object, as a parent that decodes in its build method passes.
    await pumpChart(tester, jsonDecode(text));
    expect(tester.state<State<Chart>>(find.byType(Chart)), same(first));
    expect(all<BarSeries>(tester).first.data, same(data));
    await pumpChart(tester, text);
    expect(tester.state<State<Chart>>(find.byType(Chart)), isNot(same(first)));

    final Map<String, Object?> changed = jsonDecode(text) as Map<String, Object?>;
    ((changed['series']! as List<Object?>).first! as Map<String, Object?>)['data'] = <Object?>[
      1,
      2,
      3,
      4,
    ];
    final State<Chart> second = tester.state(find.byType(Chart));
    await pumpChart(tester, changed);
    expect(tester.state<State<Chart>>(find.byType(Chart)), isNot(same(second)));
    expect(all<BarSeries>(tester).first.data.value(3), 4);

    // From a chart to its problems and back.
    await pumpChart(tester, '{}');
    expect(find.byType(Chart), findsNothing);
    await pumpChart(tester, ChartSpec.parse(text));
    expect(find.byType(Chart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an answer to the strict schema draws the same chart as the short one', (
    WidgetTester tester,
  ) async {
    const Key shot = Key('shot');
    Future<Uint8List> picture(Object? source) async {
      await tester.pumpWidget(
        host(
          RepaintBoundary(
            key: shot,
            child: ColoredBox(color: const Color(0xFFFFFFFF), child: JsonChart(source)),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Chart), findsOneWidget);
      final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(shot));
      late Uint8List bytes;
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage();
        bytes = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
      });
      return bytes;
    }

    for (final MapEntry<String, String> sample in specSamples.entries) {
      final Object? short = jsonDecode(sample.value);
      final Object? long = spelledOut(short, ChartSpec.strictSchema);
      expect(long, isNot(short), reason: sample.key);
      final Uint8List expected = await picture(short);
      expect(expected.toSet().length, greaterThan(8), reason: '${sample.key} draws something');
      expect(await picture(long), expected, reason: sample.key);
    }
  });

  testWidgets('series take the colours of the chart theme, by their place', (
    WidgetTester tester,
  ) async {
    const List<Color> palette = <Color>[Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)];
    await tester.pumpWidget(
      host(
        ChartTheme(
          data: ChartThemeData.fallback().copyWith(palette: palette),
          child: const JsonChart('''
{"series": [{"type": "line", "data": [1, 2]},
            {"type": "line", "data": [2, 1], "color": "#ABCDEF"},
            {"type": "area", "data": [3, 3]}]}'''),
        ),
      ),
    );
    final List<LineSeries> lines = all<LineSeries>(tester);
    expect(lines.map((LineSeries s) => s.color), const <Color>[
      Color(0xFF111111),
      Color(0xFFABCDEF),
      Color(0xFF333333),
    ]);
    expect(lines[2].fillColor, const Color(0xFF333333).withValues(alpha: 0.22));
  });

  testWidgets('one end of an axis is put where the description says; the other fits', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await pumpChart(
      tester,
      '{"y": {"min": 5}, "series": [{"type": "line", "data": [10, 20]}]}',
      controller: controller,
    );
    expect(controller.view!.y.min, 5);
    expect(controller.view!.y.max, greaterThan(20));
    await pumpChart(
      tester,
      '{"y": {"max": 50}, "series": [{"type": "line", "data": [10, 20]}]}',
      controller: controller,
    );
    expect(controller.view!.y.max, 50);
    expect(controller.view!.y.min, lessThan(10));
    // An end on the far side of the data still leaves a window.
    await pumpChart(
      tester,
      '{"y": {"min": 90}, "series": [{"type": "line", "data": [10, 20]}]}',
      controller: controller,
    );
    expect(controller.view!.y.min, 90);
    expect(controller.view!.y.max, greaterThan(90));
  });

  testWidgets('bars on a time axis are as wide as the days they stand for', (
    WidgetTester tester,
  ) async {
    await pumpChart(
      tester,
      '''
{"series": [
  {"type": "bar", "name": "A", "data": [["2026-03-01", 3], ["2026-03-02", 4], ["2026-03-04", 5]]},
  {"type": "bar", "name": "B", "data": [["2026-03-01", 1], ["2026-03-02", 2], ["2026-03-04", 2]]}]}''',
    );
    const double day = 86400000;
    final List<BarSeries> bars = all<BarSeries>(tester);
    expect(bars[0].step, day);
    expect(bars[0].offset, -0.2 * day);
    expect(bars[1].offset, 0.2 * day);
    expect(only<Chart>(tester).y.range, isA<FitDataRange>());
    expect((only<Chart>(tester).y.range as FitDataRange).includeZero, isTrue);
  });

  testWidgets('an empty series draws an empty chart', (WidgetTester tester) async {
    for (final String type in <String>['line', 'area', 'bar', 'scatter', 'pie', 'radar', 'rose']) {
      await pumpChart(tester, '{"series": [{"type": "$type", "data": []}]}');
      expect(tester.takeException(), isNull, reason: type);
      expect(find.byType(Chart), findsOneWidget, reason: type);
    }
    await pumpChart(tester, '{"series": [{"type": "calendar", "data": []}]}');
    expect(tester.takeException(), isNull);
  });

  group('a treemap', () {
    // The tiles a pointer finds anywhere in the plot, by the row of each.
    Map<int, ChartHit> tiles(ChartController controller) {
      final ChartView view = controller.view!;
      final Map<int, ChartHit> found = <int, ChartHit>{};
      for (double x = 1; x < view.size.width; x += 3) {
        for (double y = 1; y < view.size.height; y += 3) {
          for (final ChartHit hit in controller.hitTest(Offset(x, y), mode: ChartHitMode.nearest)) {
            found[hit.index!] = hit;
          }
        }
      }
      return found;
    }

    testWidgets('has a tile for each row, in the colours of its groups', (
      WidgetTester tester,
    ) async {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      await pumpChart(tester, specSamples['treemap'], controller: controller);
      final TreemapSeries series = only<TreemapSeries>(tester);
      expect(series.labels, hasLength(11));
      expect(series.groups![7], <String>['Americas', 'South']);
      expect(series.colorColumn, isNull, reason: 'the tiles take the colours of their groups');
      expect(series.format!(84), '84m', reason: 'the suffix of y');
      expect(find.byType(ChartLegend), findsOneWidget, reason: 'the groups');
      expect(find.text('Population'), findsOneWidget);
      final Map<int, ChartHit> found = tiles(controller);
      expect(found.keys.toSet(), Set<int>.of(List<int>.generate(11, (int i) => i)));
      expect(found.values.map((ChartHit hit) => hit.datum), everyElement(isA<ChartTreemapTile>()));

      // The tooltip names the groups of the tile, and the tile with its value.
      final Offset plot = tester.getTopLeft(find.byType(TreemapSeries));
      await hover(tester, plot + found[7]!.rect!.center);
      expect(find.text('Americas › South'), findsOneWidget);
      expect(find.text('Brazil: '), findsOneWidget);
      expect(find.text('216m'), findsOneWidget);
    });

    testWidgets('of plain values is coloured by value; zero and less have no tile', (
      WidgetTester tester,
    ) async {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      await pumpChart(
        tester,
        '{"categories": ["a", "b", "c", "d", "e"], "series": [{"type": "treemap", '
        '"data": [5, 0, 3, -2, null]}]}',
        controller: controller,
      );
      final TreemapSeries series = only<TreemapSeries>(tester);
      expect(series.labels, <String>['a', 'b', 'c', 'd', 'e']);
      expect(series.groups, isNull);
      expect(find.byType(ChartLegend), findsNothing, reason: 'a smooth scale has none');
      expect(tiles(controller).keys.toSet(), <int>{0, 2});
      // A tile outside every group has no title in its tooltip.
      final Offset plot = tester.getTopLeft(find.byType(TreemapSeries));
      await hover(tester, plot + tiles(controller)[2]!.rect!.center);
      expect(find.text('c: '), findsOneWidget);
      expect(find.text('3'), findsWidgets);

      // Bands of colour have a legend.
      await pumpChart(tester, '{"series": [{"type": "treemap", "steps": 3, "data": [5, 1, 3]}]}');
      expect(only<TreemapSeries>(tester).steps, 3);
      expect(find.byType(ChartLegend), findsOneWidget);
    });

    testWidgets('with groups takes colours by value when the description gives them', (
      WidgetTester tester,
    ) async {
      const String rows = '"data": [["a", 5, "G"], ["b", 2, "H"]]';
      await pumpChart(
        tester,
        '{"series": [{"type": "treemap", "colors": ["#FFFFFF", "#123456"], $rows}]}',
      );
      expect(only<TreemapSeries>(tester).colorColumn, 0);
      expect(only<TreemapSeries>(tester).colors, const <Color>[
        Color(0xFFFFFFFF),
        Color(0xFF123456),
      ]);
      expect(find.byType(ChartLegend), findsNothing);
      await pumpChart(tester, '{"series": [{"type": "treemap", "min": 0, $rows}]}');
      expect(only<TreemapSeries>(tester).colorColumn, 0);
      // The legend goes where the description puts it, or nowhere.
      await pumpChart(tester, '{"legend": "none", "series": [{"type": "treemap", $rows}]}');
      expect(only<TreemapSeries>(tester).colorColumn, isNull);
      expect(find.byType(ChartLegend), findsNothing);
      // The groups take the colours of the chart.
      await pumpChart(
        tester,
        '{"legend": "top", "colors": ["#AA0000", "#00AA00"], "series": [{"type": "treemap", '
        '$rows}]}',
      );
      expect(find.byType(ChartLegend), findsOneWidget);
      expect(
        tester.getCenter(find.byType(ChartLegend)).dy,
        lessThan(tester.getCenter(find.byType(TreemapSeries)).dy),
      );
      expect(ChartTheme.of(tester.element(find.byType(TreemapSeries))).palette, const <Color>[
        Color(0xFFAA0000),
        Color(0xFF00AA00),
      ]);
    });
  });

  group('a timeline', () {
    // Where bar [row] of series [id] is, in the plot.
    Offset bar(WidgetTester tester, ChartController controller, int id, int row) {
      final ChartView view = controller.view!;
      final ChartData data = all<BarSeries>(tester)[id].data;
      return Offset(
        view.x.toPixel((data.value(row) + data.value(row, 1)) / 2),
        view.y.toPixel(data.x(row)),
      );
    }

    testWidgets('lays its bars on lanes, with their texts at their starts', (
      WidgetTester tester,
    ) async {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      await pumpChart(tester, specSamples['timeline'], controller: controller);
      final Chart chart = only<Chart>(tester);
      expect(chart.x, isA<TimeScale>());
      expect(
        chart.y,
        isA<BandScale>()
            .having((BandScale s) => s.labels, 'labels', <String>[
              'Design',
              'Build',
              'Test',
              'Launch',
            ])
            .having((BandScale s) => s.reversed, 'reversed', isTrue)
            .having((BandScale s) => s.range, 'range', const FixedRange(-0.5, 3.5)),
      );
      expect(find.text('Design'), findsOneWidget, reason: 'the axis of the lanes');
      final List<BarSeries> bars = all<BarSeries>(tester);
      expect(bars.map((BarSeries b) => b.label), <String>['Done', 'Planned']);
      for (final BarSeries b in bars) {
        expect(b.direction, Axis.horizontal);
        expect(b.baseColumn, 1);
        expect(b.width, const BarWidth(min: 6, max: 20));
        expect((b.widthFactor, b.cornerRadius, b.roundBase, b.step), (0.6, 3.0, true, 1.0));
      }
      expect(find.byType(ChartLegend), findsOneWidget, reason: 'two named series');
      final List<ChartDataLabels> labels = all<ChartDataLabels>(tester);
      expect(labels.map((ChartDataLabels l) => l.series), <int>[0, 1]);
      for (final ChartDataLabels l in labels) {
        expect(l.position, ChartDataLabelPosition.insideBase);
        expect(l.overflow, ChartLabelOverflow.ellipsis);
      }
      ChartHit mark(int index) =>
          ChartHit(x: 0, y: 0, position: Offset.zero, distance: 0, index: index);
      expect(labels[0].format!(mark(0)), 'Sketches');
      expect(labels[1].format!(mark(2)), 'Release');

      // Every bar is found where it is, the two of Design on their own.
      final Set<(Object?, int?)> found = <(Object?, int?)>{};
      for (final (int id, int rows) in <(int, int)>[(0, 3), (1, 3)]) {
        for (int row = 0; row < rows; row++) {
          final ChartHit hit = controller
              .hitTest(bar(tester, controller, id, row), mode: ChartHitMode.nearest)
              .first;
          expect((hit.series?.id, hit.index), (id, row));
          expect(hit.rect!.height, closeTo(20, 0.001));
          found.add((hit.series?.id, hit.index));
        }
      }
      expect(found, hasLength(6));

      // The tooltip names the bar and says when it starts, ends and how long it lasts.
      final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
      await hover(tester, plot + bar(tester, controller, 0, 2));
      expect(find.text('Backend'), findsOneWidget);
      expect(find.text('Done: '), findsOneWidget);
      expect(find.text('2026-03-09 – 2026-03-20 (11 days)'), findsOneWidget);
    });

    testWidgets('of numbers lies along a linear axis, and pans and zooms', (
      WidgetTester tester,
    ) async {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      await pumpChart(
        tester,
        '{"zoom": true, "grid": false, "x": {"suffix": " km", "title": "Distance"}, '
        '"y": {"title": "Stage"}, '
        '"series": [{"type": "timeline", "data": [["One", 0, 40], ["Two", 40, 95.5]]}]}',
        controller: controller,
      );
      final Chart chart = only<Chart>(tester);
      expect(chart.x, isA<LinearScale>());
      expect(chart.x.limits, const ChartLimits.data(padding: 0.02));
      expect(find.byType(ChartPanZoom), findsOneWidget);
      expect(find.byType(ChartGrid), findsNothing);
      expect(find.byType(ChartDataLabels), findsNothing, reason: 'no row has a text');
      expect(find.byType(ChartLegend), findsNothing);
      expect(find.text('Distance'), findsOneWidget);
      expect(find.text('Stage'), findsOneWidget);
      final Offset plot = tester.getTopLeft(find.byType(BarSeries));
      await hover(tester, plot + bar(tester, controller, 0, 1));
      // No text: the lane is the title. No duration for numbers.
      expect(find.text('Two'), findsNWidgets(2), reason: 'the axis label and the tooltip');
      // Written as the other values of a JsonChart are.
      expect(find.text('40 km – 95.50 km'), findsOneWidget);
    });

    testWidgets('says how long a bar lasts in the largest unit that fits', (
      WidgetTester tester,
    ) async {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      Future<void> lasts(String start, String end, String text) async {
        await pumpChart(
          tester,
          '{"series": [{"type": "timeline", "data": [["a", "$start", "$end"]]}]}',
          controller: controller,
        );
        final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
        await hover(tester, plot + bar(tester, controller, 0, 0));
        expect(find.textContaining('($text)'), findsOneWidget, reason: '$start to $end');
      }

      await lasts('2026-03-01', '2026-03-02', '1 day');
      await lasts('2026-03-01T08:00', '2026-03-01T13:00', '5 h');
      await lasts('2026-03-01T08:00', '2026-03-01T09:30', '1.5 h');
      await lasts('2026-03-01T08:00', '2026-03-01T08:45', '45 min');
      await lasts('2026-03-01T08:00:00', '2026-03-01T08:00:30', '30 s');
      await lasts('2026-03-01T12:00', '2026-03-04T00:00', '2.5 days');
    });

    testWidgets('writes its dates as the ChartLocale says', (WidgetTester tester) async {
      const ChartLocaleData german = ChartLocaleData.symbols(
        decimal: ',',
        months: <String>[
          'Jan', 'Feb', 'März', 'Apr', 'Mai', 'Juni', 'Juli', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez', //
        ],
        dayFirst: true,
      );
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(
          ChartLocale(
            data: german,
            child: JsonChart(specSamples['timeline'], controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
      await hover(tester, plot + bar(tester, controller, 0, 2));
      expect(find.text('9 März 2026 – 20 März 2026 (11 days)'), findsOneWidget);
    });
  });

  testWidgets('a treemap and a timeline are drawn from right to left', (WidgetTester tester) async {
    for (final String name in <String>['treemap', 'timeline']) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 400, height: 300, child: JsonChart(specSamples[name])),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: name);
      for (final Offset at in <Offset>[const Offset(200, 150), const Offset(60, 120)]) {
        await hover(tester, at);
        expect(tester.takeException(), isNull, reason: '$name at $at');
      }
      expect(find.byType(ChartTooltip), findsOneWidget);
    }
    // The lanes are on the right, where a line of text begins.
    expect(
      tester.getCenter(find.text('Design')).dx,
      greaterThan(tester.getCenter(find.byType(ChartGrid)).dx),
    );
  });

  testWidgets('the description of a chart is what a screen reader reads', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await pumpChart(tester, specSamples['bars']);
    expect(find.bySemanticsLabel(RegExp('^Revenue grew in every quarter')), findsOneWidget);
    await pumpChart(tester, specSamples['stacked']);
    expect(find.bySemanticsLabel(RegExp('^Sales by channel')), findsWidgets);
    semantics.dispose();
  });
}
