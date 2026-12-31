import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

class _ReadCounter extends ChartData {
  int reads = 0;
  bool get listening => hasListeners;

  @override
  double value(int index, [int column = 0]) {
    reads++;
    return super.value(index, column);
  }
}

void main() {
  test('the window counts rows, keeps their x positions and restarts after a gap', () {
    final ChartData samples = ChartData.fromXY(
      <double>[1, 2, 8, 8, 9, 15, 20, 33, 40, 50, 60],
      <double>[3, 5, 1, 6, double.nan, 7, 2, 3, double.infinity, 4, 5],
    );
    final ChartData mean = ChartData.movingAverage(samples, window: 3);
    addTearDown(mean.dispose);
    expect(
      List<double>.generate(mean.length, mean.x),
      List<double>.generate(samples.length, samples.x),
    );
    expect(List<double>.generate(mean.length, mean.y), <Object>[
      isNaN,
      isNaN,
      3,
      4,
      isNaN,
      isNaN,
      isNaN,
      4,
      isNaN,
      isNaN,
      isNaN,
    ]);
    expect(mean.valueExtent(), const ChartRange(3, 4));
    expect(mean.interpolate(9), isNull);
    samples.add(65, 6);
    expect(mean.y(11), 5);
  });

  test('only selected columns matter and each change sends one notification', () {
    final ChartData data = ChartData.fromRows(<List<double>>[
      <double>[7, 1, 3],
      <double>[8, 3, 5],
      <double>[9, 5, 9],
    ]);
    final ChartData mean = ChartData.movingAverage(data, window: 2, columns: <int>[2, 1]);
    int calls = 0;
    mean.addListener(() => calls++);
    expect(mean.valueColumns, 2);
    expect(mean.y(1), 4);
    expect(mean.value(1, 1), 2);
    data.setValue(1, 100);
    expect(calls, 0);
    data.setValue(1, 7, column: 2);
    expect(calls, 1);
    expect(mean.y(1), 5);
    expect(mean.y(2), 8);
    expect(mean.value(2, 1), 4);
    data.addRows(
      <double>[3, 4],
      <List<double>>[
        <double>[10, 11],
        <double>[7, 9],
        <double>[11, 13],
      ],
    );
    expect(calls, 2);
    expect(mean.y(4), 12);
    expect(mean.value(4, 1), 8);
    expect(() => mean.addRow(5, <double>[1, 2]), throwsUnsupportedError);
    expect(() => mean.setValue(0, 0), throwsUnsupportedError);
    expect(() => mean.clear(), throwsUnsupportedError);
    mean.dispose();
    data.addRow(5, <double>[12, 12, 12]);
    expect(calls, 2);
    expect(mean.length, 5);
  });

  test('rejects invalid windows and columns, including on an empty source', () {
    final ChartData data = ChartData();
    expect(() => ChartData.movingAverage(data, window: 0), throwsRangeError);
    expect(() => ChartData.movingAverage(data, window: -1), throwsRangeError);
    expect(() => ChartData.movingAverage(data, window: 1, columns: <int>[]), throwsArgumentError);
    expect(() => ChartData.movingAverage(data, window: 1, columns: <int>[1]), throwsRangeError);
    expect(() => ChartData.exponentialMovingAverage(data, window: 0), throwsRangeError);
    expect(
      () => ChartData.exponentialMovingAverage(data, window: 2, columns: <int>[]),
      throwsArgumentError,
    );
    expect(
      () => ChartData.exponentialMovingAverage(data, window: 2, columns: <int>[-1]),
      throwsRangeError,
    );
    expect(
      () => LineSeries(data: data, movingAverage: 2, exponentialMovingAverage: 3),
      throwsAssertionError,
    );
  });

  test('EMA seeds each selected column independently and restarts after gaps', () {
    final ChartData data = ChartData.fromColumns(<List<double>>[
      <double>[1, 2, 3, 10, 4, double.infinity, 3, 6, 9, 0],
      <double>[10, 10, 10, 10, 10, 10, 10, 10, 10, 10],
      <double>[6, 9, 3, double.nan, 0, 3, 6, 1, 3, 0],
    ]);
    final ChartData ema = ChartData.exponentialMovingAverage(data, window: 3, columns: <int>[2, 0]);
    int calls = 0;
    ema.addListener(() => calls++);
    expect(List<double>.generate(10, ema.y), <Object>[
      isNaN,
      isNaN,
      6,
      isNaN,
      isNaN,
      isNaN,
      3,
      2,
      2.5,
      1.25,
    ]);
    expect(List<double>.generate(10, (i) => ema.value(i, 1)), <Object>[
      isNaN,
      isNaN,
      2,
      6,
      5,
      isNaN,
      isNaN,
      isNaN,
      6,
      3,
    ]);
    data.setValue(1, 200, column: 1);
    expect(calls, 0);
    data.setValue(2, 9);
    expect(calls, 1);
    expect(ema.value(4, 1), 5.5);
    expect(ema.value(8, 1), 6);
    expect(() => ema.removeLast(1), throwsUnsupportedError);
    ema.dispose();
    data.clear();
    expect(ema.length, 10);
  });

  test('EMA keeps a finite seed and can cross between opposite extreme values', () {
    const double m = double.maxFinite;
    final ChartData data = ChartData.fromValues(<double>[m, m, m, -m, 4]);
    final ChartData ema = ChartData.exponentialMovingAverage(data, window: 3);
    addTearDown(ema.dispose);
    expect(ema.y(2), m);
    expect(ema.y(3), 0);
    expect(ema.y(4), 2);
  });

  test('EMA reuses a partial seed and the preceding result on every live update', () {
    final _ReadCounter data = _ReadCounter();
    final ChartData ema = ChartData.exponentialMovingAverage(data, window: 9999);
    addTearDown(ema.dispose);
    data.addAll(List<double>.generate(9999, (i) => i.toDouble()), List<double>.filled(9999, 1));
    expect(ema.y(9998), 1);
    data.reads = 0;
    data.setValue(9998, 10000);
    expect(ema.y(9998), 2);
    data.add(9999, 5002);
    expect(ema.y(9999), 3);
    data.setValue(9999, 10002);
    data.setValue(9999, 15002);
    expect(ema.y(9999), 5);
    expect(data.reads, lessThan(10));
  });

  test('filling a gap immediately after correcting a partial EMA seed keeps the correction', () {
    final ChartData data = ChartData.fromValues(<double>[1, 2, double.nan, 8]);
    final ChartData ema = ChartData.exponentialMovingAverage(data, window: 3);
    addTearDown(ema.dispose);
    data.setValue(0, 4);
    data.setValue(2, 6);
    expect(ema.y(2), 4);
    expect(ema.y(3), 6);
  });

  test('an EMA stops when its stored value and the remaining inputs match again', () {
    final _ReadCounter data = _ReadCounter();
    data.addAll(List<double>.generate(10000, (i) => i.toDouble()), List<double>.filled(10000, 1));
    final ChartData ema = ChartData.exponentialMovingAverage(data, window: 3);
    addTearDown(ema.dispose);
    data.reads = 0;
    data.setValue(0, 4);
    expect(ema.y(2), 2);
    expect(ema.y(3), 1.5);
    expect(ema.y(9999), 1);
    expect(data.reads, lessThan(100));
    data.reads = 0;
    data.removeFirst(1);
    expect(ema.y(1), isNaN);
    expect(ema.y(2), 1);
    expect(ema.x(2), 3);
    expect(data.reads, lessThan(100));
    data.setValue(9998, 3);
    expect(ema.y(9998), 2);
  });

  test('EMA corrects history beyond the period and stops at the next gap', () {
    final _ReadCounter data = _ReadCounter();
    data.addAll(List<double>.generate(10000, (i) => i.toDouble()), List<double>.filled(10000, 0));
    data.setValue(5, double.nan);
    final ChartData ema = ChartData.exponentialMovingAverage(data, window: 3);
    final ChartData mean = ChartData.movingAverage(ema, window: 2);
    addTearDown(ema.dispose);
    addTearDown(mean.dispose);
    expect(ema.minMax(0, ema.length), (0, 0));
    data.reads = 0;
    data.setValue(0, 12);
    expect(data.reads, lessThan(10));
    expect(ema.y(4), 1);
    expect(mean.y(4), 1.5);
    expect(ema.y(7), isNaN);
    expect(ema.minMax(0, ema.length), (0, 4));
    data.setValue(5, -9);
    expect(ema.y(5), -4);
    expect(ema.y(7), -1);
    expect(mean.y(7), -1.5);
    expect(ema.minMax(0, ema.length), (-4, 4));
    data.setValue(5, double.nan);
    expect(ema.y(8), 0);
    expect(ema.minMax(0, ema.length), (0, 4));
  });

  test('a large window can trade and advance without rescanning the history', () {
    final _ReadCounter data = _ReadCounter();
    final List<double> samples = List<double>.generate(100000, (i) => i.toDouble());
    data.addAll(samples, samples);
    final ChartData mean = ChartData.movingAverage(data, window: 10000);
    addTearDown(mean.dispose);
    // Prime the min/max index, then check it after an edit and an append.
    expect(mean.minMax(0, mean.length), (4999.5, 94999.5));
    data.reads = 0;
    data.setValue(99999, 109999);
    expect(mean.minMax(0, mean.length), (4999.5, 95000.5));
    data.add(100000, 100000);
    expect(mean.minMax(0, mean.length), (4999.5, 95001.5));
    expect(data.reads, lessThan(10));

    data.setValue(117, -99883);
    expect(mean.minMax(0, mean.length), (4989.5, 95001.5));
    expect(mean.y(10116), 5106.5);
    expect(mean.y(10117), 5117.5);
    data.setValue(117, double.nan);
    expect(mean.minMax(0, mean.length), (5117.5, 95001.5));
    expect(mean.argMinMax(0, mean.length), (10117, 100000));
  });

  test('an outlier leaving the window does not erase the small values beside it', () {
    final ChartData data = ChartData.fromValues(<double>[1e20, 1, 2, 3, 4]);
    final ChartData mean = ChartData.movingAverage(data, window: 3);
    addTearDown(mean.dispose);
    expect(mean.y(3), 2);
    expect(mean.y(4), 3);
  });

  test('a finite average survives a sum larger than a double', () {
    final ChartData data = ChartData.fromValues(<double>[1e308, 1e308, 1e308, 6, 9, 12]);
    final ChartData mean = ChartData.movingAverage(data, window: 3);
    addTearDown(mean.dispose);
    expect(mean.y(2), 1e308);
    expect(mean.y(5), 9);
    data.replaceAll(<double>[0, 1, 2], List<double>.filled(3, double.maxFinite));
    expect(mean.y(2), double.maxFinite);
  });

  test('a second average follows the first across changes at both ends', () {
    final ChartData data = ChartData.fromValues(<double>[1, 2, 3, 4, 5]);
    final ChartData first = ChartData.movingAverage(data, window: 3);
    final ChartData second = ChartData.movingAverage(first, window: 2);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    expect(second.y(3), 2.5);
    data.removeFirst(1);
    expect(second.y(2), isNaN);
    expect(second.y(3), 3.5);
    data.prependAll(<double>[-1, 0], <double>[0, 1]);
    expect(second.y(3), 1.5);
    data.removeLast(1);
    data.setValue(4, 10);
    expect(second.y(4), 3.5);
  });

  test('a nested source edit preserves both changes', () {
    final ChartData data = ChartData.fromValues(<double>[1, 2, 3, 4, 5]);
    bool nested = false;
    data.addListener(() {
      if (nested) return;
      nested = true;
      data.add(5, 6);
    });
    final ChartData mean = ChartData.movingAverage(data, window: 2);
    addTearDown(mean.dispose);
    data.setValue(0, 6);
    expect(mean.y(1), 4);
    expect(mean.y(5), 5.5);
  });

  for (final int window in <int>[1, 2, 7, 1000]) {
    test('mixed edits agree with a fresh average over $window rows', () {
      final math.Random random = math.Random(123);
      final ChartData data = ChartData();
      final ChartData mean = ChartData.movingAverage(data, window: window);
      final ChartData ema = ChartData.exponentialMovingAverage(data, window: window);
      addTearDown(mean.dispose);
      addTearDown(ema.dispose);
      double sample() => random.nextInt(12) == 0 ? double.nan : random.nextDouble() * 10 - 5;
      for (int step = 0; step < 300; step++) {
        final int count = 1 + random.nextInt(8);
        final List<double> ys = List<double>.generate(count, (_) => sample());
        List<double> xs(int start) =>
            List<double>.generate(count, (int i) => (start + i).toDouble());
        switch (data.isEmpty ? 0 : random.nextInt(10)) {
          case 0 || 1 || 2:
            data.addAll(xs(data.firstOrdinal + data.length), ys);
          case 3:
            data.prependAll(xs(data.firstOrdinal - count), ys);
          case 4:
            data.removeFirst(count);
          case 5:
            data.removeLast(count);
          case 6:
            data.setValue(random.nextInt(data.length), sample());
          case 7 || 8:
            data.setValue(data.length - 1, sample());
          case 9:
            if (random.nextBool()) {
              data.clear();
            } else {
              data.replaceAll(xs(0).reversed.toList(), ys);
            }
        }
        expect(mean.length, data.length);
        expect(mean.firstOrdinal, data.firstOrdinal);
        expect(mean.isSorted, data.isSorted);
        expect(ema.length, data.length);
        expect(ema.firstOrdinal, data.firstOrdinal);
        expect(ema.isSorted, data.isSorted);
        double previous = double.nan;
        final double weight = 2 / (window + 1);
        for (int i = 0; i < data.length; i++) {
          expect(mean.x(i), data.x(i));
          expect(ema.x(i), data.x(i));
          double sum = 0;
          for (int j = i - window + 1; j >= 0 && j <= i; j++) {
            sum += data.y(j);
          }
          expect(
            mean.y(i),
            i + 1 < window || !sum.isFinite ? isNaN : closeTo(sum / window, 1e-12),
            reason: 'step $step, row $i',
          );
          previous = previous.isFinite
              ? weight * data.y(i) + (1 - weight) * previous
              : i + 1 >= window
              ? sum / window
              : double.nan;
          expect(
            ema.y(i),
            previous.isNaN ? isNaN : closeTo(previous, 1e-12),
            reason: 'EMA at step $step, row $i',
          );
        }
      }
    });
  }

  testWidgets('switching data, window or columns replaces the average and stops listening', (
    WidgetTester tester,
  ) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    final _ReadCounter data = _ReadCounter()..addAll(<double>[0, 1, 2], <double>[3, 6, 9]);
    final ChartData band = ChartData.fromColumns(<List<double>>[
      <double>[4, 5, 6],
      <double>[2, 3, 4],
      <double>[8, 9, 10],
    ]);
    Future<void> show(LineSeries line) =>
        tester.pumpWidget(host(Chart(controller: chart, children: <Widget>[line])));
    await show(LineSeries(data: data, movingAverage: 2));
    expect(data.listening, isTrue);
    expect(chart.hitsAt(2).single.value, 7.5);
    data.reads = 0;
    await show(LineSeries(data: data, movingAverage: 2, width: 3));
    expect(data.reads, 0, reason: 'restyling reuses the calculated rows');
    await show(LineSeries(data: data, movingAverage: 3));
    expect(chart.hitsAt(2).single.value, 6);
    await show(LineSeries(data: band, movingAverage: 3, column: 2, baseColumn: 1));
    expect(data.listening, isFalse);
    expect(chart.hitsAt(2).single.y, 9);
    expect(chart.hitsAt(2).single.base, 3);
    await show(LineSeries(data: band, movingAverage: 3, column: 2, baseColumn: 0));
    expect(chart.hitsAt(2).single.base, 5);
    await show(LineSeries(data: band, movingAverage: 3, column: 0));
    expect(chart.hitsAt(2).single.y, 5);
    await show(LineSeries(data: band));
    expect(chart.hitsAt(2).single.y, 6);
    await show(LineSeries(data: data, movingAverage: 2));
    await tester.pumpWidget(const SizedBox());
    expect(data.listening, isFalse);
  });

  testWidgets('switching from SMA to EMA updates both edges, ranges and hits', (tester) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    final ChartData data = ChartData.fromColumns(<List<double>>[
      <double>[1, 1, 1, 3],
      <double>[4, 4, 4, 16],
    ]);
    Future<void> show({int? simple, int? exponential}) => tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          children: <Widget>[
            LineSeries(
              data: data,
              column: 1,
              baseColumn: 0,
              movingAverage: simple,
              exponentialMovingAverage: exponential,
            ),
          ],
        ),
      ),
    );
    await show(simple: 3);
    expect(chart.hitsAt(3).single.y, 8);
    await show(exponential: 3);
    expect(chart.hitsAt(1), isEmpty);
    expect(chart.hitsAt(3).single.y, 10);
    expect(chart.hitsAt(3).single.base, 2);
    data.setValue(3, 10, column: 1);
    await tester.pump();
    expect(chart.series.single.bounds()!.y, const ChartRange(1, 7));
    await show(exponential: 1);
    expect(chart.hitsAt(3).single.y, 10);
    expect(chart.hitsAt(3).single.base, 3);
    await show();
    expect(chart.hitsAt(1).single.y, 4);
  });

  testWidgets('a moving average drives the line, hits and tooltip through live edits', (
    WidgetTester tester,
  ) async {
    final ChartController chart = ChartController();
    addTearDown(chart.dispose);
    final ChartData data = ChartData.fromValues(<double>[2, 4, 6, 8]);
    final List<double> shown = <double>[];
    await tester.pumpWidget(
      host(
        Chart(
          controller: chart,
          children: <Widget>[
            LineSeries(id: 'mean', data: data, movingAverage: 3),
            ChartTooltip(
              builder: (BuildContext context, List<ChartHit> hits) {
                shown.add(hits.single.value);
                return const SizedBox(width: 8, height: 8);
              },
            ),
          ],
        ),
      ),
    );
    final ChartSeries line = chart.seriesById('mean')!;
    expect(line.valueAt(1), isNull);
    expect(line.valueAt(2.5), 5);
    expect(line.bounds()!.y, const ChartRange(4, 6));
    expect(chart.hitsAt(1), isEmpty);
    expect(chart.hitsAt(3).single.index, 3);
    chart.focus.value = const ChartFocus(x: 3);
    await tester.pump();
    expect(shown, <double>[6]);
    data.setValue(3, 11);
    await tester.pump();
    expect(shown, <double>[6, 7]);
    data.add(4, 13);
    await tester.pump();
    expect(chart.hitsAt(4).single.value, 10);
    expect(line.bounds()!.y, const ChartRange(4, 10));
  });
}
