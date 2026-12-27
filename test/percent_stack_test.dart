import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

void main() {
  List<ChartData> stack(List<List<double>> values) =>
      ChartData.stacked(values.map(ChartData.fromValues).toList(), percent: true);

  test('every x has its own total, original counts and matching edges', () {
    final ChartData a = ChartData.fromXY([10, 15, 20], [30, 60, 10]);
    final ChartData b = ChartData.fromXY([10, 15, 20], [20, 40, 30]);
    final List<ChartData> layers = ChartData.stacked([a, b], percent: true);
    expect(layers.first.valueColumns, 3);
    expect(layers.first.shareAt(0), (value: 30.0, percent: 60.0));
    expect(layers.last.shareAt(1), (value: 40.0, percent: 40.0));
    expect(layers.first.shareAt(2), (value: 10.0, percent: 25.0));
    expect(layers.first.shareAt(0, column: 1), isNull);
    expect(layers.last.value(2, 2), 30);
    expect(layers.last.x(2), 20);
    for (int i = 0; i < 3; i++) {
      expect(layers.first.value(i, 1), 0);
      expect(layers.last.value(i, 1), layers.first.y(i));
      expect(layers.last.y(i), 100);
    }
    expect(a.y(0), 30);
    expect(a.shareAt(0), isNull);
    final ChartData ordinary = ChartData.stacked([a, b]).last;
    expect(ordinary.shareAt(0), isNull);
    expect(ordinary.valueColumns, 2);
    expect(ordinary.y(0), 50);
    a.clear();
    b.dispose();
    expect(layers.first.shareAt(0), (value: 30.0, percent: 60.0));
    expect(layers.last.shareAt(0), (value: 20.0, percent: 40.0));
  });

  test('empty, zero and missing rows do not create or steal a share', () {
    expect(stack([]), isEmpty);
    expect(stack([[], []]).map((d) => d.length), [0, 0]);
    final List<ChartData> result = stack([
      [0, double.nan, 2, 0],
      [0, double.nan, double.nan, 5],
    ]);
    for (final ChartData layer in result) {
      for (int i = 0; i < 2; i++) {
        expect(layer.y(i), 0);
        expect(layer.value(i, 1), 0);
        expect(layer.shareAt(i), (value: 0.0, percent: 0.0));
      }
    }
    expect(result.last.shareAt(2), (value: 0.0, percent: 0.0));
    expect(result.last.value(2, 1), 100);
    expect(result.last.shareAt(3), (value: 5.0, percent: 100.0));
    expect(
      stack([
        [2],
      ]).single.y(0),
      100,
    );
  });

  test('rounding, tiny samples and totals beyond double.maxFinite', () {
    final List<ChartData> layers = stack([
      [1, double.maxFinite, double.minPositive],
      [1, double.maxFinite, double.minPositive],
      [1, 0, 0],
    ]);
    expect(layers[1].shareAt(0)!.percent, closeTo(100 / 3, 1e-10));
    for (final int i in [1, 2]) {
      expect(layers[0].y(i), 50);
      expect(layers[1].y(i), 100);
      expect(layers[2].value(i, 1), 100);
    }
    final math.Random random = math.Random(35);
    final List<ChartData> many = stack([
      for (int k = 0; k < 15; k++) [for (int i = 0; i < 100; i++) random.nextDouble()],
    ]);
    for (int i = 0; i < 100; i++) {
      double base = 0;
      for (final ChartData layer in many) {
        expect(layer.value(i, 1), base);
        expect(layer.y(i), inInclusiveRange(base, 100));
        base = layer.y(i);
      }
      expect(base, 100);
    }
  });

  test('checks alignment, sign and infinity, also in release mode', () {
    for (final double value in [-1.0, double.infinity, double.negativeInfinity]) {
      expect(
        () => stack([
          [value],
        ]),
        throwsArgumentError,
      );
    }
    expect(
      () => stack([
        [1],
        [1, 2],
      ]),
      throwsArgumentError,
    );
    expect(
      () => ChartData.stacked([
        ChartData.fromValues([1]),
        ChartData.fromValues([1], start: 2),
      ], percent: true),
      throwsArgumentError,
    );
  });

  testWidgets('bars and areas paint a 60/40 split for both 50 and 100 units', (tester) async {
    const Color red = Color(0xFFFF0000), green = Color(0xFF00FF00);
    final layers = stack([
      [30, 60],
      [20, 40],
    ]);
    for (final bool area in [true, false]) {
      final pixel = await renderPixels(
        tester,
        Chart(
          x: const LinearScale(range: FixedRange(-0.5, 1.5)),
          y: const LinearScale(range: FixedRange(0, 100)),
          children: [
            for (final (i, color) in [red, green].indexed)
              if (area)
                LineSeries(
                  data: layers[i],
                  baseColumn: 1,
                  fillColor: color,
                  width: 0,
                  isolate: false,
                )
              else
                BarSeries(data: layers[i], baseColumn: 1, color: color, isolate: false),
          ],
        ),
      );
      for (final int x in [110, 290]) {
        expect(pixel(x, 118), green.toARGB32());
        expect(pixel(x, 122), red.toARGB32());
      }
    }
  });

  testWidgets('marks, hits and tooltips keep the original value and own share', (tester) async {
    for (final bool area in [true, false]) {
      final layers = stack([
        [2, 5],
        [1, 3],
      ]);
      final c = ChartController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        host(
          Chart(
            controller: c,
            children: [
              for (final d in layers)
                if (area) LineSeries(data: d, baseColumn: 1) else BarSeries(data: d, baseColumn: 1),
              const ChartDataLabels(),
              const ChartCrosshair(),
              const ChartTooltip(),
            ],
          ),
        ),
      );
      c.focus.value = const ChartFocus(x: 1);
      await tester.pump();
      expect(find.text('5 (62.50%)'), findsOneWidget);
      expect(find.text('3 (37.50%)'), findsOneWidget);
      final ChartHit top = c.hitsAt(1).singleWhere((h) => h.value == 100);
      expect(top.share, (value: 3.0, percent: 37.5));
      expect(top.base, 62.5);
      final marks = <ChartShare?>[];
      c.series.last.visitMarks(c.view!, (mark) {
        marks.add(mark.share);
        return true;
      });
      expect(marks.last, top.share);
      c.focus.value = const ChartFocus(x: 0);
      await tester.pump();
      expect(find.text('1 (33.33%)'), findsOneWidget);
    }
  });

  test('a change in count alone updates a tooltip', () {
    ChartHitSet hits(double count) => ChartHitSet([
      ChartHit(
        x: 0,
        y: 50,
        position: Offset.zero,
        distance: 0,
        share: (value: count, percent: 50.0),
      ),
    ]);
    expect(hits(2), hits(2));
    expect(hits(2), isNot(hits(3)));
  });
}
