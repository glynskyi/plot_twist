import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// In the 400 x 300 host a polar chart is a circle of radius 150 around
// (200, 150). On a band scale of four bands the first bar is centred on
// twelve o'clock and a bar is a quarter turn wide; the radius scale shows 0
// to 10, so a value of 5 ends 75 px from the centre.
const ChartScale _four = ChartScale.band(labels: <String>['N', 'E', 'S', 'W']);
const ChartScale _ten = LinearScale(range: FixedRange(0, 10));
const int _white = 0xFFFFFFFF;
const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const Color _blue = Color(0xFF0000FF);
const Offset _centre = Offset(200, 150);
const TextStyle _style = TextStyle(fontSize: 10, height: 1, color: Color(0xFF000000));

ChartData _winds() => ChartData.fromValues(<double>[10, 5, 10, 0]);

Widget _rose(
  ChartData data, {
  ChartController? controller,
  ChartScale angle = _four,
  ChartScale radius = _ten,
  double innerRadius = 0,
  double baseline = 0,
  int? baseColumn,
  double widthFactor = 1,
  double gap = 0,
  double cornerRadius = 0,
  ChartBarColor? colorOf,
  List<Widget> more = const <Widget>[],
}) => PolarChart(
  controller: controller,
  angle: angle,
  radius: radius,
  innerRadius: innerRadius,
  children: <Widget>[
    RoseSeries(
      data: data,
      label: 'Wind',
      color: _red,
      colorOf: colorOf,
      baseline: baseline,
      baseColumn: baseColumn,
      widthFactor: widthFactor,
      gap: gap,
      cornerRadius: cornerRadius,
      isolate: false,
    ),
    ...more,
  ],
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

void main() {
  testWidgets('a bar stands at its row, as long as its value', (WidgetTester tester) async {
    final int Function(int x, int y) pixel = await renderPixels(tester, _rose(_winds()));
    int at(double degrees, double radius) {
      final Offset p = _at(degrees, radius);
      return pixel(p.dx.round(), p.dy.round());
    }

    // North and south reach the circle, east half way, west has no bar.
    expect(at(-90, 140), _red.toARGB32());
    expect(at(90, 140), _red.toARGB32());
    expect(at(0, 70), _red.toARGB32());
    expect(at(0, 80), _white);
    expect(at(180, 20), _white);
    // A bar is a quarter turn wide, centred on its row.
    expect(at(-90 - 40, 140), _red.toARGB32());
    expect(at(-90 + 40, 140), _red.toARGB32());
    expect(at(-90 + 50, 140), _white, reason: 'east is shorter');
  });

  testWidgets('a value beyond the radius scale stops at its end; a missing value has no bar', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _rose(ChartData.fromValues(<double>[double.nan, 25, 5, 5])),
    );
    expect(pixel(345, 150), _red.toARGB32());
    expect(pixel(356, 150), _white, reason: 'the bar ends at the circle');
    expect(pixel(200, 60), _white, reason: 'no bar for a missing value');
  });

  testWidgets('a bar can start at a baseline, at a value of its own, or at the inner radius', (
    WidgetTester tester,
  ) async {
    // From 5 to 10: the outer half.
    int Function(int x, int y) pixel = await renderPixels(tester, _rose(_winds(), baseline: 5));
    expect(pixel(200, 40), _red.toARGB32());
    expect(pixel(200, 110), _white);

    // From 2 to 4, by a column: 30 to 60 px.
    final ChartData range = ChartData(valueColumns: 2)
      ..addRow(0, <double>[4, 2])
      ..addRow(1, <double>[4, 2])
      ..addRow(2, <double>[4, 2])
      ..addRow(3, <double>[4, 2]);
    pixel = await renderPixels(tester, _rose(range, baseColumn: 1));
    expect(pixel(200, 105), _red.toARGB32());
    expect(pixel(200, 135), _white);
    expect(pixel(200, 80), _white);

    // With a hole of half the radius, zero is 75 px from the centre.
    pixel = await renderPixels(tester, _rose(_winds(), innerRadius: 0.5));
    expect(pixel(200, 100), _white, reason: 'the hole');
    expect(pixel(200, 40), _red.toARGB32());
    expect(pixel(300, 150), _red.toARGB32(), reason: 'east ends at 112.5 px');
    expect(pixel(320, 150), _white);
  });

  testWidgets('stacked: the upper series starts where the lower one ends', (
    WidgetTester tester,
  ) async {
    final List<ChartData> layers = ChartData.stacked(<ChartData>[
      ChartData.fromValues(<double>[4, 4, 4, 4]),
      ChartData.fromValues(<double>[4, 2, 4, 2]),
    ]);
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(
        angle: _four,
        radius: _ten,
        children: <Widget>[
          RoseSeries(data: layers[0], baseColumn: 1, color: _red, isolate: false),
          RoseSeries(data: layers[1], baseColumn: 1, color: _blue, isolate: false),
        ],
      ),
    );
    // North: red to 60 px, blue to 120 px.
    expect(pixel(200, 110), _red.toARGB32());
    expect(pixel(200, 60), _blue.toARGB32());
    expect(pixel(200, 20), _white);
    // East: blue ends at 90 px.
    expect(pixel(280, 150), _blue.toARGB32());
    expect(pixel(300, 150), _white);
  });

  testWidgets('a narrower bar, a gap between neighbours, rounded corners and a colour per bar', (
    WidgetTester tester,
  ) async {
    final ChartData all = ChartData.fromValues(<double>[10, 10, 10, 10]);
    int Function(int x, int y) pixel = await renderPixels(tester, _rose(all));
    int at(double degrees, double radius) {
      final Offset p = _at(degrees, radius);
      return pixel(p.dx.round(), p.dy.round());
    }

    // Four bars that touch fill the circle, also where two of them meet.
    expect(at(-45, 100), _red.toARGB32());
    expect(at(-90 + 44, 147), _red.toARGB32());

    pixel = await renderPixels(tester, _rose(all, gap: 8));
    expect(at(-45, 100), _white, reason: 'the gap');
    expect(at(-45, 40), _white, reason: 'as wide near the centre');
    expect(at(-90, 100), _red.toARGB32());
    // Two pixels inside the corner between the edge and the circle.
    expect(at(-90 + 42.7, 148), _red.toARGB32());

    pixel = await renderPixels(tester, _rose(all, widthFactor: 0.5));
    expect(at(-90 + 20, 100), _red.toARGB32());
    expect(at(-90 + 26, 100), _white, reason: 'half a band is 22.5° to either side');

    pixel = await renderPixels(tester, _rose(all, gap: 8, cornerRadius: 12));
    expect(at(-90 + 42.7, 148), _white, reason: 'the corner is rounded off');
    expect(at(-90 + 36, 146), _red.toARGB32());
    expect(at(-90, 146), _red.toARGB32());

    pixel = await renderPixels(
      tester,
      _rose(all, colorOf: (int index, double x, double y) => index == 1 ? _green : null),
    );
    expect(at(0, 100), _green.toARGB32());
    expect(at(90, 100), _red.toARGB32());
  });

  testWidgets('automatic ranges: the rows with their width on the angle scale, the values and '
      'the baseline on the radius scale', (WidgetTester tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          children: <Widget>[
            RoseSeries(data: ChartData.fromValues(<double>[4, 9, 6, 2])),
          ],
        ),
      ),
    );
    expect(c.view!.scale(kChartAngle).range, const ChartRange(-0.5, 3.5));
    expect(c.view!.scale(kChartRadius).range, const ChartRange(0, 9));
    // On a linear scale the first bar starts at the start angle: twelve to
    // three o'clock.
    final ChartHit first = c.hitTest(_at(-45, 30), mode: ChartHitMode.nearest).single;
    expect(first.index, 0);
    expect(first.distance, 0);
    expect(first.sector!.startAngle, closeTo(-math.pi / 2, 1e-9));
    expect(first.sector!.sweepAngle, closeTo(math.pi / 2, 1e-9));
  });

  testWidgets('a bar is hit by position; its value is drawn at its end', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(host(_rose(_winds(), controller: c)));
    final ChartHit hit = c.hitTest(const Offset(260, 150), mode: ChartHitMode.nearest).single;
    expect(hit.index, 1);
    expect(hit.value, 5);
    expect(hit.x, 1, reason: 'its row');
    expect(hit.y, 5);
    expect(hit.base, 0);
    expect(hit.distance, 0);
    expect(hit.valueAxis, Axis.vertical);
    expect(hit.sector!.innerRadius, 0);
    expect(hit.sector!.outerRadius, closeTo(75, 1e-9));
    expect(hit.position, within<Offset>(distance: 1e-6, from: const Offset(275, 150)));
    expect(hit.series!.label, 'Wind');

    // 25 px beyond the end of the bar.
    final ChartHit far = c.hitTest(const Offset(300, 150), mode: ChartHitMode.nearest).single;
    expect(far.index, 1);
    expect(far.distance, closeTo(25, 1e-6));
    expect(c.hitTest(const Offset(300, 150), mode: ChartHitMode.nearest, maxDistance: 8), isEmpty);
    expect(c.hitTest(const Offset(260, 150)), isEmpty, reason: 'no points at an x');

    // A value below its base is drawn at the inner end of its bar.
    await tester.pumpWidget(host(_rose(_winds(), controller: c, baseline: 8)));
    final ChartHit below = c.hitTest(const Offset(300, 150), mode: ChartHitMode.nearest).single;
    expect(below.value, 5);
    expect(below.base, 8);
    expect(below.position, within<Offset>(distance: 1e-6, from: const Offset(275, 150)));
  });

  testWidgets('ChartCrosshair.point, a tooltip and a legend work as with other series', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        PolarChart(
          angle: _four,
          radius: _ten,
          bottom: const <Widget>[ChartLegend()],
          children: <Widget>[
            RoseSeries(data: _winds(), label: 'Wind'),
            const ChartCrosshair.point(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    expect(find.text('Wind'), findsOneWidget, reason: 'the legend');
    final Offset centre = tester.getCenter(find.byType(ChartStack));
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(centre + const Offset(30, 0)));
    await tester.pump();
    expect(find.text('Wind: '), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    await tester.sendEventToBinding(mouse.hover(centre + const Offset(-30, 0)));
    await tester.pump();
    expect(find.text('Wind: '), findsNothing, reason: 'west has no bar');
  });

  testWidgets('data labels stand beyond the end of each bar', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(
        _rose(
          ChartData.fromValues(<double>[5, 5, 5, 5]),
          more: const <Widget>[ChartDataLabels(style: _style)],
        ),
      ),
    );
    // One character is a square of 10 px, 4 px beyond the end at 75 px.
    final List<Rect> labels = _labels(tester);
    expect(labels, hasLength(4));
    expect(labels[0].center, within<Offset>(distance: 0.01, from: const Offset(200, 66)));
    expect(labels[1].center, within<Offset>(distance: 0.01, from: const Offset(284, 150)));
    expect(labels[3].center, within<Offset>(distance: 0.01, from: const Offset(116, 150)));
  });

  testWidgets('AnimatedChartData lets the bars grow', (WidgetTester tester) async {
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      PolarChart(
        angle: _four,
        radius: _ten,
        children: <Widget>[
          AnimatedChartData(
            data: ChartData.fromValues(<double>[10, 10, 10, 10]),
            duration: const Duration(seconds: 1),
            curve: Curves.linear,
            builder: (BuildContext context, ChartData animated) =>
                RoseSeries(data: animated, color: _red, isolate: false),
          ),
        ],
      ),
    );
    expect(pixel(200, 110), _white);
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    // Half way: 5 of 10.
    expect(pixel(200, 110), _red.toARGB32());
    expect(pixel(200, 40), _white);
    await tester.pump(const Duration(milliseconds: 500));
    pixel = await capturePixels(tester);
    expect(pixel(200, 40), _red.toARGB32());
  });

  testWidgets('outside a PolarChart a rose says where it belongs', (WidgetTester tester) async {
    await tester.pumpWidget(host(Chart(children: <Widget>[RoseSeries(data: _winds())])));
    final Object? error = tester.takeException();
    expect(error, isFlutterError);
    expect(error.toString(), contains('must be placed in a PolarChart'));
  });
}
