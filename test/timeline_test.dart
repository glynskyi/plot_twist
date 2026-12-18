import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// In the 400 x 300 host: a value of 1 is 4 px along x, and a row is 30 px
// along y, with row 0 at the bottom. A bar that lies is 15 px thick. The
// test font draws every character as a square of the font size, so a label
// of 2 characters at 10 px is 20 px wide and 10 px high.
const ChartScale _values = LinearScale(range: FixedRange(0, 100));
const ChartScale _rows = LinearScale(range: FixedRange(0, 10));
const TextStyle _style = TextStyle(fontSize: 10, height: 1, color: Color(0xFF000000));
const int _white = 0xFFFFFFFF;
const Color _red = Color(0xFFFF0000);
const String _long = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

/// Bars that each run from a start to an end: `(row, start, end)`.
ChartData _spans(List<(double, double, double)> spans) {
  final ChartData data = ChartData(valueColumns: 2);
  for (final (double row, double start, double end) in spans) {
    data.addRow(row, <double>[end, start]);
  }
  return data;
}

BarSeries _lying(
  ChartData data, {
  Color color = _red,
  double cornerRadius = 0,
  bool roundBase = false,
}) => BarSeries(
  data: data,
  baseColumn: 1,
  direction: Axis.horizontal,
  step: 1,
  widthFactor: 0.5,
  color: color,
  cornerRadius: cornerRadius,
  roundBase: roundBase,
  isolate: false,
);

/// The texts the labels layer draws.
List<ui.Paragraph> _paragraphs(WidgetTester tester) {
  final RenderObject layer = tester.renderObject(
    find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
  );
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  layer.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return <ui.Paragraph>[
    for (final RecordedInvocation call in canvas.invocations)
      if (call.invocation.memberName == #drawParagraph)
        call.invocation.positionalArguments[0] as ui.Paragraph,
  ];
}

/// Where the labels layer draws its texts.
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

Widget _chart(
  List<Widget> children, {
  ChartController? controller,
  ChartScale x = _values,
  ChartScale y = _rows,
}) => host(Chart(controller: controller, x: x, y: y, children: children));

ChartDataLabels _named(
  String name,
  ChartDataLabelPosition position, {
  ChartLabelOverflow overflow = ChartLabelOverflow.hide,
  TextStyle style = _style,
}) => ChartDataLabels(
  style: style,
  position: position,
  overflow: overflow,
  format: (ChartHit mark) => name,
);

void main() {
  group('a label at the base of a bar', () {
    testWidgets('of a bar that lies: at its start, whichever way it points', (
      WidgetTester tester,
    ) async {
      // From 25 to 75: 100 to 300 px, around y = 150 px.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
          _named('AB', ChartDataLabelPosition.insideBase),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 20, 10));
      // The position inside the end is at the other end.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
          _named('AB', ChartDataLabelPosition.inside),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(276, 145, 20, 10));

      // A bar that ends left of where it starts has its base on the right.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 75, 25)])),
          _named('AB', ChartDataLabelPosition.insideBase),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(276, 145, 20, 10));
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 75, 25)])),
          _named('AB', ChartDataLabelPosition.inside),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 20, 10));

      // And so has every bar on a scale that runs from right to left.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
          _named('AB', ChartDataLabelPosition.insideBase),
        ], x: const LinearScale(range: FixedRange(0, 100), reversed: true)),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(276, 145, 20, 10));
    });

    testWidgets('of a bar on a baseline, and of a bar that stands', (WidgetTester tester) async {
      // A bar that lies from zero to 50: the label is at zero.
      await tester.pumpWidget(
        _chart(<Widget>[
          BarSeries(
            data: ChartData.fromXY(<double>[5], <double>[50]),
            direction: Axis.horizontal,
            step: 1,
            widthFactor: 0.5,
          ),
          _named('AB', ChartDataLabelPosition.insideBase),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(4, 145, 20, 10));

      // A bar that stands at x = 20 (80 px), 20 px wide, from 300 px up to 150 px.
      Widget standing(double value, ChartDataLabelPosition position) => host(
        Chart(
          x: _values,
          y: const LinearScale(range: FixedRange(-50, 50)),
          children: <Widget>[
            BarSeries(
              data: ChartData.fromXY(<double>[20], <double>[value]),
              step: 10,
              widthFactor: 0.5,
            ),
            _named('AB', position),
          ],
        ),
      );
      // Zero is at 150 px. A value of 40 reaches up to 30 px.
      await tester.pumpWidget(standing(40, ChartDataLabelPosition.insideBase));
      expect(_labels(tester).single, const Rect.fromLTWH(70, 136, 20, 10));
      await tester.pumpWidget(standing(40, ChartDataLabelPosition.inside));
      expect(_labels(tester).single, const Rect.fromLTWH(70, 34, 20, 10));
      // A value of -40 reaches down to 270 px: its base is its top.
      await tester.pumpWidget(standing(-40, ChartDataLabelPosition.insideBase));
      expect(_labels(tester).single, const Rect.fromLTWH(70, 154, 20, 10));
      await tester.pumpWidget(standing(-40, ChartDataLabelPosition.inside));
      expect(_labels(tester).single, const Rect.fromLTWH(70, 256, 20, 10));
    });

    testWidgets('a bar too small for it has none', (WidgetTester tester) async {
      // 24 px long: a label of 20 px and the gap at both ends need 28.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 31)])),
          _named('AB', ChartDataLabelPosition.insideBase),
        ]),
      );
      expect(_labels(tester), isEmpty);
      // 28 px long.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 32)])),
          _named('AB', ChartDataLabelPosition.insideBase),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 20, 10));
      // A label higher than the bar is thick.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
          _named('AB\nCD', ChartDataLabelPosition.insideBase),
        ]),
      );
      expect(_labels(tester), isEmpty);
    });

    testWidgets('keeps to the part of the bar that is on the plot', (WidgetTester tester) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      Widget build(ChartDataLabelPosition position) => _chart(
        <Widget>[
          _lying(_spans(<(double, double, double)>[(5, -25, 75)])),
          _named('AB', position),
        ],
        controller: c,
        x: const LinearScale(),
      );
      // The bar starts 100 px left of the plot and ends at 300 px.
      await tester.pumpWidget(build(ChartDataLabelPosition.insideBase));
      c.x.jumpTo(0, 100);
      await tester.pump();
      expect(_labels(tester).single, const Rect.fromLTWH(4, 145, 20, 10));

      // Panned on: 20 px of the bar are left, which is less than the label needs.
      c.x.jumpTo(70, 170);
      await tester.pump();
      expect(_labels(tester), isEmpty);
      // 28 px are enough.
      c.x.jumpTo(68, 168);
      await tester.pump();
      expect(_labels(tester).single, const Rect.fromLTWH(4, 145, 20, 10));

      // With its start in view the label is at the start.
      c.x.jumpTo(-50, 50);
      await tester.pump();
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 20, 10));

      // The end of the bar is out of view on the right: the position inside
      // the end has no label there, as before.
      await tester.pumpWidget(build(ChartDataLabelPosition.inside));
      c.x.jumpTo(-50, 50);
      await tester.pump();
      expect(_labels(tester), isEmpty);
    });

    testWidgets('on a point and on a slice it is the middle', (WidgetTester tester) async {
      Future<List<Rect>> points(ChartDataLabelPosition position) async {
        await tester.pumpWidget(
          _chart(<Widget>[
            ScatterSeries(data: ChartData.fromXY(<double>[20, 50, 80], <double>[2, 8, 4])),
            ChartDataLabels(style: _style, position: position),
          ]),
        );
        return _labels(tester);
      }

      final List<Rect> centred = await points(ChartDataLabelPosition.center);
      expect(centred, hasLength(3));
      expect(await points(ChartDataLabelPosition.insideBase), centred);

      Future<List<Rect>> slices(ChartDataLabelPosition position) async {
        await tester.pumpWidget(
          host(
            PolarChart(
              children: <Widget>[
                PieSeries(data: ChartData.fromValues(<double>[50, 30, 20])),
                ChartDataLabels(style: _style, position: position),
              ],
            ),
          ),
        );
        return _labels(tester);
      }

      final List<Rect> middles = await slices(ChartDataLabelPosition.center);
      expect(middles, hasLength(3));
      expect(await slices(ChartDataLabelPosition.insideBase), middles);
      expect(await slices(ChartDataLabelPosition.inside), isNot(middles));
    });
  });

  group('a label that is longer than its bar', () {
    testWidgets('is left out by default, and cut to the room with an ellipsis', (
      WidgetTester tester,
    ) async {
      Widget build(ChartDataLabelPosition position, ChartLabelOverflow overflow) => _chart(<Widget>[
        _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
        _named(_long, position, overflow: overflow),
      ]);
      // 26 characters are 260 px; the bar is 200 px long.
      for (final ChartDataLabelPosition position in <ChartDataLabelPosition>[
        ChartDataLabelPosition.inside,
        ChartDataLabelPosition.insideBase,
        ChartDataLabelPosition.center,
      ]) {
        await tester.pumpWidget(build(position, ChartLabelOverflow.hide));
        expect(_labels(tester), isEmpty, reason: '$position');
      }

      // The room is 200 px less 4 px at both ends: 19 characters, the last
      // of them the ellipsis.
      await tester.pumpWidget(
        build(ChartDataLabelPosition.insideBase, ChartLabelOverflow.ellipsis),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 190, 10));
      expect(_paragraphs(tester).single.didExceedMaxLines, isTrue, reason: 'it was cut');

      await tester.pumpWidget(build(ChartDataLabelPosition.inside, ChartLabelOverflow.ellipsis));
      expect(_labels(tester).single, const Rect.fromLTWH(106, 145, 190, 10));
      await tester.pumpWidget(build(ChartDataLabelPosition.center, ChartLabelOverflow.ellipsis));
      expect(_labels(tester).single, const Rect.fromLTWH(105, 145, 190, 10));

      // A label outside its bar is never cut.
      await tester.pumpWidget(build(ChartDataLabelPosition.outside, ChartLabelOverflow.ellipsis));
      expect(_labels(tester), isEmpty, reason: '260 px do not fit beyond the end at 300 px');
    });

    testWidgets('a label that fits is written whole', (WidgetTester tester) async {
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
          _named('AB', ChartDataLabelPosition.insideBase, overflow: ChartLabelOverflow.ellipsis),
        ]),
      );
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 20, 10));
      expect(_paragraphs(tester).single.didExceedMaxLines, isFalse);
    });

    testWidgets('a bar with room for less than 16 px, or for the ellipsis alone, has none', (
      WidgetTester tester,
    ) async {
      Widget build(double end) => _chart(<Widget>[
        _lying(_spans(<(double, double, double)>[(5, 25, end)])),
        _named(_long, ChartDataLabelPosition.insideBase, overflow: ChartLabelOverflow.ellipsis),
      ]);
      // 20 px long: 12 px of room.
      await tester.pumpWidget(build(30));
      expect(_labels(tester), isEmpty);
      // 24 px long: 16 px of room, which holds the ellipsis and no letter.
      await tester.pumpWidget(build(31));
      expect(_labels(tester), isEmpty);
      // 28 px long: 20 px of room, a letter and the ellipsis.
      await tester.pumpWidget(build(32));
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 20, 10));
      expect(_paragraphs(tester).single.didExceedMaxLines, isTrue);
    });

    testWidgets('the cut follows the bar as it grows', (WidgetTester tester) async {
      final ChartData data = _spans(<(double, double, double)>[(5, 25, 40)]);
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(data),
          _named(_long, ChartDataLabelPosition.insideBase, overflow: ChartLabelOverflow.ellipsis),
        ]),
      );
      // 60 px long: 52 px of room, 5 characters.
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 50, 10));
      data.setValue(0, 60);
      await tester.pump();
      // 140 px long: 132 px of room, 13 characters.
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 130, 10));
      data.setValue(0, 100);
      await tester.pump();
      // 300 px long: the 260 px fit.
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 260, 10));
      expect(_paragraphs(tester).single.didExceedMaxLines, isFalse);
    });

    testWidgets('in a bar that stands the room is its width', (WidgetTester tester) async {
      Widget build(ChartDataLabelPosition position) => host(
        Chart(
          x: _values,
          y: const LinearScale(range: FixedRange(0, 100)),
          children: <Widget>[
            // At x = 50 (200 px), 40 px wide, from 300 px up to 150 px.
            BarSeries(data: ChartData.fromXY(<double>[50], <double>[50]), step: 10, widthFactor: 1),
            _named(_long, position, overflow: ChartLabelOverflow.ellipsis),
          ],
        ),
      );
      await tester.pumpWidget(build(ChartDataLabelPosition.center));
      expect(_labels(tester).single, const Rect.fromLTWH(180, 220, 40, 10));
      await tester.pumpWidget(build(ChartDataLabelPosition.insideBase));
      expect(_labels(tester).single, const Rect.fromLTWH(180, 286, 40, 10));
      await tester.pumpWidget(build(ChartDataLabelPosition.inside));
      expect(_labels(tester).single, const Rect.fromLTWH(180, 154, 40, 10));
    });

    testWidgets('of several lines, the lines after the one that is cut are left out', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 25, 75)])),
          _named(
            '$_long\nsecond',
            ChartDataLabelPosition.insideBase,
            overflow: ChartLabelOverflow.ellipsis,
          ),
        ]),
      );
      // One line of 10 px fits in the bar of 15 px; two would not.
      expect(_labels(tester).single, const Rect.fromLTWH(104, 145, 190, 10));
    });

    testWidgets('the cut label is at the edge of the plot when the start is out of view', (
      WidgetTester tester,
    ) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        _chart(
          <Widget>[
            _lying(_spans(<(double, double, double)>[(5, -25, 50)])),
            _named(_long, ChartDataLabelPosition.insideBase, overflow: ChartLabelOverflow.ellipsis),
          ],
          controller: c,
          x: const LinearScale(),
        ),
      );
      c.x.jumpTo(0, 100);
      await tester.pump();
      // 200 px of the bar are on the plot: 192 px of room.
      expect(_labels(tester).single, const Rect.fromLTWH(4, 145, 190, 10));
      c.x.jumpTo(25, 125);
      await tester.pump();
      // 100 px are left.
      expect(_labels(tester).single, const Rect.fromLTWH(4, 145, 90, 10));
    });

    testWidgets('it is white on a dark bar and dark on a light one', (WidgetTester tester) async {
      Future<int> textPixel(Color bar) async {
        final int Function(int x, int y) pixel = await renderPixels(
          tester,
          Chart(
            x: _values,
            y: _rows,
            children: <Widget>[
              _lying(_spans(<(double, double, double)>[(5, 25, 75)]), color: bar),
              _named(
                _long,
                ChartDataLabelPosition.insideBase,
                overflow: ChartLabelOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, height: 1),
              ),
            ],
          ),
        );
        // The squares of the test font fill the label from 104 px on.
        expect(pixel(298, 150), bar.toARGB32(), reason: 'past the end of the label');
        return pixel(150, 150);
      }

      expect(await textPixel(const Color(0xFF101010)), _white);
      expect(await textPixel(const Color(0xFFF0F0F0)), 0xFF1F1F1F);
    });

    testWidgets('polar charts are not affected', (WidgetTester tester) async {
      Future<List<Rect>> slices(ChartLabelOverflow overflow) async {
        await tester.pumpWidget(
          host(
            PolarChart(
              children: <Widget>[
                PieSeries(data: ChartData.fromValues(<double>[50, 30, 20])),
                ChartDataLabels(
                  style: _style,
                  position: ChartDataLabelPosition.center,
                  overflow: overflow,
                  format: (ChartHit mark) => mark.index == 0 ? _long : 'AB',
                ),
              ],
            ),
          ),
        );
        return _labels(tester);
      }

      final List<Rect> hidden = await slices(ChartLabelOverflow.hide);
      expect(hidden, hasLength(2), reason: 'the long one does not fit in its slice');
      expect(await slices(ChartLabelOverflow.ellipsis), hidden);
    });
  });

  group('bars that share a row', () {
    // Lane 2 has one span; lane 5 has three: 40 to 120 px, 160 to 240 px and
    // 280 to 360 px, around y = 150 px.
    ChartData lanes() =>
        _spans(<(double, double, double)>[(2, 20, 50), (5, 10, 30), (5, 40, 60), (5, 70, 90)]);

    testWidgets('a pointer finds the bar it is on', (WidgetTester tester) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      await tester.pumpWidget(_chart(<Widget>[_lying(lanes())], controller: c));
      ChartHit at(double x, double y, ChartHitMode mode) =>
          c.hitTest(Offset(x, y), mode: mode).single;

      for (final ChartHitMode mode in <ChartHitMode>[ChartHitMode.nearest, ChartHitMode.nearestY]) {
        expect(at(80, 150, mode).index, 1, reason: '$mode');
        expect(at(200, 150, mode).index, 2, reason: '$mode');
        expect(at(320, 150, mode).index, 3, reason: '$mode');
        expect(at(42, 144, mode).index, 1, reason: '$mode');
        expect(at(358, 156, mode).index, 3, reason: '$mode');
        // The other lane is found as before.
        expect(at(150, 240, mode).index, 0, reason: '$mode');
      }
      expect(at(200, 150, ChartHitMode.nearest).distance, 0);
      expect(at(200, 150, ChartHitMode.nearestY).distance, 0);
      final ChartHit hit = at(200, 150, ChartHitMode.nearest);
      expect(hit.rect, const Rect.fromLTRB(160, 142.5, 240, 157.5));
      expect(hit.x, 60);
      expect(hit.base, 40);
      expect(hit.y, 5);
      // Bars that lie do not answer along x.
      expect(c.hitTest(const Offset(200, 150)), isEmpty);
    });

    testWidgets('between two bars it finds the closer one', (WidgetTester tester) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      await tester.pumpWidget(_chart(<Widget>[_lying(lanes())], controller: c));
      ChartHit at(double x, double y, ChartHitMode mode) =>
          c.hitTest(Offset(x, y), mode: mode).single;

      for (final ChartHitMode mode in <ChartHitMode>[ChartHitMode.nearest, ChartHitMode.nearestY]) {
        // 10 px right of the first span and 30 px left of the second.
        expect(at(130, 150, mode).index, 1, reason: '$mode');
        expect(at(150, 150, mode).index, 2, reason: '$mode');
        expect(at(250, 150, mode).index, 2, reason: '$mode');
        expect(at(275, 150, mode).index, 3, reason: '$mode');
        // Left of the first and right of the last.
        expect(at(5, 150, mode).index, 1, reason: '$mode');
        expect(at(395, 150, mode).index, 3, reason: '$mode');
      }
      expect(at(130, 150, ChartHitMode.nearest).distance, greaterThan(0));
      // Along the rows the distance is the one across them: none in the lane.
      expect(at(130, 150, ChartHitMode.nearestY).distance, 0);
      // Above the lane, over the second span.
      expect(at(200, 120, ChartHitMode.nearest).index, 2);
      expect(at(200, 120, ChartHitMode.nearestY).index, 2);
    });

    testWidgets('where bars cover each other, the one drawn last is found', (
      WidgetTester tester,
    ) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      // 40 to 240 px, and on top of it 120 to 200 px.
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 10, 60), (5, 30, 50)])),
        ], controller: c),
      );
      expect(c.hitTest(const Offset(160, 150), mode: ChartHitMode.nearest).single.index, 1);
      expect(c.hitTest(const Offset(60, 150), mode: ChartHitMode.nearest).single.index, 0);
      expect(c.hitTest(const Offset(220, 150), mode: ChartHitMode.nearestY).single.index, 0);
    });

    testWidgets('a row with a missing value is not found', (WidgetTester tester) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        _chart(<Widget>[
          _lying(_spans(<(double, double, double)>[(5, 10, 30), (5, 40, double.nan)])),
        ], controller: c),
      );
      expect(c.hitTest(const Offset(200, 150), mode: ChartHitMode.nearest).single.index, 0);
    });

    testWidgets('bars that stand at one x are found along y', (WidgetTester tester) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      // At x = 50 (200 px), 20 px wide: from 270 to 210 px and from 150 to 60 px.
      final ChartData data = ChartData(valueColumns: 2)
        ..addRow(50, <double>[30, 10])
        ..addRow(50, <double>[80, 50]);
      await tester.pumpWidget(
        host(
          Chart(
            controller: c,
            x: _values,
            y: const LinearScale(range: FixedRange(0, 100)),
            children: <Widget>[BarSeries(data: data, baseColumn: 1, step: 10, widthFactor: 0.5)],
          ),
        ),
      );
      for (final ChartHitMode mode in <ChartHitMode>[ChartHitMode.nearest, ChartHitMode.nearestX]) {
        expect(c.hitTest(const Offset(200, 240), mode: mode).single.index, 0, reason: '$mode');
        expect(c.hitTest(const Offset(200, 100), mode: mode).single.index, 1, reason: '$mode');
        expect(c.hitTest(const Offset(200, 190), mode: mode).single.index, 0, reason: '$mode');
        expect(c.hitTest(const Offset(200, 170), mode: mode).single.index, 1, reason: '$mode');
      }
    });

    testWidgets('rows that each have a place of their own answer as before', (
      WidgetTester tester,
    ) async {
      final ChartController c = ChartController();
      addTearDown(c.dispose);
      // Rows 2, 5 and 8 from zero to 50, 25 and 75.
      await tester.pumpWidget(
        _chart(<Widget>[
          BarSeries(
            data: ChartData.fromXY(<double>[2, 5, 8], <double>[50, 25, 75]),
            direction: Axis.horizontal,
            step: 1,
            widthFactor: 0.5,
          ),
        ], controller: c),
      );
      // Far right of the short bar in row 5: still that row, along the rows.
      final ChartHit far = c.hitTest(const Offset(380, 152), mode: ChartHitMode.nearestY).single;
      expect(far.index, 1);
      expect(far.distance, 0);
      // Between two rows, 20 px above row 2: the nearer row, at its distance.
      final ChartHit between = c.hitTest(const Offset(10, 220), mode: ChartHitMode.nearestY).single;
      expect(between.index, 0);
      expect(between.distance, 12.5);
      // A point beside the bar: the distance to its end.
      final ChartHit beside = c.hitTest(const Offset(130, 150), mode: ChartHitMode.nearest).single;
      expect(beside.index, 1);
      expect(beside.distance, 30);
      expect(c.hitTest(const Offset(50, 150), mode: ChartHitMode.nearest).single.distance, 0);
    });
  });

  group('rounded bases', () {
    testWidgets('both ends of a bar that lies are round', (WidgetTester tester) async {
      Future<int Function(int x, int y)> render({required bool roundBase}) => renderPixels(
        tester,
        Chart(
          x: _values,
          y: _rows,
          children: <Widget>[
            // 100 to 300 px, from y = 142.5 to 157.5 px.
            _lying(
              _spans(<(double, double, double)>[(5, 25, 75)]),
              cornerRadius: 6,
              roundBase: roundBase,
            ),
          ],
        ),
      );
      int Function(int x, int y) pixel = await render(roundBase: false);
      expect(pixel(200, 150), _red.toARGB32());
      expect(pixel(299, 143), _white, reason: 'the rounded corner at the end');
      expect(pixel(101, 143), _red.toARGB32(), reason: 'the square corner at the base');
      expect(pixel(101, 156), _red.toARGB32());

      pixel = await render(roundBase: true);
      expect(pixel(200, 150), _red.toARGB32());
      expect(pixel(299, 143), _white);
      expect(pixel(299, 156), _white);
      expect(pixel(101, 143), _white, reason: 'the rounded corner at the base');
      expect(pixel(101, 156), _white);
      expect(pixel(102, 150), _red.toARGB32(), reason: 'the middle of the base');
      expect(pixel(297, 150), _red.toARGB32());
    });

    testWidgets('and of a bar that stands', (WidgetTester tester) async {
      Future<int Function(int x, int y)> render({required bool roundBase}) => renderPixels(
        tester,
        Chart(
          x: _values,
          y: const LinearScale(range: FixedRange(0, 100)),
          children: <Widget>[
            // At x = 50 (200 px), 40 px wide, from 240 px up to 60 px.
            BarSeries(
              data: ChartData(valueColumns: 2)..addRow(50, <double>[80, 20]),
              baseColumn: 1,
              step: 10,
              widthFactor: 1,
              color: _red,
              cornerRadius: 8,
              roundBase: roundBase,
              isolate: false,
            ),
          ],
        ),
      );
      int Function(int x, int y) pixel = await render(roundBase: false);
      expect(pixel(181, 61), _white, reason: 'the rounded corner at the end');
      expect(pixel(181, 238), _red.toARGB32(), reason: 'the square corner at the base');
      pixel = await render(roundBase: true);
      expect(pixel(181, 61), _white);
      expect(pixel(218, 61), _white);
      expect(pixel(181, 238), _white, reason: 'the rounded corner at the base');
      expect(pixel(218, 238), _white);
      expect(pixel(200, 238), _red.toARGB32());
      expect(pixel(200, 150), _red.toARGB32());
    });

    testWidgets('a bar shorter than two radii is round all the way', (WidgetTester tester) async {
      final int Function(int x, int y) pixel = await renderPixels(
        tester,
        Chart(
          x: _values,
          y: _rows,
          children: <Widget>[
            // 8 px long and 15 px thick: the radius is 4 px, half its length.
            _lying(
              _spans(<(double, double, double)>[(5, 50, 52)]),
              cornerRadius: 20,
              roundBase: true,
            ),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      // A square corner would fill these pixels; the round one leaves at
      // most the faint edge of its curve in them.
      int green(int argb) => argb >> 8 & 0xFF;
      expect(pixel(204, 150), _red.toARGB32());
      expect(green(pixel(200, 143)), greaterThan(0xD0));
      expect(green(pixel(207, 156)), greaterThan(0xD0));
      expect(pixel(200, 150), _red.toARGB32(), reason: 'the middle of the base');
    });

    testWidgets('without a corner radius nothing is round', (WidgetTester tester) async {
      final int Function(int x, int y) pixel = await renderPixels(
        tester,
        Chart(
          x: _values,
          y: _rows,
          children: <Widget>[
            _lying(_spans(<(double, double, double)>[(5, 25, 75)]), roundBase: true),
          ],
        ),
      );
      expect(pixel(101, 143), _red.toARGB32());
      expect(pixel(299, 156), _red.toARGB32());
    });
  });

  testWidgets('a timeline: lanes, a time scale, names on the bars and a tooltip', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final DateTime day = DateTime.utc(2026, 3, 2);
    final List<(String, int, int, int)> tasks = <(String, int, int, int)>[
      ('Design', 0, 0, 4),
      ('Review', 0, 5, 7),
      ('Build', 1, 3, 10),
      ('Test and release', 2, 9, 12),
    ];
    final ChartData data = ChartData.from<(String, int, int, int)>(
      tasks,
      x: ((String, int, int, int) t) => t.$2.toDouble(),
      y: ((String, int, int, int) t) => day.add(Duration(days: t.$4)).chartValue,
      more: <double Function((String, int, int, int))>[
        ((String, int, int, int) t) => day.add(Duration(days: t.$3)).chartValue,
      ],
    );
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          x: const ChartScale.time(utc: true),
          y: const ChartScale.band(labels: <String>['Design', 'Build', 'Launch'], reversed: true),
          left: const <Widget>[ChartAxis()],
          bottom: const <Widget>[ChartAxis()],
          children: <Widget>[
            BarSeries(
              data: data,
              baseColumn: 1,
              direction: Axis.horizontal,
              cornerRadius: 4,
              roundBase: true,
            ),
            ChartDataLabels(
              position: ChartDataLabelPosition.insideBase,
              overflow: ChartLabelOverflow.ellipsis,
              style: _style,
              format: (ChartHit mark) => tasks[mark.index!].$1,
            ),
            const ChartCrosshair.point(),
            ChartTooltip(
              builder: (BuildContext context, List<ChartHit> hits) =>
                  Text(tasks[hits.first.index!].$1, key: const Key('tip')),
            ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final ChartView view = c.view!;
    // Every bar has a name that starts 4 px inside its start.
    final List<Rect> labels = _labels(tester);
    expect(labels, hasLength(4));
    for (int i = 0; i < tasks.length; i++) {
      final double start = view.x.toPixel(day.add(Duration(days: tasks[i].$3)).chartValue);
      final double end = view.x.toPixel(day.add(Duration(days: tasks[i].$4)).chartValue);
      expect(labels[i].left, closeTo(start + 4, 1e-6), reason: tasks[i].$1);
      expect(labels[i].right, lessThanOrEqualTo(end - 4 + 1e-6), reason: tasks[i].$1);
      expect(labels[i].center.dy, closeTo(view.y.toPixel(tasks[i].$2.toDouble()), 1e-6));
    }
    // The first lane is at the top, and its second span is found on its own.
    expect(view.y.toPixel(0), lessThan(view.y.toPixel(2)));
    final Offset review = Offset(
      view.x.toPixel(day.add(const Duration(days: 6)).chartValue),
      view.y.toPixel(0),
    );
    expect(c.hitTest(review, mode: ChartHitMode.nearest).first.index, 1);
    final Offset design = Offset(
      view.x.toPixel(day.add(const Duration(days: 2)).chartValue),
      view.y.toPixel(0),
    );
    expect(c.hitTest(design, mode: ChartHitMode.nearest).first.index, 0);
  });
}
