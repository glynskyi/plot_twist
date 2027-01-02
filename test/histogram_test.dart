import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

void main() {
  HistogramData sample(List<double> values, {int? bins, double? binWidth}) {
    final data = ChartData.fromValues(values);
    addTearDown(data.dispose);
    final counts = ChartData.histogram(data, bins: bins, binWidth: binWidth);
    addTearDown(counts.dispose);
    return counts;
  }

  List<ChartBin> read(HistogramData h) => List.generate(h.length, h.binAt);
  List<int> frequencies(HistogramData h) => read(h).map((b) => b.count).toList();

  test('bins include the left edge, empty intervals and the final right edge', () {
    final h = sample([9, 0, 3, 12, 1, 0, 3], bins: 4);
    expect(h.binWidth, 3);
    expect(h.sampleCount, 7);
    expect(frequencies(h), [3, 2, 0, 2]);
    expect(h.binAt(1), (lower: 3.0, upper: 6.0, count: 2, includesUpper: false));
    expect(h.binAt(3), (lower: 9.0, upper: 12.0, count: 2, includesUpper: true));
    expect(h.x(2), 7.5);
    expect(h.y(2), 0);
    expect(h.nearestIndex(3), 1);
    expect(h.nearestIndex(12), 3);
    expect(() => h.binAt(-1), throwsRangeError);
    expect(() => h.binAt(4), throwsRangeError);
  });

  test('automatic count uses only finite observations, independent of order', () {
    final h = sample([9, 4, double.nan, 2, 3, double.negativeInfinity, 1, double.infinity]);
    expect(h.sampleCount, 5);
    expect(h.length, 4);
    expect(frequencies(h), [2, 2, 0, 1]);
    expect(sample([double.nan, double.infinity]).isEmpty, isTrue);
    expect(sample([]).sampleCount, 0);
    final constant = sample([5, 5, 5], bins: 8);
    expect(read(constant).single, (lower: 4.5, upper: 5.5, count: 3, includesUpper: true));
    expect(sample([1, 2, 3, 4]).length, 3);
  });

  test('fixed width aligns negative and decimal samples on shared edges', () {
    final h = sample([-0.2, -0.1, 0, 0.1, 0.2, 0.3, 0.4], binWidth: 0.1);
    expect(frequencies(h), [1, 1, 1, 1, 1, 2]);
    expect(h.binAt(0).lower, closeTo(-0.2, 1e-12));
    expect(h.binAt(5).upper, closeTo(0.4, 1e-12));
    expect(h.nearestIndex(0.3), 5);
    final shifted = sample([-17, -10, -5, 7, 9], binWidth: 10);
    expect(frequencies(shifted), [1, 2, 2]);
    expect(shifted.x(0), -15);
    expect(shifted.binAt(2).upper, 10);
    expect(sample([0.3, 0.3], binWidth: 0.1).length, 1);
  });

  test('narrow bins keep distinct labels and an exact limit does not widen a bin', () {
    final h = sample([125.01, 125.02], bins: 1);
    expect(h.binAt(0).interval(), '[125.01, 125.02]');
    expect(h.binAt(0).interval(decorate: (s) => '$s s'), '[125.01 s, 125.02 s]');
    final exact = sample([0, 10000], binWidth: 1);
    expect(exact.length, HistogramData.maxBins);
    expect(exact.binWidth, 1);
    expect(exact.binAt(exact.length - 1).count, 1);
    final tiny = sample([-1e-17, 1e-17], binWidth: 1);
    expect(frequencies(tiny), [1, 1]);
  });

  test('extreme finite observations do not overflow the centres', () {
    const edge = double.maxFinite;
    final h = sample([-edge, 0, edge], bins: 4);
    expect(frequencies(h), [1, 0, 1, 1]);
    for (int i = 0; i < h.length; i++) {
      expect(h.x(i).isFinite, isTrue);
      expect(h.binAt(i).lower.isFinite, isTrue);
      expect(h.binAt(i).upper.isFinite, isTrue);
    }
  });

  test('rejects invalid configurations and bounds the allocation for distant outliers', () {
    final source = ChartData.fromValues([1, 2]);
    addTearDown(source.dispose);
    for (final n in [0, -1, HistogramData.maxBins + 1]) {
      expect(() => ChartData.histogram(source, bins: n), throwsRangeError);
    }
    for (final width in [0.0, -1.0, double.infinity, double.nan]) {
      expect(() => ChartData.histogram(source, binWidth: width), throwsArgumentError);
    }
    expect(() => ChartData.histogram(source, bins: 2, binWidth: 1), throwsArgumentError);
    expect(() => ChartData.histogram(source, column: 1), throwsRangeError);
    final spread = sample([-1e18, 1e18], binWidth: 1e-10);
    expect(spread.length, lessThanOrEqualTo(HistogramData.maxBins));
    expect(spread.binWidth, greaterThan(1e-10));
    expect(frequencies(spread).reduce((a, b) => a + b), 2);
  });

  test('live counts follow the selected column, ignore x, and detach on disposal', () {
    final source = ChartData.fromColumns([
      [99, 99, 99],
      [1, 4, 9],
    ]);
    addTearDown(source.dispose);
    final h = ChartData.histogram(source, column: 1, binWidth: 5);
    int changes = 0;
    h.addListener(() => changes++);
    source.setValue(0, -100);
    expect(changes, 0);
    source.setValue(0, 5, column: 1);
    expect(frequencies(h), [1, 2]);
    source.addRow(-123, [1, 10]);
    expect(frequencies(h), [1, 3]);
    // Expanding the range moves the old maximum into the bin on its right.
    source.addRow(-1000, [1, 12]);
    expect(frequencies(h), [1, 2, 2]);
    expect(changes, 3);
    expect(() => h.clear(), throwsUnsupportedError);
    expect(() => h.setValue(0, 8), throwsUnsupportedError);
    expect(() => h.add(1, 1), throwsUnsupportedError);
    expect(() => h.replaceAll([1], [1]), throwsUnsupportedError);
    h.dispose();
    source.clear();
    expect(changes, 3);
  });

  test('mixed edits match a fresh histogram after every update', () {
    final source = ChartData();
    addTearDown(source.dispose);
    final random = math.Random(170);
    double next() => random.nextInt(8) == 0 ? double.nan : random.nextInt(100) / 5 - 10;
    for (final (bins, width) in <(int?, double?)>[(null, null), (7, null), (null, 2.5)]) {
      final h = ChartData.histogram(source, bins: bins, binWidth: width);
      for (int i = 0; i < 250; i++) {
        switch (source.isEmpty ? 0 : random.nextInt(10)) {
          case 1:
            source.setValue(random.nextInt(source.length), next());
          case 2:
            source.prependRows(
              [-1],
              [
                [next()],
              ],
            );
          case 3:
            source.removeFirst(1);
          case 4:
            source.removeLast(1);
          case 5:
            source.replaceAll([2, 1], [next(), next()]);
          default:
            source.add(i.toDouble(), next());
        }
        final fresh = ChartData.histogram(source, bins: bins, binWidth: width);
        expect(read(h), read(fresh), reason: 'edit $i, bins $bins, width $width');
        expect(frequencies(h).fold<int>(0, (a, b) => a + b), h.sampleCount);
        fresh.dispose();
      }
      h.dispose();
    }
  });

  testWidgets('bars meet at interval edges, expose counts and follow live edits', (tester) async {
    final data = ChartData.fromValues([0, 2, 5, 5, 9, 10]);
    final c = ChartController();
    addTearDown(data.dispose);
    addTearDown(c.dispose);
    const red = Color(0xFFFF0000);
    const blue = Color(0xFF0000FF);
    final pixel = await renderPixels(
      tester,
      Chart(
        controller: c,
        x: const LinearScale(range: FixedRange(0, 10)),
        y: const LinearScale(range: FixedRange(0, 5)),
        children: [
          HistogramSeries(
            data: data,
            bins: 2,
            label: 'Count',
            colorOf: (i, x, y) => i == 0 ? red : blue,
          ),
          const ChartCrosshair(),
          const ChartTooltip(),
        ],
      ),
    );
    expect(pixel(199, 240), red.toARGB32());
    expect(pixel(200, 240), blue.toARGB32());
    expect(c.hitsAt(4.99).single.bin?.count, 2);
    final second = c.hitsAt(5).single;
    expect(second.index, 1);
    expect(second.bin?.count, 4);
    expect(second.rect, const Rect.fromLTRB(200, 60, 400, 300));
    expect(c.series.single.valueAt(5), 4);
    expect(c.series.single.bounds()!.x, const ChartRange(0, 10));
    c.focus.value = const ChartFocus(x: 5);
    await tester.pumpAndSettle();
    expect(find.text('[5, 10]'), findsOneWidget);
    data.setValue(1, 6);
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
    expect(c.hitsAt(0).single.bin?.count, 1);
    c.x.jumpTo(0, 5);
    await tester.pump();
    expect(c.hitsAt(2).single.rect!.width, closeTo(400, .01));
    data.add(6, 20);
    await tester.pump();
    expect(c.series.single.bounds()!.x, const ChartRange(0, 20));
    expect(c.hitsAt(2).single.rect!.width, closeTo(800, .01));
  });

  testWidgets('changing bins, source and single-bin width updates the same chart', (tester) async {
    final a = ChartData.fromValues([2, 6, 9]);
    final b = ChartData.fromValues([4, 4]);
    final c = ChartController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    addTearDown(c.dispose);
    Future<void> pump(ChartData data, double width) => tester.pumpWidget(
      host(
        Chart(
          controller: c,
          children: [HistogramSeries(data: data, binWidth: width)],
        ),
      ),
    );
    await pump(a, 2);
    expect(c.series.single.bounds()!.x, const ChartRange(2, 10));
    await pump(a, 5);
    expect(c.series.single.bounds()!.x, const ChartRange(0, 10));
    await pump(b, 5);
    expect(c.series.single.bounds()!.x, const ChartRange(0, 5));
    a.clear();
    await tester.pump();
    expect(c.hitsAt(3).single.bin?.count, 2);
    b.clear();
    await tester.pump();
    expect(c.hitsAt(3), isEmpty);
    b.add(0, 6);
    await tester.pump();
    expect(c.hitsAt(7).single.bin?.count, 1);
    await tester.pumpWidget(const SizedBox());
    b.add(0, 5);
    expect(tester.takeException(), isNull);
  });
}
