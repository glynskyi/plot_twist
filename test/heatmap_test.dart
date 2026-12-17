import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// In the 400 x 300 host, without axes, four rows of three values make cells
// of 100 by 100: row i is 100 pixels wide from 100 i on, and line j, counted
// from the bottom, 100 high down from 300 - 100 j.
const int _white = 0xFFFFFFFF;
const Color _blue = Color(0xFF0000FF);
const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const TextStyle _style = TextStyle(fontSize: 10, height: 1, color: Color(0xFF000000));

ChartData _grid() => ChartData.fromRows(<List<double>>[
  <double>[0, 1, 2],
  <double>[3, 4, 5],
  <double>[6, 7, 8],
  <double>[9, 10, double.nan],
]);

Widget _heatmap(
  ChartData data, {
  ChartController? controller,
  ChartScale x = const ChartScale.band(),
  ChartScale y = const ChartScale.band(),
  List<int>? columns,
  List<String>? labels,
  List<Color> colors = const <Color>[_blue, _red],
  double? min,
  double? max,
  int? steps = 2,
  ChartCellColor? colorOf,
  double? step,
  double gap = 0,
  double cornerRadius = 0,
  List<Widget> bottom = const <Widget>[],
  List<Widget> more = const <Widget>[],
}) => Chart(
  controller: controller,
  x: x,
  y: y,
  bottom: bottom,
  children: <Widget>[
    HeatmapSeries(
      data: data,
      columns: columns,
      labels: labels,
      colors: colors,
      min: min,
      max: max,
      steps: steps,
      colorOf: colorOf,
      step: step,
      gap: gap,
      cornerRadius: cornerRadius,
      label: 'Heat',
    ),
    ...more,
  ],
);

HeatmapSeriesPainter _painter(
  ChartData data, {
  List<int>? columns,
  double? min,
  double? max,
  int? steps,
  double? step,
  ChartValueFormatter? format,
}) => HeatmapSeriesPainter(
  data: data,
  columns: columns,
  colors: const <Color>[_blue, _red],
  min: min,
  max: max,
  steps: steps,
  step: step,
  format: format,
);

/// The rectangles of the data labels the chart paints, with their texts.
List<Rect> _labels(WidgetTester tester) {
  final RenderObject layer = tester.renderObject(
    find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
  );
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  layer.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return <Rect>[
    for (final RecordedInvocation call in canvas.invocations)
      if (call.invocation.memberName == #drawParagraph)
        (call.invocation.positionalArguments[1] as Offset) &
            Size(
              (call.invocation.positionalArguments[0] as ui.Paragraph).longestLine,
              (call.invocation.positionalArguments[0] as ui.Paragraph).height,
            ),
  ];
}

void main() {
  testWidgets('a cell stands at its row and its value column, in the colour of its value', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(tester, _heatmap(_grid()));
    expect(tester.takeException(), isNull);
    int cell(int row, int line) => pixel(50 + 100 * row, 250 - 100 * line);
    // Two bands from 0 to 10: below 5 the first colour, from 5 the second.
    expect(cell(0, 0), _blue.toARGB32());
    expect(cell(0, 2), _blue.toARGB32());
    expect(cell(1, 1), _blue.toARGB32());
    expect(cell(1, 2), _red.toARGB32(), reason: '5 is in the upper band');
    expect(cell(2, 0), _red.toARGB32());
    expect(cell(3, 1), _red.toARGB32());
    // A value of NaN leaves its cell out.
    expect(cell(3, 2), _white);
    // Without a gap the cells touch, and fill the plot to its edges.
    expect(pixel(0, 299), _blue.toARGB32());
    expect(pixel(99, 150), _blue.toARGB32());
    expect(pixel(100, 150), _blue.toARGB32());
    expect(pixel(199, 99), _red.toARGB32(), reason: 'row 1, the top line: 5');
    expect(pixel(199, 100), _blue.toARGB32(), reason: 'row 1, the middle line: 4');
    expect(pixel(200, 100), _red.toARGB32(), reason: 'row 2, the middle line: 7');
    expect(pixel(399, 299), _red.toARGB32());
  });

  testWidgets('the gap between two cells is whole pixels', (WidgetTester tester) async {
    int Function(int x, int y) pixel = await renderPixels(tester, _heatmap(_grid(), gap: 2));
    // One pixel off each side of every cell.
    expect(pixel(98, 250), _blue.toARGB32());
    expect(pixel(99, 250), _white);
    expect(pixel(100, 250), _white);
    expect(pixel(101, 250), _blue.toARGB32());
    expect(pixel(50, 201), _blue.toARGB32());
    expect(pixel(50, 200), _white);
    expect(pixel(50, 199), _white);
    expect(pixel(50, 198), _blue.toARGB32());

    // An odd gap is taken off the far side.
    pixel = await renderPixels(tester, _heatmap(_grid(), gap: 1));
    expect(pixel(98, 250), _blue.toARGB32());
    expect(pixel(99, 250), _white);
    expect(pixel(100, 250), _blue.toARGB32());
    expect(pixel(50, 299), _white);
    expect(pixel(50, 298), _blue.toARGB32());
    expect(pixel(50, 200), _blue.toARGB32());
  });

  testWidgets('every value has a shade of its own between the first colour and the last', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _heatmap(_grid(), steps: null),
    );
    int cell(int row, int line) => pixel(50 + 100 * row, 250 - 100 * line);
    expect(cell(0, 0), _blue.toARGB32(), reason: 'the lowest value');
    expect(cell(3, 1), _red.toARGB32(), reason: 'the highest value');
    int red(int argb) => (argb >> 16) & 0xFF;
    int blue(int argb) => argb & 0xFF;
    // More red and less blue with every step.
    final List<int> shades = <int>[
      for (int row = 0; row < 4; row++)
        for (int line = 0; line < 3; line++)
          if (!(row == 3 && line == 2)) cell(row, line),
    ];
    for (int i = 1; i < shades.length; i++) {
      expect(red(shades[i]), greaterThan(red(shades[i - 1])));
      expect(blue(shades[i]), lessThan(blue(shades[i - 1])));
    }
    // The value in the middle is halfway.
    expect(red(cell(1, 2)), closeTo(128, 4));
    expect(blue(cell(1, 2)), closeTo(128, 4));
  });

  test('min and max say which values the first and the last colour stand for', () {
    final ChartData data = _grid();
    HeatmapSeriesPainter painter = _painter(data);
    expect(painter.colorFor(0), _blue);
    expect(painter.colorFor(10), _red);
    expect(painter.colorFor(double.nan), isNull);

    // Values beyond them get the colour of the end they are beyond.
    painter = _painter(data, min: 4, max: 6);
    expect(painter.colorFor(0), _blue);
    expect(painter.colorFor(4), _blue);
    expect(painter.colorFor(6), _red);
    expect(painter.colorFor(10), _red);
    final Color middle = painter.colorFor(5)!;
    expect(middle.r, closeTo(0.5, 0.02));
    expect(middle.b, closeTo(0.5, 0.02));

    // Only one end given: the other is read off the data.
    painter = _painter(data, max: 20);
    expect(painter.colorFor(0), _blue);
    expect(painter.colorFor(10)!.r, closeTo(0.5, 0.02));

    // In steps, a band has one colour, and the bands share the range evenly.
    painter = _painter(data, steps: 5);
    expect(painter.colorFor(0), painter.colorFor(1.9));
    expect(painter.colorFor(2), isNot(painter.colorFor(1.9)));
    expect(painter.colorFor(0), _blue);
    expect(painter.colorFor(8), _red);
    expect(painter.colorFor(10), _red);

    // A new value in the data moves the range.
    painter = _painter(data);
    expect(painter.colorFor(10), _red);
    data.setValue(0, 30);
    expect(painter.colorFor(10), isNot(_red));
    expect(painter.colorFor(30), _red);

    // Data without a value has no colours, and one value has the middle one.
    expect(_painter(ChartData.fromRows(<List<double>>[])).colorFor(1), isNull);
    final Color only = _painter(
      ChartData.fromRows(<List<double>>[
        <double>[3, 3],
      ]),
    ).colorFor(3)!;
    expect(only.r, closeTo(0.5, 0.02));
  });

  testWidgets('a legend shows the colours with the values they stand for', (
    WidgetTester tester,
  ) async {
    List<String?> labels(HeatmapSeriesPainter painter) => <String?>[
      for (final ChartSeriesEntry entry in painter.entries) entry.label,
    ];
    // One entry for each band, named by its edges.
    HeatmapSeriesPainter painter = _painter(_grid(), steps: 5);
    expect(labels(painter), <String>['0 – 2', '2 – 4', '4 – 6', '6 – 8', '8 – 10']);
    expect(painter.entries.first.color, _blue);
    expect(painter.entries.last.color, _red);
    expect(painter.entries[2].color, painter.colorFor(5));
    // Five values when every value has a shade of its own.
    painter = _painter(_grid());
    expect(labels(painter), <String>['0.0', '2.5', '5.0', '7.5', '10.0']);
    expect(painter.entries[2].color, painter.colorFor(5));
    // As many decimals as tell the entries apart.
    expect(labels(_painter(_grid(), min: 0, max: 1, steps: 4)), <String>[
      '0.00 – 0.25',
      '0.25 – 0.50',
      '0.50 – 0.75',
      '0.75 – 1.00',
    ]);
    expect(labels(_painter(_grid(), min: 0, max: 400)), <String>['0', '100', '200', '300', '400']);
    expect(labels(_painter(_grid(), min: 0, max: 97, steps: 3)), <String>[
      '0 – 32',
      '32 – 65',
      '65 – 97',
    ]);
    expect(
      labels(_painter(_grid(), steps: 2, format: (double value) => '${value.round()} °C')),
      <String>['0 °C – 5 °C', '5 °C – 10 °C'],
    );
    expect(_painter(ChartData.fromRows(<List<double>>[])).entries, isEmpty);

    await tester.pumpWidget(
      host(_heatmap(_grid(), steps: 5, bottom: const <Widget>[ChartLegend()])),
    );
    expect(find.text('4 – 6'), findsOneWidget);
    expect(find.text('8 – 10'), findsOneWidget);
    expect(find.text('Heat'), findsNothing, reason: 'the colours stand for the series');
  });

  testWidgets('the cell under the pointer answers a position, with its value', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _heatmap(
          _grid(),
          controller: controller,
          gap: 1,
          labels: const <String>['low', 'mid', 'high'],
        ),
      ),
    );
    List<ChartHit> at(Offset position, {double maxDistance = double.infinity}) =>
        controller.hitTest(position, mode: ChartHitMode.nearest, maxDistance: maxDistance);

    final ChartHit hit = at(const Offset(130, 170)).single;
    expect(hit.x, 1);
    expect(hit.y, 1);
    expect(hit.value, 4, reason: 'the value of the cell, which is neither its x nor its y');
    expect(hit.index, 4);
    expect(hit.label, 'mid');
    expect(hit.color, _blue);
    expect(hit.rect, const Rect.fromLTRB(100, 100, 199, 199));
    expect(hit.position, const Offset(149.5, 100));
    expect(hit.distance, 0);
    expect(hit.series!.label, 'Heat');

    expect(at(const Offset(250, 250)).single.value, 6);
    expect(at(const Offset(250, 250)).single.color, _red);
    expect(at(const Offset(399, 101)).single.value, 10);
    // In the gap, the cell beside it is a pixel away.
    expect(at(const Offset(199.5, 150)).single.distance, closeTo(0.5, 1e-9));
    expect(at(const Offset(199.5, 150), maxDistance: 0.25), isEmpty);
    // A cell without a value is nothing to point at.
    expect(at(const Offset(350, 50)), isEmpty);
    // A cell is picked by position: there is not one at an x, or at a y.
    expect(controller.hitTest(const Offset(130, 170)), isEmpty);
    expect(controller.hitTest(const Offset(130, 170), mode: ChartHitMode.nearestY), isEmpty);
  });

  testWidgets('ChartCrosshair.point and a tooltip show the cell under the pointer', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        _heatmap(
          _grid(),
          labels: const <String>['low', 'mid', 'high'],
          more: const <Widget>[ChartCrosshair.point(), ChartTooltip()],
        ),
      ),
    );
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(130, 170)));
    await tester.pump();
    expect(find.text('mid: '), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    await tester.sendEventToBinding(mouse.hover(const Offset(330, 270)));
    await tester.pump();
    expect(find.text('low: '), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('4'), findsNothing);
    await tester.sendEventToBinding(mouse.hover(const Offset(350, 50)));
    await tester.pump();
    expect(find.text('high: '), findsNothing, reason: 'that cell has no value');
  });

  testWidgets('data labels write each value in the middle of its cell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        _heatmap(
          _grid(),
          more: const <Widget>[
            ChartDataLabels(position: ChartDataLabelPosition.center, style: _style),
          ],
        ),
      ),
    );
    final List<Rect> labels = _labels(tester);
    expect(labels, hasLength(11), reason: 'one for each cell that has a value');
    // Rows from the left, and in each the lines from the bottom.
    expect(labels[0].center, within<Offset>(distance: 0.01, from: const Offset(50, 250)));
    expect(labels[4].center, within<Offset>(distance: 0.01, from: const Offset(150, 150)));
    expect(labels[10].center, within<Offset>(distance: 0.01, from: const Offset(350, 150)));
    expect(labels[10].width, 20, reason: 'two digits');
  });

  testWidgets('the marks are the cells in view', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(host(_heatmap(_grid(), controller: controller)));
    List<double> values() {
      final List<double> seen = <double>[];
      controller.series.single.visitMarks(controller.view!, (ChartHit mark) {
        expect(mark.rect, isNotNull);
        expect(mark.distance, 0);
        seen.add(mark.value);
        return true;
      });
      return seen;
    }

    expect(values(), <double>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    // Zoomed in on the two rows in the middle and the upper two lines.
    controller.scale(kChartX).jumpTo(0.5, 2.5);
    controller.scale(kChartY).jumpTo(0.5, 2.5);
    await tester.pump();
    expect(values(), <double>[4, 5, 7, 8]);
    // A visitor that has seen enough is not asked again.
    int asked = 0;
    controller.series.single.visitMarks(controller.view!, (ChartHit mark) => ++asked < 2);
    expect(asked, 2);
  });

  testWidgets('the cells follow a pan and a zoom, and a reversed scale', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      _heatmap(_grid(), controller: controller),
    );
    controller.scale(kChartX).jumpTo(0.5, 2.5);
    await tester.pump();
    pixel = await capturePixels(tester);
    // Rows 1 and 2 share the plot, 200 pixels each.
    expect(pixel(100, 250), _blue.toARGB32(), reason: 'row 1, value 3');
    expect(pixel(199, 250), _blue.toARGB32());
    expect(pixel(200, 250), _red.toARGB32(), reason: 'row 2, value 6');
    expect(pixel(100, 50), _red.toARGB32(), reason: 'row 1, value 5');

    // With the vertical scale turned over, the first value column is on top.
    pixel = await renderPixels(
      tester,
      _heatmap(
        ChartData.fromRows(<List<double>>[
          <double>[0, 10],
        ]),
        y: const ChartScale.band(reversed: true),
      ),
    );
    expect(pixel(200, 75), _blue.toARGB32());
    expect(pixel(200, 225), _red.toARGB32());
  });

  testWidgets('columns choose the value columns and their order', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final List<(int, int, double)> asked = <(int, int, double)>[];
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _heatmap(
        _grid(),
        controller: controller,
        columns: const <int>[2, 0],
        min: 0,
        max: 10,
        colorOf: (int row, int column, double value) {
          asked.add((row, column, value));
          return row == 2 && column == 0 ? _green : null;
        },
      ),
    );
    // Two lines of 150 pixels: value column 2 below, value column 0 above.
    expect(pixel(150, 225), _red.toARGB32(), reason: 'row 1, column 2: 5');
    expect(pixel(150, 75), _blue.toARGB32(), reason: 'row 1, column 0: 3');
    expect(pixel(350, 225), _white, reason: 'row 3, column 2 has no value');
    // colorOf is told the row and the value column, and has the last word.
    expect(pixel(250, 75), _green.toARGB32());
    expect(pixel(250, 225), _red.toARGB32());
    expect(asked, contains((2, 0, 6.0)));
    expect(asked, contains((1, 2, 5.0)));
    expect(asked.where(((int, int, double) cell) => cell.$2 == 1), isEmpty);
    // The scales fit the two lines.
    expect(controller.view!.y.min, -0.5);
    expect(controller.view!.y.max, 1.5);
    final ChartHit hit = controller
        .hitTest(const Offset(250, 75), mode: ChartHitMode.nearest)
        .single;
    expect(hit.value, 6);
    expect(hit.color, _green);
    expect(hit.y, 1);
  });

  test('the bounds are the edges of the outermost cells', () {
    final ChartData data = _grid();
    expect(
      _painter(data).bounds(),
      const ChartDataBounds(x: ChartRange(-0.5, 3.5), y: ChartRange(-0.5, 2.5)),
    );
    // A cell is as wide as the rows are apart, unless a step says otherwise.
    expect(
      _painter(ChartData.fromRows(_rows(3, 2), start: 10, step: 4)).bounds(),
      const ChartDataBounds(x: ChartRange(8, 20), y: ChartRange(-0.5, 1.5)),
    );
    expect(_painter(data, step: 2).bounds()!.x, const ChartRange(-1, 4));
    expect(_painter(data, columns: const <int>[1]).bounds()!.y, const ChartRange(-0.5, 0.5));
    // Only the rows in a window count along x.
    expect(
      _painter(data).bounds(xWindow: const ChartRange(1.6, 10)),
      const ChartDataBounds(x: ChartRange(1.5, 3.5), y: ChartRange(-0.5, 2.5)),
    );
    expect(_painter(data).bounds(xWindow: const ChartRange(7, 10))!.x, isNull);
    expect(_painter(ChartData.fromRows(<List<double>>[])).bounds(), isNull);
  });

  testWidgets('rounded cells have no colour in their corners', (WidgetTester tester) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _heatmap(_grid(), cornerRadius: 20),
    );
    expect(pixel(50, 250), _blue.toARGB32());
    expect(pixel(2, 297), _white);
    expect(pixel(97, 202), _white);
    expect(pixel(50, 298), _blue.toARGB32());
    // A radius larger than the cell makes a circle of it, not a mess.
    final int Function(int x, int y) round = await renderPixels(
      tester,
      _heatmap(_grid(), cornerRadius: 500),
    );
    expect(round(50, 250), _blue.toARGB32());
    expect(round(10, 290), _white);
    expect(round(50, 202), _blue.toARGB32());
  });

  testWidgets('with more rows than pixels, a pixel shows the highest of the rows that share it', (
    WidgetTester tester,
  ) async {
    // Ten rows a pixel. One value among 4000 rows of zeros stands out.
    final List<List<double>> rows = _rows(4000, 2);
    rows[2005][1] = 10;
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _heatmap(
        ChartData.fromRows(rows),
        x: const ChartScale.linear(range: ChartRangePolicy.fixed(-0.5, 3999.5)),
        steps: null,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(pixel(200, 75), _red.toARGB32());
    expect(pixel(199, 75), _blue.toARGB32());
    expect(pixel(201, 75), _blue.toARGB32());
    expect(pixel(200, 225), _blue.toARGB32(), reason: 'the other line');
    expect(pixel(0, 75), _blue.toARGB32());
    expect(pixel(399, 225), _blue.toARGB32());
  });

  group('ChartData', () {
    test('fromRows reads a table row by row, fromColumns column by column', () {
      final ChartData rows = ChartData.fromRows(
        <List<double>>[
          <double>[1, 2, 3],
          <double>[4, 5, 6],
        ],
        start: 10,
        step: 5,
      );
      expect(rows.length, 2);
      expect(rows.valueColumns, 3);
      expect(<double>[rows.x(0), rows.x(1)], <double>[10, 15]);
      expect(rows.value(1, 0), 4);
      expect(rows.value(0, 2), 3);

      final ChartData columns = ChartData.fromColumns(<List<double>>[
        <double>[1, 2, 3],
        <double>[4, 5, 6],
      ]);
      expect(columns.length, 3);
      expect(columns.valueColumns, 2);
      expect(<double>[columns.x(0), columns.x(2)], <double>[0, 2]);
      expect(columns.value(1, 0), 2);
      expect(columns.value(2, 1), 6);

      expect(ChartData.fromRows(<List<double>>[]).isEmpty, isTrue);
    });

    test('calendar lays days out in weeks', () {
      // January 2026 begins on a Thursday.
      final Map<DateTime, double> january = <DateTime, double>{
        for (int day = 1; day <= 31; day++) DateTime(2026, 1, day, 15, 30): day.toDouble(),
      };
      final ChartData data = ChartData.calendar(january);
      expect(data.valueColumns, 7);
      expect(data.length, 5);
      // A row stands in the middle of its week: Monday 29 December to Sunday.
      expect(data.x(0), DateTime.utc(2026, 1, 1, 12).millisecondsSinceEpoch);
      expect(data.x(1) - data.x(0), ChartData.millisecondsPerWeek);
      List<double> week(ChartData data, int row) => <double>[
        for (int column = 0; column < 7; column++) data.value(row, column),
      ];
      // Monday to Wednesday of the first week are in December.
      expect(week(data, 0).sublist(0, 3).every((double v) => v.isNaN), isTrue);
      expect(week(data, 0).sublist(3), <double>[1, 2, 3, 4]);
      expect(week(data, 1), <double>[5, 6, 7, 8, 9, 10, 11]);
      expect(week(data, 4).sublist(0, 6), <double>[26, 27, 28, 29, 30, 31]);
      expect(week(data, 4)[6].isNaN, isTrue);
      expect(ChartData.calendarDay(data.x(1), 3), DateTime.utc(2026, 1, 8));
      expect(ChartData.calendarDay(data.x(0), 3), DateTime.utc(2026));

      // A week can begin on a Sunday.
      final ChartData sundays = ChartData.calendar(january, firstDayOfWeek: DateTime.sunday);
      expect(sundays.x(0), DateTime.utc(2025, 12, 31, 12).millisecondsSinceEpoch);
      expect(week(sundays, 0).sublist(4), <double>[1, 2, 3]);
      expect(week(sundays, 4), <double>[25, 26, 27, 28, 29, 30, 31]);

      // Days without a value: no cell, or the value given for them, from the
      // first day to the last, or from and to the days asked for.
      final Map<DateTime, double> two = <DateTime, double>{
        DateTime(2026, 1, 6): 5,
        DateTime.utc(2026, 1, 9, 23, 59): 2,
      };
      expect(ChartData.calendar(two).length, 1);
      expect(week(ChartData.calendar(two, missing: 0), 0).sublist(1, 5), <double>[5, 0, 0, 2]);
      expect(week(ChartData.calendar(two, missing: 0), 0)[0].isNaN, isTrue);
      expect(week(ChartData.calendar(two, missing: 0), 0)[5].isNaN, isTrue);
      final ChartData whole = ChartData.calendar(
        two,
        from: DateTime(2026),
        to: DateTime(2026, 1, 31),
        missing: 0,
      );
      expect(whole.length, 5);
      expect(week(whole, 0).sublist(3), <double>[0, 0, 0, 0]);
      expect(week(whole, 1), <double>[0, 5, 0, 0, 2, 0, 0]);
      expect(week(whole, 4).sublist(0, 6), <double>[0, 0, 0, 0, 0, 0]);
      expect(ChartData.calendar(<DateTime, double>{}).isEmpty, isTrue);
      expect(ChartData.calendar(two, from: DateTime(2026, 2), to: DateTime(2026)).isEmpty, isTrue);
    });
  });

  testWidgets('a calendar is weeks along a time scale, with the first day on top', (
    WidgetTester tester,
  ) async {
    final ChartData data = ChartData.calendar(<DateTime, double>{
      for (int day = 1; day <= 31; day++) DateTime(2026, 1, day): day <= 15 ? 0 : 10,
    });
    const double week = ChartData.millisecondsPerWeek;
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _heatmap(
        data,
        x: ChartScale.time(
          utc: true,
          range: ChartRangePolicy.fixed(data.x(0) - week / 2, data.x(4) + week / 2),
        ),
        y: const ChartScale.band(reversed: true),
        step: week,
      ),
    );
    // Five weeks of 80 pixels, seven days of 300 / 7.
    int day(int week, int weekday) => pixel(40 + 80 * week, (300 / 7 * (weekday + 0.5)).round());
    expect(day(0, 0), _white, reason: 'Monday 29 December is not in the calendar');
    expect(day(0, 3), _blue.toARGB32(), reason: 'Thursday 1 January');
    expect(day(2, 3), _blue.toARGB32(), reason: 'Thursday 15 January');
    expect(day(2, 4), _red.toARGB32(), reason: 'Friday 16 January');
    expect(day(4, 5), _red.toARGB32(), reason: 'Saturday 31 January');
    expect(day(4, 6), _white, reason: 'Sunday 1 February');
  });

  testWidgets('without colours of its own a heatmap fades its colour into the background', (
    WidgetTester tester,
  ) async {
    Widget chart(Brightness brightness) => ChartTheme(
      data: ChartThemeData.fallback(brightness: brightness),
      child: Chart(
        x: const ChartScale.band(),
        y: const ChartScale.band(),
        children: <Widget>[
          HeatmapSeries(
            data: ChartData.fromRows(<List<double>>[
              <double>[0, 10],
            ]),
            color: _red,
            gap: 0,
          ),
        ],
      ),
    );
    int Function(int x, int y) pixel = await renderPixels(tester, chart(Brightness.light));
    int green(int argb) => (argb >> 8) & 0xFF;
    expect(pixel(200, 75), _red.toARGB32(), reason: 'the highest value');
    // The lowest is nearly white, and opaque.
    expect(pixel(200, 225) >> 24, 0xFF);
    expect(green(pixel(200, 225)), greaterThan(200));
    // In a dark theme it is nearly black.
    pixel = await renderPixels(tester, chart(Brightness.dark));
    expect(pixel(200, 75), _red.toARGB32());
    expect((pixel(200, 225) >> 16) & 0xFF, lessThan(60));
    expect(green(pixel(200, 225)), 0);
  });

  test('a hit can carry a value that is neither its x nor its y', () {
    const ChartHit plain = ChartHit(x: 1, y: 2, position: Offset.zero, distance: 0);
    expect(plain.value, 2);
    const ChartHit cell = ChartHit(x: 1, y: 2, position: Offset.zero, distance: 0, value: 7);
    expect(cell.value, 7);
    expect(cell.argument, 1);
    const ChartHit lying = ChartHit(
      x: 1,
      y: 2,
      position: Offset.zero,
      distance: 0,
      valueAxis: Axis.horizontal,
    );
    expect(lying.value, 1);
  });
}

List<List<double>> _rows(int rows, int columns) =>
    List<List<double>>.generate(rows, (_) => List<double>.filled(columns, 0));
