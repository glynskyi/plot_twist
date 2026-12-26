import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

/// What the default tooltip writes for the layers of a stack, and for marks
/// that start away from zero without being one.
void main() {
  // Everything the tooltip says, line by line. A line has two texts, and a
  // title above the lines has one.
  List<String> lines(WidgetTester tester) {
    final List<String> texts = tester
        .widgetList<Text>(
          find.descendant(of: find.byType(ChartTooltip), matching: find.byType(Text)),
        )
        .map((Text t) => t.data!)
        .toList();
    return <String>[
      if (texts.length.isOdd) texts.removeAt(0),
      for (int i = 0; i < texts.length; i += 2) '${texts[i]}${texts[i + 1]}',
    ];
  }

  // One row per list, one layer per number in it.
  List<ChartData> stack(List<List<double>> rows, {bool diverging = false}) =>
      ChartData.stacked(<ChartData>[
        for (int layer = 0; layer < rows.first.length; layer++)
          ChartData.fromValues(<double>[for (final List<double> row in rows) row[layer]]),
      ], diverging: diverging);

  Future<ChartController> pump(
    WidgetTester tester,
    List<Widget> series, {
    double at = 1,
    ChartHitMode mode = ChartHitMode.nearestX,
    Map<Object, ChartScale> yScales = const <Object, ChartScale>{},
  }) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          yScales: yScales,
          children: <Widget>[
            ...series,
            ChartCrosshair(mode: mode),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    c.focus.value = ChartFocus(x: at);
    await tester.pump();
    return c;
  }

  testWidgets('bars and areas show the size of each layer', (WidgetTester tester) async {
    final List<ChartData> layers = stack(<List<double>>[
      <double>[1, 1, 1],
      <double>[5, 2, 1],
    ]);
    for (final bool area in <bool>[false, true]) {
      await pump(tester, <Widget>[
        for (final (int i, ChartData data) in layers.indexed)
          area
              ? LineSeries(data: data, baseColumn: 1, label: 'L$i')
              : BarSeries(data: data, baseColumn: 1, label: 'L$i'),
      ]);
      expect(lines(tester), <String>['L0: 5', 'L1: 2', 'L2: 1'], reason: 'areas: $area');
    }
  });

  testWidgets('losses are written as losses', (WidgetTester tester) async {
    for (final bool diverging in <bool>[false, true]) {
      final List<ChartData> layers = stack(<List<double>>[
        <double>[1, 1, 1, 1],
        <double>[4, -3, 2, -1],
      ], diverging: diverging);
      await pump(tester, <Widget>[
        for (final (int i, ChartData data) in layers.indexed)
          BarSeries(data: data, baseColumn: 1, label: 'L$i'),
      ]);
      expect(lines(tester), <String>['L0: 4', 'L1: -3', 'L2: 2', 'L3: -1'], reason: '$diverging');
    }
  });

  testWidgets('a layer of nothing is 0 and does not hide the ones above it', (
    WidgetTester tester,
  ) async {
    final List<ChartData> layers = stack(<List<double>>[
      <double>[1, 1, 1, 1],
      <double>[5, 0, double.nan, 3],
    ]);
    await pump(tester, <Widget>[
      for (final (int i, ChartData data) in layers.indexed)
        BarSeries(data: data, baseColumn: 1, label: 'L$i'),
    ]);
    expect(lines(tester), <String>['L0: 5', 'L1: 0', 'L2: 0', 'L3: 3']);
  });

  testWidgets('taking the layers apart leaves no error in the last digits', (
    WidgetTester tester,
  ) async {
    // 0.1 + 0.2 + 3 - 0.30000000000000004 and the like.
    final List<ChartData> layers = stack(<List<double>>[
      <double>[1, 1, 1, 1],
      <double>[0.1, 0.2, 3, 1e6],
    ]);
    await pump(tester, <Widget>[
      for (final (int i, ChartData data) in layers.indexed)
        BarSeries(data: data, baseColumn: 1, label: 'L$i'),
    ]);
    expect(lines(tester), <String>['L0: 0.100', 'L1: 0.200', 'L2: 3', 'L3: 1,000,000']);
  });

  testWidgets('a crosshair that picks one bar shows the size of that one', (
    WidgetTester tester,
  ) async {
    final List<ChartData> layers = stack(<List<double>>[
      <double>[1, 1, 1],
      <double>[50, 20, 10],
    ]);
    for (final Axis direction in Axis.values) {
      final bool lying = direction == Axis.horizontal;
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        host(
          Chart(
            controller: c,
            children: <Widget>[
              for (final (int i, ChartData data) in layers.indexed)
                BarSeries(data: data, baseColumn: 1, direction: direction, label: 'L$i'),
              const ChartCrosshair.point(),
              const ChartTooltip(),
            ],
          ),
        ),
      );
      final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
      final ChartView view = c.view!;
      for (final (double value, String line) in <(double, String)>[
        (25, 'L0: 50'),
        (60, 'L1: 20'),
        (75, 'L2: 10'),
      ]) {
        await tester.sendEventToBinding(
          mouse.hover(
            lying
                ? Offset(view.x.toPixel(value), view.y.toPixel(1))
                : Offset(view.x.toPixel(1), view.y.toPixel(value)),
          ),
        );
        await tester.pump();
        expect(lines(tester), <String>[line], reason: '$direction');
      }
      await tester.sendEventToBinding(mouse.removePointer());
    }
  });

  testWidgets('a rose chart shows the size of a layer', (WidgetTester tester) async {
    final List<ChartData> layers = stack(<List<double>>[
      <double>[30, 20, 10],
      <double>[10, 20, 30],
      <double>[20, 20, 20],
    ]);
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          angle: const ChartScale.band(labels: <String>['a', 'b', 'c']),
          children: <Widget>[
            for (final (int i, ChartData data) in layers.indexed)
              RoseSeries(data: data, baseColumn: 1, label: 'L$i'),
            const ChartCrosshair.point(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    int seen = 0;
    for (final ChartSeries series in c.series) {
      final List<ChartHit> marks = <ChartHit>[];
      series.visitMarks(c.view!, (ChartHit mark) {
        marks.add(mark);
        return true;
      });
      for (final ChartHit mark in marks) {
        await tester.sendEventToBinding(
          mouse.hover(mark.sector!.pointAt(mark.sector!.middleAngle, mark.sector!.middleRadius)),
        );
        await tester.pump();
        final double size = mark.value - mark.base!;
        expect(lines(tester), <String>[
          <String>['a', 'b', 'c'][mark.x.round()],
          '${series.label}: ${size.round()}',
        ]);
        seen++;
      }
    }
    expect(seen, 9);
  });

  testWidgets('marks that stand on nothing keep their value', (WidgetTester tester) async {
    final ChartData plain = ChartData.fromValues(<double>[90, 120, 105]);
    // Above or below 100, side by side.
    await pump(tester, <Widget>[
      BarSeries(data: plain, baseline: 100, step: 0.5, offset: -0.25, label: 'a'),
      BarSeries(data: plain, baseline: 100, step: 0.5, offset: 0.25, label: 'b'),
    ]);
    expect(lines(tester), unorderedEquals(<String>['a: 120', 'b: 120']));

    // Low to high, and a band between two lines.
    final ChartData range = ChartData(valueColumns: 2)
      ..addRow(0, <double>[20, 10])
      ..addRow(1, <double>[21, 12]);
    await pump(tester, <Widget>[
      BarSeries(data: range, baseColumn: 1, label: 'bar'),
      LineSeries(data: range, baseColumn: 1, label: 'band'),
    ]);
    expect(lines(tester), <String>['bar: 21', 'band: 21']);

    // A waterfall: each bar starts where the one before it ended.
    final ChartData steps = ChartData(valueColumns: 2)
      ..addRow(0, <double>[10, 0])
      ..addRow(1, <double>[25, 10])
      ..addRow(2, <double>[18, 25]);
    await pump(tester, <Widget>[BarSeries(data: steps, baseColumn: 1, label: 'sum')]);
    expect(lines(tester), <String>['sum: 25']);

    // Ends that meet on two scales are not the same place.
    await pump(
      tester,
      <Widget>[
        BarSeries(data: ChartData.fromValues(<double>[12, 12, 12]), label: 'rain'),
        BarSeries(data: range, baseColumn: 1, yScale: 'right', label: 'range'),
      ],
      yScales: const <Object, ChartScale>{'right': LinearScale()},
    );
    expect(lines(tester), <String>['rain: 12', 'range: 21']);
  });

  testWidgets('a layer above a hidden one keeps the running total', (WidgetTester tester) async {
    // The marks of a hidden series are nowhere to be seen, so nothing tells
    // this bar from a range. An app that hides a layer stacks the others anew.
    final List<ChartData> layers = stack(<List<double>>[
      <double>[1, 1],
      <double>[5, 2],
    ]);
    await pump(tester, <Widget>[
      BarSeries(data: layers[0], baseColumn: 1, label: 'L0', visible: false),
      BarSeries(data: layers[1], baseColumn: 1, label: 'L1'),
    ]);
    expect(lines(tester), <String>['L1: 7']);
  });

  testWidgets('the content works outside a chart as well', (WidgetTester tester) async {
    const ChartHit low = ChartHit(x: 1, y: 5, base: 0, position: Offset.zero, distance: 0);
    const ChartHit high = ChartHit(x: 1, y: 7, base: 5, position: Offset.zero, distance: 0);
    Future<List<String?>> texts(List<ChartHit> hits) async {
      await tester.pumpWidget(
        host(
          Builder(builder: (BuildContext context) => ChartTooltip.defaultBuilder(context, hits)),
        ),
      );
      return tester.widgetList<Text>(find.byType(Text)).map((Text t) => t.data).toList();
    }

    expect(await texts(<ChartHit>[high]), <String>['7'], reason: 'nothing to compare it with');
    expect(await texts(<ChartHit>[low]), <String>['5']);
  });

  testWidgets('a tooltip follows data that changes under a pointer that rests', (
    WidgetTester tester,
  ) async {
    // The top of the upper layer stays at 8 while the border below it moves.
    final ChartData lower = ChartData(valueColumns: 2)..addRow(0, <double>[5, 0]);
    final ChartData upper = ChartData(valueColumns: 2)..addRow(0, <double>[8, 5]);
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          y: const LinearScale(range: FixedRange(0, 10)),
          children: <Widget>[
            BarSeries(data: lower, baseColumn: 1, label: 'lower'),
            BarSeries(data: upper, baseColumn: 1, label: 'upper'),
            const ChartCrosshair.point(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(Offset(200, c.view!.y.toPixel(7.5))));
    await tester.pump();
    expect(lines(tester), <String>['upper: 3']);
    lower.setValue(0, 6);
    upper.setValue(0, 6, column: 1);
    await tester.pump();
    expect(lines(tester), <String>['upper: 2']);

    // A cell of a heatmap stays in its place when its value changes.
    final ChartData cells = ChartData(valueColumns: 2)..addRow(0, <double>[1, 2]);
    await tester.pumpWidget(
      host(
        Chart(
          key: UniqueKey(),
          controller: c,
          children: <Widget>[
            HeatmapSeries(data: cells, label: 'cells'),
            const ChartCrosshair.point(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.sendEventToBinding(mouse.hover(const Offset(201, 250)));
    await tester.pump();
    expect(lines(tester).single, endsWith(': 1'));
    cells.setValue(0, 7);
    await tester.pump();
    expect(lines(tester).single, endsWith(': 7'));
    expect(tester.takeException(), isNull);
  });
}
