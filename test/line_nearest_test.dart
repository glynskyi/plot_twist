import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// Count both individual projections and the endpoints of range checks.
class _CountingScale extends LinearScale {
  const _CountingScale(this.onProject);

  final VoidCallback onProject;

  @override
  double transform(double value) {
    onProject();
    return value;
  }
}

ChartView _view({bool reversed = false, ChartScale y = const LinearScale()}) => ChartView(
  size: const Size(400, 300),
  chartRect: const Rect.fromLTWH(0, 0, 400, 300),
  scales: {
    kChartX: ChartScaleView(
      id: kChartX,
      scale: LinearScale(reversed: reversed),
      scaledMin: 0,
      scaledMax: 100,
      extent: 400,
      direction: Axis.horizontal,
    ),
    kChartY: ChartScaleView(
      id: kChartY,
      scale: y,
      scaledMin: 0,
      scaledMax: y is LogScale ? 2 : 100,
      extent: 300,
      direction: Axis.vertical,
    ),
  },
);

ChartHit? _closest(
  ChartData data,
  ChartView view,
  Offset position, {
  double radius = double.infinity,
  int column = 0,
}) {
  final hits = <ChartHit>[];
  LineSeriesPainter(data: data, column: column).collectHits(
    ChartHitQuery(position: position, view: view, mode: ChartHitMode.nearest, maxDistance: radius),
    hits,
  );
  return hits.isEmpty ? null : hits.single;
}

void main() {
  test('a single spike between sampled rows is selectable by its exact screen position', () {
    final data = ChartData.generate(1000001, (i) => (i / 10000, i == 500003 ? 93.0 : 3.0));
    addTearDown(data.dispose);
    int projections = 0;
    final view = _view(y: _CountingScale(() => projections++));
    final pointer = view.toPixel(data.x(500003), 93);
    projections = 0;
    expect(_closest(data, view, pointer, radius: 8)?.index, 500003);
    expect(projections, lessThan(200), reason: 'prune ranges outside the search radius');
    data.setValue(500003, 3);
    expect(_closest(data, view, pointer, radius: 8), isNull);
    data.setValue(500024, 93);
    expect(_closest(data, view, pointer, radius: 8)?.index, 500024);
  });

  test('unlimited distance searches beyond a 24 pixel strip and a finite radius is inclusive', () {
    final data = ChartData.fromXY([25, 50, 62, 63], [0, 0, 0, 90]);
    addTearDown(data.dispose);
    final view = _view();
    final pointer = view.toPixel(50, 90);
    expect(_closest(data, view, pointer)?.index, 3);
    expect(_closest(data, view, pointer, radius: 52)?.distance, 52);
    expect(_closest(data, view, pointer, radius: 51.9), isNull);
  });

  test('a point exactly on a diagonal radius is included despite rounding', () {
    final data = ChartData.fromXY([50], [50]);
    addTearDown(data.dispose);
    final view = _view();
    const delta = Offset(2, 3);
    final pointer = view.toPixel(50, 50) + delta;
    expect(_closest(data, view, pointer, radius: delta.distance)?.index, 0);
    expect(_closest(data, view, pointer, radius: delta.distance - 1e-10), isNull);
  });

  test('unsorted rows are matched by distance on both axes', () {
    final data = ChartData.fromXY([51, 50, 5], [80, 0, 80]);
    addTearDown(data.dispose);
    final view = _view();
    expect(_closest(data, view, view.toPixel(50, 80), radius: 5)?.index, 0);
  });

  test('duplicate x values and ties pick the earliest matching row', () {
    final data = ChartData.generate(4096, (i) => (50.0, i == 7 || i == 3961 ? 90.0 : 3.0));
    addTearDown(data.dispose);
    final view = _view();
    expect(_closest(data, view, view.toPixel(50, 90), radius: 0)?.index, 7);
  });

  test('matches a full scan with log Y, reversed X, missing values and multiple columns', () {
    final rng = math.Random(235);
    final data = ChartData(valueColumns: 2);
    addTearDown(data.dispose);
    for (int i = 0; i < 10000; i++) {
      final y = i % 7 == 0 ? double.nan : (i < 1600 ? -1.0 : 1 + rng.nextDouble() * 99);
      data.addRow(i / 100, [0, y]);
    }
    final view = _view(y: const LogScale(), reversed: true);
    for (int trial = 0; trial < 40; trial++) {
      final pointer = Offset(rng.nextDouble() * 400, rng.nextDouble() * 300);
      final radius = trial.isEven ? double.infinity : 4.0;
      int? expected;
      double best = radius;
      for (int i = 0; i < data.length; i++) {
        final pixel = view.toPixel(data.x(i), data.value(i, 1));
        final distance = (pixel - pointer).distance;
        if (pixel.isFinite && distance <= radius && (expected == null || distance < best)) {
          best = distance;
          expected = i;
        }
      }
      expect(
        _closest(data, view, pointer, radius: radius, column: 1)?.index,
        expected,
        reason: 'at $pointer within $radius',
      );
    }
  });

  testWidgets('a point crosshair and its tooltip agree on the same dense sample', (tester) async {
    final data = ChartData.generate(100001, (i) => (i / 1000, i == 50003 ? 90.0 : 3.0));
    addTearDown(data.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          x: const LinearScale(range: FixedRange(0, 100)),
          y: const LinearScale(range: FixedRange(0, 100)),
          children: [
            LineSeries(data: data),
            const ChartCrosshair.point(),
            ChartTooltip(builder: (_, hits) => Text('Sample ${hits.single.index}')),
          ],
        ),
      ),
    );
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(203, 30)));
    await tester.pump();
    expect(find.text('Sample 50003'), findsOneWidget);
  });
}
