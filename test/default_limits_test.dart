import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

/// How far a user gets on a scale that was given no `limits`.
void main() {
  // Values at 0, 10, … 100.
  ChartData tens() => ChartData.generate(11, (int i) => (i * 10.0, i * 10.0));

  Future<ChartController> pump(
    WidgetTester tester, {
    ChartScale x = const LinearScale(),
    ChartScale y = const LinearScale(),
    ChartData? data,
    bool panY = false,
    List<Widget> more = const <Widget>[],
  }) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          x: x,
          y: y,
          left: const <Widget>[ChartAxis(extent: ChartAxisExtent.fixed(40))],
          bottom: const <Widget>[ChartAxis()],
          children: <Widget>[
            const ChartGrid(),
            LineSeries(data: data ?? tens()),
            ChartPanZoom(panY: panY),
            ...more,
          ],
        ),
      ),
    );
    return c;
  }

  Matcher around(double min, double max) => isA<ChartRange>()
      .having((ChartRange r) => r.min, 'min', moreOrLessEquals(min, epsilon: 1e-6))
      .having((ChartRange r) => r.max, 'max', moreOrLessEquals(max, epsilon: 1e-6));

  // How much of the window shows data between [first] and [last].
  double filled(ChartScaleController scale, double first, double last) =>
      (math.min(scale.max, last) - math.max(scale.min, first)) / (scale.max - scale.min);

  testWidgets('a pan ends when the first or the last value is in the middle', (
    WidgetTester tester,
  ) async {
    final ChartController c = await pump(tester);
    expect(c.x.range, const ChartRange(0, 100));
    expect(c.x.panRoom, (50.0, 50.0));
    c.x.panBy(30);
    expect(c.x.range, around(30, 130));
    c.x.panBy(500);
    expect(c.x.range, around(50, 150));
    expect(c.x.panRoom, (100.0, 0.0));
    expect(c.x.canPanBy(1), isFalse);
    expect(c.x.canPanBy(-1), isTrue);
    c.x.panBy(-1e9);
    expect(c.x.range, around(-50, 50));
    expect(c.x.canPanBy(-1), isFalse);

    // Zoomed in, half of the plot still shows data at the end.
    c.x.jumpTo(40, 60);
    c.x.panBy(1000);
    expect(c.x.range, around(90, 110));
  });

  testWidgets('zooming out ends at ten times the data', (WidgetTester tester) async {
    final ChartController c = await pump(tester);
    c.x.zoomBy(0.5);
    expect(c.x.range, around(-50, 150));
    expect(c.x.canZoomBy(0.5), isTrue);
    c.x.zoomBy(1e-6);
    expect(c.x.range, around(-450, 550));
    expect(c.x.canZoomBy(0.99), isFalse);
    expect(c.x.canZoomBy(1.01), isTrue);
    // With all of the data in half of the plot or less, none of it is panned
    // out of view.
    c.x.panBy(1e6);
    expect(c.x.range, around(0, 1000));
    c.x.panBy(-1e6);
    expect(c.x.range, around(-900, 100));
    c.x.zoomBy(10, anchor: 50);
    expect(c.x.max - c.x.min, moreOrLessEquals(100, epsilon: 1e-6));
  });

  testWidgets('zooming in next to the data does not lose it', (WidgetTester tester) async {
    final ChartController c = await pump(tester);
    c.x.zoomBy(0.2);
    expect(c.x.range, around(-200, 300));
    // Fifty times around a place without data: the window goes to the edge of
    // the data and has half of it filled.
    c.x.zoomBy(50, anchor: -150);
    expect(c.x.range, around(-5, 5));
    c.x.resetToAuto();
    c.x.zoomBy(0.2);
    c.x.zoomBy(50, anchor: 290);
    expect(c.x.range, around(95, 105));
    // Around a place in the data the anchor stays where it is.
    c.x.resetToAuto();
    c.x.zoomBy(4, anchor: 20);
    expect(c.x.range, around(15, 40));
  });

  testWidgets('the window a scale opens with counts as much as the data', (
    WidgetTester tester,
  ) async {
    // A chart of a whole day at three in the morning.
    final ChartController c = await pump(
      tester,
      x: const LinearScale(range: FixedRange(0, 24)),
      data: ChartData.generate(4, (int i) => (i.toDouble(), 1.0 + i)),
    );
    c.x.panBy(100);
    expect(c.x.range, around(12, 36));
    c.x.panBy(-100);
    expect(c.x.range, around(-12, 12));
    c.x.zoomBy(1e-3);
    expect(c.x.max - c.x.min, moreOrLessEquals(240, epsilon: 1e-6));

    // A window on a part of the data can still go over all of it.
    final ChartController part = await pump(
      tester,
      x: const LinearScale(range: FixedRange(80, 100)),
    );
    part.x.panBy(-1000);
    expect(part.x.range, around(-10, 10));
  });

  testWidgets('code shows any window, and from there the user gets back', (
    WidgetTester tester,
  ) async {
    final ChartController c = await pump(tester);
    c.x.jumpTo(500, 600);
    expect(c.x.range, const ChartRange(500, 600));
    expect(c.x.canPanBy(1), isFalse, reason: 'not further away');
    expect(c.x.canPanBy(-1), isTrue);
    c.x.panBy(20);
    expect(c.x.range, const ChartRange(500, 600));
    c.x.zoomBy(2);
    expect(c.x.range, around(525, 575));
    c.x.panBy(-100);
    expect(c.x.range, around(425, 475));

    unawaited(c.x.animateTo(-900, -700));
    await tester.pumpAndSettle();
    expect(c.x.range, around(-900, -700));

    // Wider than a user can make it: in is open, further out is not.
    c.x.jumpTo(-4000, 4000);
    expect(c.x.range, const ChartRange(-4000, 4000));
    expect(c.x.canZoomBy(0.5), isFalse);
    c.x.zoomBy(0.5);
    expect(c.x.range, const ChartRange(-4000, 4000));
    c.x.zoomBy(2);
    expect(c.x.range, around(-2000, 2000));
  });

  testWidgets('ChartLimits() lets the user go anywhere', (WidgetTester tester) async {
    final ChartController c = await pump(tester, x: const LinearScale(limits: ChartLimits()));
    expect(c.x.panRoom, (double.infinity, double.infinity));
    c.x.panBy(1e6);
    expect(c.x.range, around(1e6, 1e6 + 100));
    c.x.zoomBy(1e-4);
    expect(c.x.max - c.x.min, moreOrLessEquals(1e6, epsilon: 1e-3));
    expect(const LinearScale(limits: ChartLimits()), isNot(const LinearScale()));
    expect(const LinearScale(), const LinearScale());
  });

  testWidgets('a chart without data has nothing to stay near', (WidgetTester tester) async {
    final ChartController c = await pump(
      tester,
      x: const LinearScale(range: FixedRange(0, 10)),
      data: ChartData(),
    );
    c.x.panBy(100);
    expect(c.x.range, around(100, 110));
    c.x.zoomBy(1e-3);
    expect(c.x.max - c.x.min, moreOrLessEquals(10000, epsilon: 1e-6));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the limits hold in scale space', (WidgetTester tester) async {
    final ChartController c = await pump(
      tester,
      y: const LogScale(),
      data: ChartData.fromXY(<double>[0, 1, 2], <double>[1, 100, 10000]),
      panY: true,
    );
    expect(c.y.range, around(1, 10000));
    c.y.panBy(50);
    expect(c.y.scaledMin, moreOrLessEquals(2, epsilon: 1e-9));
    expect(c.y.scaledMax, moreOrLessEquals(6, epsilon: 1e-9));
    c.y.zoomBy(1e-9);
    expect(c.y.scaledMax - c.y.scaledMin, moreOrLessEquals(40, epsilon: 1e-9));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a scale that fits what is visible can be panned and zoomed too', (
    WidgetTester tester,
  ) async {
    final ChartController c = await pump(
      tester,
      y: const LinearScale(range: FitVisibleRange(padding: 0)),
      panY: true,
    );
    c.x.jumpTo(0, 20);
    await tester.pump();
    expect(c.y.range, around(0, 20));
    c.y.panBy(1000);
    // All of the data counts, not only what the x window shows.
    expect(c.y.range, around(90, 110));
    c.y.zoomBy(1e-6);
    expect(c.y.max - c.y.min, moreOrLessEquals(1000, epsilon: 1e-6));
  });

  testWidgets(
    'a swipe leaves half of the plot filled',
    (WidgetTester tester) async {
      for (final ChartScale x in const <ChartScale>[LinearScale(), LinearScale(reversed: true)]) {
        final ChartController c = await pump(tester, x: x);
        for (final Offset swipe in const <Offset>[Offset(200, 0), Offset(-200, 0)]) {
          await tester.flingFrom(const Offset(220, 100), swipe, 3000);
          await tester.pumpAndSettle();
          expect(filled(c.x, 0, 100), moreOrLessEquals(0.5, epsilon: 1e-6), reason: '$x $swipe');
          expect(c.isInteracting, isFalse);
        }
        // A gentle one stays inside the data and ends by friction.
        c.x.jumpTo(40, 60);
        await tester.flingFrom(const Offset(220, 100), const Offset(60, 0), 300);
        await tester.pumpAndSettle();
        expect(filled(c.x, 0, 100), 1);
        expect(c.x.max - c.x.min, moreOrLessEquals(20, epsilon: 1e-9));
        await tester.pumpWidget(const SizedBox());
      }
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'a fling goes on into rows that a loader adds on its way',
    (WidgetTester tester) async {
      final ChartData data = ChartData.generate(101, (int i) => (i.toDouble(), 1.0 * (i % 7)));
      final ChartController c = await pump(
        tester,
        x: const LinearScale(range: FixedRange(80, 100)),
        data: data,
        more: <Widget>[
          ChartLoader(
            data: data,
            prefetch: 1,
            onLoadBefore: () async {
              final double first = data.x(0);
              data.prependAll(
                List<double>.generate(50, (int i) => first - 50 + i),
                List<double>.filled(50, 3),
              );
              return first > -2000;
            },
          ),
        ],
      );
      c.x.jumpTo(0, 20);
      await tester.pump();
      await tester.flingFrom(const Offset(100, 100), const Offset(250, 0), 6000);
      await tester.pumpAndSettle();
      // Without the new rows the fling had ended at -10.
      expect(c.x.min, lessThan(-60));
      expect(filled(c.x, data.x(0), 100), 1);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('a drag past the end of the data turns the page', (WidgetTester tester) async {
    final PageController pages = PageController(initialPage: 1);
    addTearDown(pages.dispose);
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final ChartData data = tens();
    await tester.pumpWidget(
      host(
        PageView(
          controller: pages,
          children: <Widget>[
            const SizedBox(),
            Chart(
              controller: c,
              children: <Widget>[
                LineSeries(data: data),
                const ChartPanZoom(yieldAtLimits: true),
              ],
            ),
            const SizedBox(),
          ],
        ),
      ),
    );
    Future<void> drag() async {
      final TestGesture finger = await tester.startGesture(const Offset(350, 150));
      for (int i = 0; i < 15; i++) {
        await finger.moveBy(const Offset(-20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await tester.pumpAndSettle();
    }

    await drag();
    expect(pages.page, 1);
    expect(c.x.range, around(50, 150));
    await drag();
    expect(pages.page, 2);
  });

  // Zooming out used to end in an exception on a date axis and in a frozen
  // app on a category axis.
  group('zooming out without an end', () {
    for (final (String name, ChartScale scale) in <(String, ChartScale)>[
      ('time', const TimeScale(limits: ChartLimits())),
      ('time in UTC', const TimeScale(utc: true, limits: ChartLimits())),
      ('band', const BandScale(limits: ChartLimits())),
      ('linear', const LinearScale(limits: ChartLimits())),
      ('log', const LogScale(limits: ChartLimits())),
    ]) {
      testWidgets(name, (WidgetTester tester) async {
        final double start = DateTime.utc(2026).chartValue;
        final ChartController c = await pump(
          tester,
          x: scale,
          data: ChartData.generate(
            8,
            (int i) => (scale is TimeScale ? start + i * 86400e3 : 1.0 + i, 3.0 * i),
          ),
        );
        final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
        // Next to the axis, so that the window moves to one side as well.
        await tester.sendEventToBinding(mouse.hover(const Offset(60, 100)));
        double span = c.x.scaledMax - c.x.scaledMin;
        for (int i = 0; i < 400; i++) {
          await tester.sendEventToBinding(mouse.scroll(const Offset(0, 600)));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'after ${i + 1} notches');
          expect(c.view!.x.ticks.length, lessThan(60), reason: 'after ${i + 1} notches');
          span = math.max(span, c.x.scaledMax - c.x.scaledMin);
        }
        expect(span, greaterThan(1e200));
      });
    }

    testWidgets('every series, on both axes', (WidgetTester tester) async {
      final ChartData data = ChartData(valueColumns: 4)
        ..addRow(1, <double>[2, 4, 1, 3])
        ..addRow(2, <double>[3, 5, 2, 4])
        ..addRow(3, <double>[1, 6, 1, 5]);
      const ChartLimits anywhere = ChartLimits();
      for (final ChartScale y in const <ChartScale>[
        LogScale(limits: anywhere, ticks: LogTicks(minor: true)),
        LinearScale(limits: anywhere, ticks: LinearTicks(minorCount: 4)),
      ]) {
        for (final Widget series in <Widget>[
          LineSeries(data: data, pointRadius: 3),
          LineSeries(data: data, curve: LineCurve.smooth, fillColor: const Color(0xFF000000)),
          LineSeries(data: data, curve: LineCurve.step, dash: const <double>[4, 3]),
          LineSeries(data: data, baseColumn: 1),
          BarSeries(data: data, cornerRadius: 3),
          BarSeries(data: data, baseColumn: 1, direction: Axis.horizontal),
          ScatterSeries(data: data),
          ScatterSeries(data: data, sizeColumn: 1),
          CandlestickSeries(data: data),
          HeatmapSeries(data: data, cornerRadius: 2),
        ]) {
          await tester.pumpWidget(
            host(
              Chart(
                key: UniqueKey(),
                x: const LinearScale(limits: anywhere),
                y: y,
                left: const <Widget>[ChartAxis()],
                bottom: const <Widget>[ChartAxis()],
                children: <Widget>[
                  const ChartGrid(minor: true),
                  series,
                  const ChartDataLabels(),
                  const ChartReferenceLine.y(2),
                  const ChartPanZoom(zoomY: true),
                  const ChartCrosshair(mode: ChartHitMode.nearest),
                  const ChartTooltip(),
                ],
              ),
            ),
          );
          final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
          await tester.sendEventToBinding(mouse.hover(const Offset(220, 120)));
          for (int i = 0; i < 80; i++) {
            await tester.sendEventToBinding(mouse.scroll(const Offset(0, 1500)));
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: '${series.runtimeType} on a ${y.runtimeType}, after ${i + 1} notches',
            );
          }
          await tester.sendEventToBinding(mouse.removePointer());
        }
      }
    });
  });
}
