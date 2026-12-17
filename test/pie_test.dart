import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// In the 400 x 300 host a polar chart is a circle of radius 150 around
// (200, 150). The slices of [_three] are a quarter from twelve to three
// o'clock, a quarter from three to six, and the left half.
const int _white = 0xFFFFFFFF;
const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const Color _blue = Color(0xFF0000FF);
const List<Color> _colors = <Color>[_red, _green, _blue];
const Offset _centre = Offset(200, 150);
const TextStyle _style = TextStyle(fontSize: 10, height: 1, color: Color(0xFF000000));

ChartData _three() => ChartData.fromValues(<double>[1, 1, 2]);

Color? _colorOf(int index, double value) => _colors[index % 3];

PieSeries _pie(
  ChartData data, {
  List<String>? labels,
  double gap = 0,
  double cornerRadius = 0,
  double Function(int index)? offsetOf,
}) => PieSeries(
  data: data,
  labels: labels,
  colorOf: _colorOf,
  gap: gap,
  cornerRadius: cornerRadius,
  offsetOf: offsetOf,
  isolate: false,
);

/// The point at [degrees] clockwise from three o'clock, [radius] from the
/// centre.
Offset _at(double degrees, double radius) =>
    _centre + Offset(math.cos(degrees * math.pi / 180), math.sin(degrees * math.pi / 180)) * radius;

/// Where the labels layer of the chart draws its texts.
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

/// The boxes around the leader lines the labels layer of the chart draws.
List<Rect> _leaders(WidgetTester tester) {
  final RenderObject layer = tester.renderObject(
    find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
  );
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  layer.paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return <Rect>[
    for (final RecordedInvocation call in canvas.invocations)
      if (call.invocation.memberName == #drawPath)
        (call.invocation.positionalArguments[0] as ui.Path).getBounds(),
  ];
}

Matcher _near(Offset point) => within<Offset>(distance: 0.01, from: point);

Matcher _nearRect(Rect rect) => within<Rect>(distance: 0.01, from: rect);

// With this margin the circle has a radius of 100 around (200, 150), and
// there are 100 px beside it for labels.
const EdgeInsets _room = EdgeInsets.symmetric(horizontal: 100, vertical: 50);

void main() {
  testWidgets('slices follow each other clockwise from twelve o\'clock, as wide as their values', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(children: <Widget>[_pie(_three())]),
    );
    expect(pixel(250, 100), _red.toARGB32());
    expect(pixel(205, 10), _red.toARGB32(), reason: 'it starts at twelve o\'clock');
    expect(pixel(250, 200), _green.toARGB32());
    expect(pixel(150, 150), _blue.toARGB32());
    expect(pixel(195, 10), _blue.toARGB32());
    expect(pixel(205, 145), _red.toARGB32(), reason: 'a full pie reaches the centre');
    expect(pixel(20, 20), _white, reason: 'outside the circle');
  });

  testWidgets('each slice takes the next colour of the palette', (WidgetTester tester) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(children: <Widget>[PieSeries(data: _three(), isolate: false)]),
    );
    expect(pixel(250, 100), ChartThemeData.defaultPalette[0].toARGB32());
    expect(pixel(250, 200), ChartThemeData.defaultPalette[1].toARGB32());
    expect(pixel(150, 150), ChartThemeData.defaultPalette[2].toARGB32());
  });

  testWidgets('the inner radius of the chart is the hole of a doughnut', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(innerRadius: 0.5, children: <Widget>[_pie(_three())]),
    );
    expect(pixel(200, 150), _white);
    expect(pixel(250, 110), _white, reason: '64 px from the centre, inside the hole of 75');
    expect(pixel(300, 100), _red.toARGB32());
  });

  testWidgets('a row without a positive value has no slice', (WidgetTester tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(
        controller: c,
        children: <Widget>[
          PieSeries(
            data: ChartData.fromValues(<double>[1, double.nan, 0, -3, 1]),
            colorOf: (int index, double value) => index == 0 ? _red : _blue,
            labels: const <String>['a', 'b', 'c', 'd', 'e'],
            isolate: false,
          ),
        ],
      ),
    );
    // Two slices of the same size: the right half and the left half.
    expect(pixel(300, 150), _red.toARGB32());
    expect(pixel(100, 150), _blue.toARGB32());
    expect(c.view!.scale(kChartAngle).range, const ChartRange(0, 2));
    expect(c.series.single.entries.map((ChartSeriesEntry entry) => entry.visible), <bool>[
      true,
      false,
      false,
      false,
      true,
    ]);
  });

  testWidgets('the angle scale fits the sum; on a fixed one the slices cover their share', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(host(PolarChart(controller: c, children: <Widget>[_pie(_three())])));
    expect(c.view!.scale(kChartAngle).range, const ChartRange(0, 4));

    // 25 and 25 of 100: the two quarters on the right, and nothing else.
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(
        angle: const LinearScale(range: FixedRange(0, 100)),
        children: <Widget>[
          _pie(ChartData.fromValues(<double>[25, 25])),
        ],
      ),
    );
    expect(pixel(250, 100), _red.toARGB32());
    expect(pixel(250, 200), _green.toARGB32());
    expect(pixel(150, 150), _white);

    // What lies beyond the scale is cut off: 80, then 20 of the 40.
    pixel = await renderPixels(
      tester,
      PolarChart(
        angle: const LinearScale(range: FixedRange(0, 100)),
        children: <Widget>[
          _pie(ChartData.fromValues(<double>[80, 40])),
        ],
      ),
    );
    expect(pixel(150, 200), _red.toARGB32());
    expect(pixel(150, 60), _green.toARGB32(), reason: 'the last fifth of the circle');
    expect(pixel(190, 20), _green.toARGB32());
  });

  testWidgets('a gap separates the slices; corners are rounded', (WidgetTester tester) async {
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(
        children: <Widget>[
          _pie(ChartData.fromValues(<double>[1, 1]), gap: 10),
        ],
      ),
    );
    // The two halves meet on the line x = 200; each gives up 5 px.
    expect(pixel(203, 250), _white);
    expect(pixel(197, 250), _white);
    expect(pixel(207, 250), _red.toARGB32());
    expect(pixel(193, 250), _green.toARGB32());
    expect(pixel(203, 140), _white, reason: 'as wide near the centre');
    expect(pixel(207, 140), _red.toARGB32());

    pixel = await renderPixels(tester, PolarChart(children: <Widget>[_pie(_three())]));
    expect(pixel(202, 3), _red.toARGB32(), reason: 'a sharp corner at twelve o\'clock');
    pixel = await renderPixels(
      tester,
      PolarChart(children: <Widget>[_pie(_three(), cornerRadius: 12)]),
    );
    expect(pixel(202, 3), _white, reason: 'the corner is cut off');
    expect(pixel(212, 13), _red.toARGB32());
  });

  testWidgets('offsetOf pulls a slice out along its middle', (WidgetTester tester) async {
    final Offset beyond = _at(-45, 160);
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(children: <Widget>[_pie(_three())]),
    );
    expect(pixel(beyond.dx.round(), beyond.dy.round()), _white);
    expect(pixel(204, 146), _red.toARGB32());

    pixel = await renderPixels(
      tester,
      PolarChart(children: <Widget>[_pie(_three(), offsetOf: (int index) => index == 0 ? 20 : 0)]),
    );
    expect(pixel(beyond.dx.round(), beyond.dy.round()), _red.toARGB32());
    expect(pixel(204, 146), _white, reason: 'its point left the centre');
    expect(pixel(250, 200), _green.toARGB32(), reason: 'the others stay');
  });

  testWidgets('a pie is hit by position: the slice, its value, its name and its colour', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          children: <Widget>[
            _pie(_three(), labels: const <String>['a', 'b', 'c']),
          ],
        ),
      ),
    );
    final ChartHit hit = c.hitTest(const Offset(250, 100), mode: ChartHitMode.nearest).single;
    expect(hit.index, 0);
    expect(hit.value, 1);
    expect(hit.label, 'a');
    expect(hit.color, _red);
    expect(hit.distance, 0);
    expect(hit.valueAxis, Axis.horizontal);
    expect(hit.sector!.outerRadius, 150);
    expect(hit.sector!.sweepAngle, closeTo(math.pi / 2, 1e-9));
    expect(hit.position, _near(_at(-45, 75)));
    expect(identical(hit.series, c.series.single), isTrue);

    // Beside the pie: the nearest slice, as far away as it is.
    final ChartHit far = c.hitTest(const Offset(20, 20), mode: ChartHitMode.nearest).single;
    expect(far.index, 2);
    expect(far.distance, closeTo(const Offset(180, 130).distance - 150, 1e-6));
    expect(c.hitTest(const Offset(20, 20), mode: ChartHitMode.nearest, maxDistance: 8), isEmpty);
    // A pie has no points at an x or at a y.
    expect(c.hitTest(const Offset(250, 100)), isEmpty);
    expect(c.hitTest(const Offset(250, 100), mode: ChartHitMode.nearestY), isEmpty);
  });

  testWidgets('data labels: in the middle of a slice, at its rim, or outside it', (
    WidgetTester tester,
  ) async {
    Widget chart(ChartDataLabelPosition position) => host(
      PolarChart(
        children: <Widget>[
          _pie(_three()),
          ChartDataLabels(position: position, style: _style),
        ],
      ),
    );
    // Every label is one character: a square of 10 px. The first slice
    // points to half past one.
    final Offset out = Offset(math.sqrt1_2, -math.sqrt1_2);

    await tester.pumpWidget(chart(ChartDataLabelPosition.center));
    List<Rect> labels = _labels(tester);
    expect(labels, hasLength(3));
    expect(labels[0].center, _near(_at(-45, 75)));
    expect(labels[1].center, _near(_at(45, 75)));
    expect(labels[2].center, _near(_at(180, 75)));

    // At the rim: the outer side of the label is 4 px inside the circle.
    await tester.pumpWidget(chart(ChartDataLabelPosition.inside));
    labels = _labels(tester);
    expect(labels[0].center, _near(_at(-45, 146) - out * 5));
    expect(labels[2].center, _near(_at(180, 146) + const Offset(5, 0)));

    // Outside: the inner side of the label is 4 px outside the circle.
    await tester.pumpWidget(chart(ChartDataLabelPosition.outside));
    labels = _labels(tester);
    expect(labels[0].center, _near(_at(-45, 154) + out * 5));
    expect(labels[2].center, _near(_at(180, 154) - const Offset(5, 0)));
  });

  testWidgets('data labels: no room outside puts it inside; too small a slice has none', (
    WidgetTester tester,
  ) async {
    // The middle slice points straight down, where the plot ends at the rim.
    await tester.pumpWidget(
      host(
        PolarChart(
          children: <Widget>[
            _pie(ChartData.fromValues(<double>[1, 2, 1])),
            const ChartDataLabels(style: _style),
          ],
        ),
      ),
    );
    final List<Rect> labels = _labels(tester);
    expect(labels, hasLength(3));
    expect(labels[1].center, _near(const Offset(200, 291)));

    // A label of 60 px does not fit a slice of a twentieth of the circle.
    await tester.pumpWidget(
      host(
        PolarChart(
          children: <Widget>[
            _pie(ChartData.fromValues(<double>[19, 1])),
            ChartDataLabels(
              position: ChartDataLabelPosition.center,
              style: _style,
              format: (ChartHit mark) => 'slice ${mark.index}',
            ),
          ],
        ),
      ),
    );
    expect(_labels(tester), hasLength(1));
  });

  group('leader lines', () {
    Widget chart(
      ChartData data, {
      ChartLabelLeader leader = const ChartLabelLeader(),
      ChartDataLabelPosition position = ChartDataLabelPosition.outside,
      String? Function(ChartHit mark)? format,
      TextStyle style = _style,
      EdgeInsets margin = _room,
      double Function(int index)? offsetOf,
    }) => PolarChart(
      margin: margin,
      children: <Widget>[
        _pie(data, offsetOf: offsetOf),
        ChartDataLabels(leader: leader, position: position, format: format, style: style),
      ],
    );

    testWidgets('a label stands beside the circle, joined to the middle of its slice', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(chart(_three())));
      // A label is a square of 10 px. Its line leaves the rim 12 px, runs
      // level for 8 px and ends 4 px before the text.
      final Offset bend0 = _at(-45, 112);
      final Offset bend1 = _at(45, 112);
      // The layer writes the left side first, then the right side, each from
      // the top down. The left half points to nine o'clock: its label is
      // left of the circle.
      final List<Rect> labels = _labels(tester);
      expect(labels, hasLength(3));
      expect(labels[0].centerRight, _near(const Offset(76, 150)));
      expect(labels[1].centerLeft, _near(bend0 + const Offset(12, 0)));
      expect(labels[2].centerLeft, _near(bend1 + const Offset(12, 0)));

      final List<Rect> lines = _leaders(tester);
      expect(lines, hasLength(3));
      expect(lines[0], _nearRect(const Rect.fromLTRB(80, 150, 100, 150)));
      expect(lines[1], _nearRect(Rect.fromPoints(_at(-45, 100), bend0 + const Offset(8, 0))));
      expect(lines[2], _nearRect(Rect.fromPoints(_at(45, 100), bend1 + const Offset(8, 0))));
    });

    testWidgets('the line has the colour of its slice, or one of its own', (
      WidgetTester tester,
    ) async {
      // Three pixels wide, so that a row of pixels is covered whole.
      int Function(int x, int y) pixel = await renderPixels(
        tester,
        chart(_three(), leader: const ChartLabelLeader(width: 3)),
      );
      expect(pixel(84, 150), _blue.toARGB32(), reason: 'the level part, left of the circle');
      expect(pixel(94, 150), _blue.toARGB32(), reason: 'the part that leaves the rim');
      expect(pixel(283, 71), _red.toARGB32());
      expect(pixel(283, 229), _green.toARGB32());
      expect(pixel(84, 140), _white);

      pixel = await renderPixels(
        tester,
        chart(_three(), leader: const ChartLabelLeader(width: 3, color: Color(0xFF000000))),
      );
      expect(pixel(84, 150), 0xFF000000);
      expect(pixel(283, 71), 0xFF000000);

      // No width, no line: the labels stay where they are.
      await tester.pumpWidget(host(chart(_three(), leader: const ChartLabelLeader(width: 0))));
      expect(_leaders(tester), isEmpty);
      expect(_labels(tester)[0].centerRight, _near(const Offset(76, 150)));
    });

    testWidgets('a longer line and a longer level part move the label out', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        host(chart(_three(), leader: const ChartLabelLeader(length: 20, run: 30))),
      );
      expect(_labels(tester)[0].centerRight, _near(const Offset(200 - 120 - 30 - 4, 150)));
      expect(_labels(tester)[1].centerLeft, _near(_at(-45, 120) + const Offset(34, 0)));
      expect(_leaders(tester)[0], _nearRect(const Rect.fromLTRB(50, 150, 100, 150)));
    });

    testWidgets('a slice that is pulled out takes its line and its label with it', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(chart(_three(), offsetOf: (int index) => index == 2 ? 10 : 0)));
      expect(_labels(tester)[0].centerRight, _near(const Offset(66, 150)));
      expect(_leaders(tester)[0], _nearRect(const Rect.fromLTRB(70, 150, 90, 150)));
      expect(_labels(tester)[1].centerLeft, _near(_at(-45, 112) + const Offset(12, 0)));
    });

    testWidgets('labels that would cover each other move apart, and stay off the pie', (
      WidgetTester tester,
    ) async {
      // Four slices of a hundredth each, just right of twelve o'clock: their
      // labels all want to be at about y = 38 to 41.
      await tester.pumpWidget(host(chart(ChartData.fromValues(<double>[1, 1, 1, 1, 96]))));
      final List<Rect> labels = _labels(tester);
      expect(labels, hasLength(5));
      // The big slice has its label on the left; the four are on the right,
      // from the top down in the order of their slices.
      final List<Rect> right = labels.where((Rect r) => r.left > 200).toList()
        ..sort((Rect a, Rect b) => a.top.compareTo(b.top));
      expect(right, hasLength(4));
      // The first one is where it wants to be, at the height of its bend.
      expect(right[0].center.dy, closeTo(_at(-90 + 1.8, 112).dy, 0.01));
      for (int i = 1; i < 4; i++) {
        expect(right[i].top, closeTo(right[i - 1].bottom + 2, 0.01), reason: 'label $i');
      }
      for (final Rect label in right) {
        // Each starts 12 px right of the circle of the bends, at its height.
        final double dy = label.center.dy - 150;
        expect(label.left, closeTo(200 + math.sqrt(112 * 112 - dy * dy) + 12, 0.01));
      }
      // The lines of the labels that moved have one more corner, and all of
      // them start on the rim.
      final List<Rect> lines = _leaders(tester);
      expect(lines, hasLength(5));
      for (final Rect line in lines.where((Rect r) => r.left > 200)) {
        expect(line.left, greaterThan(200));
        expect(line.left, lessThan(200 + 100 * math.sin(4 * 3.6 * math.pi / 180)));
      }
    });

    testWidgets('where a side has more labels than room, the narrowest slices have none', (
      WidgetTester tester,
    ) async {
      // Labels of 30 px: nine fit one side of the plot of 300 px. The right
      // half of the pie has twelve slices, three of them half as wide.
      const List<double> rightHalf = <double>[2, 1, 2, 2, 1, 2, 2, 1, 2, 2, 2, 2];
      await tester.pumpWidget(
        host(
          chart(
            ChartData.fromValues(<double>[...rightHalf, 21]),
            style: _style.copyWith(fontSize: 30),
            // The label of a narrow slice is twice as wide as the others.
            format: (ChartHit mark) => mark.value == 1 ? 'ab' : 'a',
          ),
        ),
      );
      final List<Rect> labels = _labels(tester);
      final List<Rect> right = labels.where((Rect r) => r.left > 200).toList()
        ..sort((Rect a, Rect b) => a.top.compareTo(b.top));
      expect(right, hasLength(9));
      expect(labels, hasLength(10), reason: 'nine on the right and the one of the left half');
      expect(right.first.top, greaterThanOrEqualTo(0));
      expect(right.last.bottom, lessThanOrEqualTo(300));
      for (int i = 1; i < right.length; i++) {
        expect(right[i].top, greaterThanOrEqualTo(right[i - 1].bottom + 2 - 0.01));
      }
      // The three narrow slices are the ones left out.
      expect(right.map((Rect r) => r.width.round()).toSet(), <int>{30});
      expect(_leaders(tester), hasLength(10));
    });

    testWidgets('a label of two lines is aligned to its side of the circle', (
      WidgetTester tester,
    ) async {
      final int Function(int x, int y) pixel = await renderPixels(
        tester,
        chart(_three(), format: (ChartHit mark) => 'ab\nabcd'),
      );
      final List<Rect> labels = _labels(tester);
      expect(labels[0].size, const Size(40, 20));
      expect(labels[0].centerRight, _near(const Offset(76, 150)));
      // Left of the circle the short line ends where the long one does.
      expect(pixel(46, 145), _white);
      expect(pixel(66, 145), 0xFF000000);
      expect(pixel(46, 155), 0xFF000000);
      // Right of it both lines start together, 12 px from the bend.
      final double left = _at(-45, 112).dx + 12;
      final int y = _at(-45, 112).dy.round();
      expect(pixel((left + 5).round(), y - 5), 0xFF000000);
      expect(pixel((left + 25).round(), y - 5), _white);
      expect(pixel((left + 25).round(), y + 5), 0xFF000000);
    });

    testWidgets('a label too wide for the room beside the circle is written without a line', (
      WidgetTester tester,
    ) async {
      // No margin: the circle has a radius of 150, and left of it are 50 px.
      await tester.pumpWidget(
        host(
          chart(
            _three(),
            margin: EdgeInsets.zero,
            format: (ChartHit mark) => 'slice ${mark.index}',
          ),
        ),
      );
      final List<Rect> labels = _labels(tester);
      expect(labels, hasLength(3));
      expect(_leaders(tester), hasLength(2), reason: 'the two on the right have room');
      // The third is inside its slice, at the rim, as it is without a leader.
      expect(labels.where((Rect r) => r.center.dx < 200).single.center, _near(_at(180, 111)));
    });

    testWidgets('a leader applies to labels outside only, and other marks are placed as before', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(host(chart(_three(), position: ChartDataLabelPosition.center)));
      expect(_leaders(tester), isEmpty);
      expect(_labels(tester)[2].center, _near(_at(180, 50)));

      // The corners of a radar chart are points: no lines, the same places.
      Widget radar(ChartLabelLeader? leader) => host(
        PolarChart(
          angle: const ChartScale.band(),
          radius: const LinearScale(range: FixedRange(0, 10)),
          margin: _room,
          children: <Widget>[
            RadarSeries(data: ChartData.fromValues(<double>[5, 5, 5, 5]), isolate: false),
            ChartDataLabels(leader: leader, style: _style),
          ],
        ),
      );
      await tester.pumpWidget(radar(null));
      final List<Rect> plain = _labels(tester);
      await tester.pumpWidget(radar(const ChartLabelLeader()));
      expect(_labels(tester), plain);
      expect(_leaders(tester), isEmpty);
    });
  });

  testWidgets('a legend shows one item per named slice and reports taps on them', (
    WidgetTester tester,
  ) async {
    final List<(ChartSeries, int)> taps = <(ChartSeries, int)>[];
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          bottom: <Widget>[
            ChartLegend(
              onEntryTap: (ChartSeries series, ChartSeriesEntry entry) =>
                  taps.add((series, entry.index)),
            ),
          ],
          children: <Widget>[
            PieSeries(
              data: ChartData.fromValues(<double>[1, 0, 2, 3]),
              labels: const <String>['Rent', 'Food', 'Fun'],
              colorOf: _colorOf,
            ),
          ],
        ),
      ),
    );
    // Complete on the first frame. The fourth slice has no name, so no item.
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Fun'), findsOneWidget);
    expect(find.byType(Opacity), findsNWidgets(3));
    // A slice without a value is listed, dimmed.
    double opacityOf(String label) => tester
        .widget<Opacity>(find.ancestor(of: find.text(label), matching: find.byType(Opacity)))
        .opacity;
    expect(opacityOf('Rent'), 1);
    expect(opacityOf('Food'), 0.4);
    // The dots are in the colours of the slices.
    final List<Color?> dots = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((DecoratedBox box) => (box.decoration as BoxDecoration).color)
        .toList();
    expect(dots, <Color?>[_red, _green, _blue]);

    await tester.tap(find.text('Fun'));
    expect(taps, <(ChartSeries, int)>[(c.series.single, 2)]);
  });

  testWidgets('a legend: entryBuilder builds the items of the slices', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(
        PolarChart(
          top: <Widget>[
            ChartLegend(
              entryBuilder: (BuildContext context, ChartSeries series, ChartSeriesEntry entry) =>
                  Text('${entry.index}: ${entry.label}'),
            ),
          ],
          children: <Widget>[
            _pie(_three(), labels: const <String>['a', 'b', 'c']),
          ],
        ),
      ),
    );
    expect(find.text('0: a'), findsOneWidget);
    expect(find.text('2: c'), findsOneWidget);
  });

  testWidgets('ChartCrosshair.point and a tooltip name the slice under the pointer', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          innerRadius: 0.5,
          children: <Widget>[
            _pie(_three(), labels: const <String>['a', 'b', 'c']),
            const ChartCrosshair.point(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(310, 210)));
    await tester.pump();
    expect(find.text('b: '), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(c.hitsFor(c.focus.value!).single.index, 1);
    // The crosshair draws nothing: no lines, and no dot on a slice.
    final RenderObject crosshair = tester.renderObject(
      find.descendant(of: find.byType(ChartCrosshair), matching: find.byType(ChartPaint)),
    );
    expect(crosshair, isNot(paints..line()));
    expect(crosshair, isNot(paints..circle()));

    await tester.sendEventToBinding(mouse.hover(const Offset(120, 150)));
    await tester.pump();
    expect(find.text('c: '), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('b: '), findsNothing);

    // In the hole, more than 8 px from every slice, nothing is pointed at.
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 150)));
    await tester.pump();
    expect(find.text('c: '), findsNothing);
    expect(c.hitsFor(c.focus.value!), isEmpty);
  });

  testWidgets('ChartAppear: reveal draws the pie in around its centre, grow from the centre', (
    WidgetTester tester,
  ) async {
    Widget chart(ChartAppearEffect effect) => PolarChart(
      children: <Widget>[
        ChartAppear(
          duration: const Duration(seconds: 1),
          curve: Curves.linear,
          effect: effect,
          child: _pie(_three()),
        ),
      ],
    );
    int Function(int x, int y) pixel = await renderPixels(tester, chart(ChartAppearEffect.reveal));
    expect(pixel(250, 100), _white);
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    // Half way: the half from twelve to six o'clock.
    expect(pixel(250, 100), _red.toARGB32());
    expect(pixel(250, 200), _green.toARGB32());
    expect(pixel(150, 150), _white);
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    expect(pixel(150, 150), _blue.toARGB32());

    await tester.pumpWidget(const SizedBox());
    pixel = await renderPixels(tester, chart(ChartAppearEffect.growY));
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    // Half way: a pie of half the radius.
    expect(pixel(230, 130), _red.toARGB32());
    expect(pixel(300, 100), _white);
    expect(pixel(110, 150), _white);
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    expect(pixel(300, 100), _red.toARGB32());
  });

  testWidgets('AnimatedChartData moves the slices to new values', (WidgetTester tester) async {
    Widget chart(ChartData data) => PolarChart(
      children: <Widget>[
        AnimatedChartData(
          data: data,
          duration: const Duration(seconds: 1),
          curve: Curves.linear,
          animateOnMount: false,
          builder: (BuildContext context, ChartData animated) => _pie(animated),
        ),
      ],
    );
    // A quarter and three quarters.
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      chart(ChartData.fromValues(<double>[1, 3])),
    );
    expect(pixel(250, 200), _green.toARGB32());
    await tester.pumpWidget(
      host(
        RepaintBoundary(
          key: const Key('shot'),
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: chart(ChartData.fromValues(<double>[3, 1])),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    // Half way they are two halves.
    expect(pixel(250, 200), _red.toARGB32());
    expect(pixel(150, 200), _green.toARGB32());
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    expect(pixel(150, 200), _red.toARGB32());
    expect(pixel(150, 100), _green.toARGB32());
  });

  testWidgets('outside a PolarChart a pie says where it belongs', (WidgetTester tester) async {
    await tester.pumpWidget(host(Chart(children: <Widget>[_pie(_three())])));
    final Object? error = tester.takeException();
    expect(error, isFlutterError);
    expect(error.toString(), contains('must be placed in a PolarChart'));
  });

  testWidgets('a pie in a chart of your own, with its scales registered by hand', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      ChartPolarScope(
        polar: const ChartPolar(angleScale: 'share', radiusScale: 'depth'),
        child: Chart(
          xScales: const <Object, ChartScale>{'share': LinearScale()},
          yScales: const <Object, ChartScale>{'depth': LinearScale()},
          children: <Widget>[_pie(_three())],
        ),
      ),
    );
    expect(pixel(250, 100), _red.toARGB32());
    expect(pixel(150, 150), _blue.toARGB32());
  });
}
