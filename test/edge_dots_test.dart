import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

const Color _red = Color(0xFFFF0000);
const int _drawn = 0xFFFF0000;
const int _white = 0xFFFFFFFF;

/// Dots on the edge of the plot, where the first and the last value of a
/// chart are unless its range has a padding.
void main() {
  const ChartScale fixed = LinearScale(range: FixedRange(0, 10));

  // The plot is 320 × 220 with its corner at (40, 40).
  Widget chart(List<Widget> children, {ChartController? controller, ChartScale x = fixed}) => Chart(
    controller: controller,
    x: x,
    y: fixed,
    left: const <Widget>[SizedBox(width: 40)],
    top: const <Widget>[SizedBox(height: 40)],
    right: const <Widget>[SizedBox(width: 40)],
    bottom: const <Widget>[SizedBox(height: 40)],
    children: children,
  );

  // The four corners of the plot and the middle of its left edge.
  final ChartData corners = ChartData.fromXY(<double>[0, 0, 0, 10, 10], <double>[0, 5, 10, 10, 0]);
  // Pixels outside the plot that a dot of radius 6 covers there.
  const List<(int, int)> outside = <(int, int)>[
    (37, 263), (36, 150), (37, 37), (363, 37), (363, 263), //
  ];

  for (final (String name, Widget Function(bool clip) series) in <(String, Widget Function(bool))>[
    (
      'line',
      (bool clip) => LineSeries(data: corners, color: _red, width: 0, pointRadius: 6, clip: clip),
    ),
    (
      'scatter',
      (bool clip) => ScatterSeries(data: corners, color: _red, pointRadius: 6, clip: clip),
    ),
  ]) {
    testWidgets('$name: a dot on the edge is whole', (WidgetTester tester) async {
      for (final bool clip in <bool>[true, false]) {
        final int Function(int, int) pixel = await renderPixels(
          tester,
          chart(<Widget>[series(clip)]),
        );
        for (final (int x, int y) in outside) {
          expect(pixel(x, y), _drawn, reason: '($x, $y), clip: $clip');
        }
      }
    });

    testWidgets('$name: a dot that leaves the plot is cut a radius outside it', (
      WidgetTester tester,
    ) async {
      // The middle of the dot in the top right corner is four pixels to the
      // right of the plot, so the dot would reach from 358 to 370.
      final int Function(int, int) pixel = await renderPixels(
        tester,
        chart(<Widget>[series(true)], x: const LinearScale(range: FixedRange(-0.125, 9.875))),
      );
      expect(pixel(359, 40), _drawn, reason: 'still in the plot');
      expect(pixel(364, 40), _drawn);
      expect(pixel(367, 40), _white);
    });
  }

  testWidgets('a bubble shows as long as a part of it is in the plot', (WidgetTester tester) async {
    for (final (double from, bool reversed) in <(double, bool)>[(1, false), (1, true)]) {
      // The middle of the bubble is 32 pixels outside, and it is 40 wide.
      final ChartData bubbles = ChartData(valueColumns: 2)
        ..addRow(0, <double>[5, 40])
        ..addRow(8, <double>[1, 5]);
      final int Function(int, int) pixel = await renderPixels(
        tester,
        chart(<Widget>[
          ScatterSeries(data: bubbles, sizeColumn: 1, color: _red),
        ], x: LinearScale(range: FixedRange(from, from + 10), reversed: reversed)),
      );
      expect(pixel(reversed ? 357 : 43, 150), _drawn, reason: 'reversed: $reversed');
      expect(pixel(reversed ? 345 : 55, 150), _white, reason: 'reversed: $reversed');
    }
  });

  testWidgets('the line and its area still end at the plot', (WidgetTester tester) async {
    final ChartData wide = ChartData.fromXY(<double>[-5, 0, 10, 15], <double>[5, 5, 5, 5]);
    for (final double radius in <double>[0, 6]) {
      final int Function(int, int) pixel = await renderPixels(
        tester,
        chart(<Widget>[
          LineSeries(
            data: wide,
            color: _red,
            width: 4,
            fillColor: _red,
            baseline: -5,
            pointRadius: radius,
          ),
        ]),
      );
      expect(pixel(42, 150), _drawn);
      expect(pixel(200, 240), _drawn);
      // Next to the dot, and above, beside and below the plot.
      for (final (int x, int y) in <(int, int)>[(30, 150), (38, 170), (370, 150), (200, 262)]) {
        expect(pixel(x, y), _white, reason: '($x, $y) with dots of $radius');
      }
    }
  });

  testWidgets('bubbles are cut at the plot', (WidgetTester tester) async {
    final ChartData bubbles = ChartData(valueColumns: 2)
      ..addRow(0, <double>[5, 30])
      ..addRow(5, <double>[0, 30]);
    int Function(int, int) pixel = await renderPixels(
      tester,
      chart(<Widget>[ScatterSeries(data: bubbles, sizeColumn: 1, color: _red)]),
    );
    expect(pixel(60, 150), _drawn);
    expect(pixel(36, 150), _white);
    expect(pixel(200, 264), _white);
    pixel = await renderPixels(
      tester,
      chart(<Widget>[ScatterSeries(data: bubbles, sizeColumn: 1, color: _red, clip: false)]),
    );
    expect(pixel(36, 150), _drawn);
    expect(pixel(200, 264), _drawn);
  });

  testWidgets('a bubble at a value the scale cannot show is left out', (WidgetTester tester) async {
    final ChartData bubbles = ChartData(valueColumns: 2)
      ..addRow(1, <double>[0, 10])
      ..addRow(2, <double>[-4, 10])
      ..addRow(3, <double>[100, 10]);
    // With no height either, its place used to be no number at all.
    for (final double height in <double>[300, 0]) {
      await tester.pumpWidget(
        host(
          Chart(
            y: const LogScale(range: FixedRange(1, 1000)),
            children: <Widget>[ScatterSeries(data: bubbles, sizeColumn: 1)],
          ),
          size: Size(400, height),
        ),
      );
      expect(tester.takeException(), isNull, reason: '$height high');
    }
  });

  testWidgets('the dot of a crosshair on the edge is whole', (WidgetTester tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await renderPixels(
      tester,
      chart(<Widget>[
        LineSeries(data: corners, color: _red, width: 0),
        const ChartCrosshair(mode: ChartHitMode.nearest, vertical: false, pointRadius: 6),
      ], controller: c),
    );
    c.focus.value = const ChartFocus(x: 0, y: 5, mode: ChartHitMode.nearest);
    await tester.pump();
    final int Function(int, int) pixel = await capturePixels(tester);
    expect(pixel(36, 150), _drawn);
    expect(pixel(44, 150), _drawn);
  });

  testWidgets('the lines of a crosshair end at the plot', (WidgetTester tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await renderPixels(
      tester,
      chart(<Widget>[
        LineSeries(data: corners, width: 0),
        const ChartCrosshair(horizontal: true, color: _red, width: 6, showPoints: false),
      ], controller: c),
    );
    c.focus.value = ChartFocus(x: 0, y: 10, source: c);
    await tester.pump();
    final int Function(int, int) pixel = await capturePixels(tester);
    expect(pixel(41, 150), _drawn);
    expect(pixel(38, 150), _white);
    expect(pixel(200, 41), _drawn);
    expect(pixel(200, 38), _white);
  });
}
