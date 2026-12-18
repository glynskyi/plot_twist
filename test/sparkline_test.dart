import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// In the 400 x 300 host a sparkline over the values 0 to 10 has a value of 1
// every 30 px, and its first value at the left edge and its last at the right.
const ChartRangePolicy _ten = FixedRange(0, 10);
const int _white = 0xFFFFFFFF;
const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const Color _blue = Color(0xFF0000FF);

/// The centres of the dots of the sparkline, in the coordinates of its plot.
List<Offset> _dots(WidgetTester tester) {
  final Finder layer = find.descendant(
    of: find.byType(ScatterSeries),
    matching: find.byType(ChartPaint),
  );
  if (layer.evaluate().isEmpty) return const <Offset>[];
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  tester.renderObject(layer).paint(TestRecordingPaintingContext(canvas), Offset.zero);
  return <Offset>[
    for (final RecordedInvocation call in canvas.invocations)
      if (call.invocation.memberName == #drawRawPoints)
        for (int i = 0; i < (call.invocation.positionalArguments[1] as Float32List).length; i += 2)
          Offset(
            (call.invocation.positionalArguments[1] as Float32List)[i],
            (call.invocation.positionalArguments[1] as Float32List)[i + 1],
          ),
  ];
}

/// The data of the line of the sparkline.
ChartData _data(WidgetTester tester) => tester.widget<LineSeries>(find.byType(LineSeries)).data;

void main() {
  testWidgets('a line from the first value at the left edge to the last at the right', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline(<double>[0, 10], range: _ten, width: 4, color: _red),
    );
    // From the pixel (0, 300) to (400, 0).
    expect(pixel(200, 150), _red.toARGB32());
    expect(pixel(100, 225), _red.toARGB32());
    expect(pixel(300, 75), _red.toARGB32());
    expect(pixel(200, 100), _white);
    expect(pixel(200, 200), _white);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in a right-to-left app the first value is at the right edge', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Sparkline(<double>[0, 10], range: _ten, width: 4, color: _red),
      ),
    );
    // From the pixel (400, 300) to (0, 0).
    expect(pixel(200, 150), _red.toARGB32());
    expect(pixel(300, 225), _red.toARGB32());
    expect(pixel(100, 75), _red.toARGB32());
    expect(pixel(100, 225), _white);
    expect(pixel(300, 75), _white);
  });

  testWidgets('fills the box it is given, and is 80 by 24 without one', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(const Sparkline(<double>[1, 2, 3])));
    expect(tester.getSize(find.byType(Sparkline)), const Size(400, 300));

    await tester.pumpWidget(host(const Sparkline(<double>[1, 2, 3]), size: const Size(96, 28)));
    expect(tester.getSize(find.byType(Sparkline)), const Size(96, 28));

    Widget free(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: UnconstrainedBox(child: child),
    );
    await tester.pumpWidget(free(const Sparkline(<double>[1, 2, 3])));
    expect(tester.getSize(find.byType(Sparkline)), const Size(80, 24));
    // The room for the dots is part of that size.
    await tester.pumpWidget(
      free(const Sparkline(<double>[1, 2, 3], points: SparklinePoints.all, pointRadius: 3)),
    );
    expect(tester.getSize(find.byType(Sparkline)), const Size(80, 24));
    expect(tester.getSize(find.byType(Chart)), const Size(74, 18));
    await tester.pumpWidget(free(const Sparkline.bars(<double>[1, 2, 3])));
    expect(tester.getSize(find.byType(Sparkline)), const Size(80, 24));
  });

  testWidgets('new values are drawn; an equal list is not drawn again', (
    WidgetTester tester,
  ) async {
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      Sparkline(<double>[5, 5], range: _ten, width: 4, color: _red),
    );
    expect(pixel(200, 150), _red.toARGB32());
    final ChartData data = _data(tester);
    final int revision = data.revision;

    // Another list with the same values, and a gap that is still a gap.
    pixel = await renderPixels(
      tester,
      Sparkline(<double>[5, 5], range: _ten, width: 4, color: _red),
    );
    expect(identical(_data(tester), data), isTrue);
    expect(data.revision, revision);

    pixel = await renderPixels(
      tester,
      Sparkline(<double>[2, 2], range: _ten, width: 4, color: _red),
    );
    expect(identical(_data(tester), data), isTrue, reason: 'the data is kept and changed');
    expect(data.revision, isNot(revision));
    expect(pixel(200, 150), _white);
    expect(pixel(200, 240), _red.toARGB32());

    // More values, and fewer.
    pixel = await renderPixels(
      tester,
      Sparkline(<double>[8, 8, 8], range: _ten, width: 4, color: _red),
    );
    expect(data.length, 3);
    expect(pixel(200, 60), _red.toARGB32());
    pixel = await renderPixels(
      tester,
      Sparkline(<double>[8, 8, double.nan], range: _ten, width: 4, color: _red),
    );
    final int withGap = data.revision;
    pixel = await renderPixels(
      tester,
      Sparkline(<double>[8, 8, double.nan], range: _ten, width: 4, color: _red),
    );
    expect(data.revision, withGap, reason: 'a missing value equals a missing value');
    expect(pixel(100, 60), _red.toARGB32());
    expect(pixel(300, 60), _white, reason: 'the gap');
  });

  testWidgets('a list that was changed in place is drawn again', (WidgetTester tester) async {
    final List<double> values = <double>[5, 5];
    Widget build() => Sparkline(values, range: _ten, width: 4, color: _red);
    int Function(int x, int y) pixel = await renderPixels(tester, build());
    expect(pixel(200, 150), _red.toARGB32());
    values[0] = 2;
    values[1] = 2;
    pixel = await renderPixels(tester, build());
    expect(pixel(200, 150), _white);
    expect(pixel(200, 240), _red.toARGB32());
  });

  testWidgets('dots on the last value, on the extremes, on all values or on none', (
    WidgetTester tester,
  ) async {
    Widget build(SparklinePoints points, [List<double> values = const <double>[0, 10, 5]]) =>
        host(Sparkline(values, range: _ten, points: points, pointRadius: 5));
    // 5 px of room on every side: the plot is 390 x 290.
    await tester.pumpWidget(build(SparklinePoints.all));
    expect(tester.getSize(find.byType(Chart)), const Size(390, 290));
    expect(_dots(tester), const <Offset>[Offset(0, 290), Offset(195, 0), Offset(390, 145)]);

    await tester.pumpWidget(build(SparklinePoints.last));
    expect(_dots(tester), const <Offset>[Offset(390, 145)]);

    await tester.pumpWidget(build(SparklinePoints.extremes));
    expect(_dots(tester), const <Offset>[Offset(0, 290), Offset(195, 0)]);

    await tester.pumpWidget(build(SparklinePoints.none));
    expect(_dots(tester), isEmpty);
    expect(find.byType(ScatterSeries), findsNothing);
    expect(tester.getSize(find.byType(Chart)), const Size(400, 300), reason: 'no room kept');

    // A missing value has no dot, and is not the last one.
    const List<double> gaps = <double>[double.nan, 4, 2, double.nan];
    await tester.pumpWidget(build(SparklinePoints.last, gaps));
    expect(_dots(tester), const <Offset>[Offset(260, 232)]);
    await tester.pumpWidget(build(SparklinePoints.all, gaps));
    expect(_dots(tester), const <Offset>[Offset(130, 174), Offset(260, 232)]);
    await tester.pumpWidget(build(SparklinePoints.extremes, gaps));
    expect(_dots(tester), const <Offset>[Offset(130, 174), Offset(260, 232)]);

    // Values that are all the same have one extreme.
    await tester.pumpWidget(build(SparklinePoints.extremes, const <double>[5, 5, 5]));
    expect(_dots(tester), const <Offset>[Offset(0, 145)]);
    await tester.pumpWidget(build(SparklinePoints.all, const <double>[]));
    expect(_dots(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a dot on the last value is whole, and has the colour of the line', (
    WidgetTester tester,
  ) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline(
        <double>[0, 10],
        range: _ten,
        width: 0,
        color: _red,
        points: SparklinePoints.last,
        pointRadius: 6,
      ),
    );
    // The dot is centred on (394, 6): the last value, 6 px inside the box.
    expect(pixel(394, 6), _red.toARGB32());
    expect(pixel(398, 6), _red.toARGB32(), reason: 'right of the edge of the plot');
    expect(pixel(394, 2), _red.toARGB32(), reason: 'above the edge of the plot');
    expect(pixel(380, 6), _white);
    expect(pixel(394, 20), _white);
  });

  testWidgets('the area below the line is filled, to the baseline when there is one', (
    WidgetTester tester,
  ) async {
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline(<double>[5, 5], range: _ten, width: 0, color: _red, fill: true),
    );
    // Red at an opacity of 12% on white.
    final int tint = pixel(200, 250);
    expect(tint, isNot(_white));
    expect(tint >> 16 & 0xFF, 0xFF);
    expect(tint >> 8 & 0xFF, inInclusiveRange(0xDE, 0xE2));
    expect(pixel(200, 160), tint);
    expect(pixel(200, 140), _white, reason: 'above the line');

    pixel = await renderPixels(
      tester,
      const Sparkline(<double>[5, 5], range: _ten, width: 0, color: _red, fillColor: _blue),
    );
    expect(pixel(200, 250), _blue.toARGB32(), reason: 'a fill colour fills, whatever fill says');
    expect(pixel(200, 140), _white);

    pixel = await renderPixels(
      tester,
      const Sparkline(<double>[5, 5], range: _ten, width: 0, baseline: 8, fillColor: _blue),
    );
    // Between the line at 150 px and the baseline at 60 px.
    expect(pixel(200, 100), _blue.toARGB32());
    expect(pixel(200, 250), _white);

    pixel = await renderPixels(
      tester,
      const Sparkline(<double>[5, 5], range: _ten, width: 0, color: _red),
    );
    expect(pixel(200, 250), _white, reason: 'no fill unless it is asked for');
  });

  testWidgets('bars grow from zero, and those below it can have a colour of their own', (
    WidgetTester tester,
  ) async {
    const ChartRangePolicy range = FixedRange(-10, 10);
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline.bars(<double>[5, -5], range: range, color: _red, negativeColor: _green),
    );
    // Zero is at 150 px. The first bar is on the left, up to 75 px; the
    // second on the right, down to 225 px.
    expect(pixel(90, 110), _red.toARGB32());
    expect(pixel(90, 60), _white);
    expect(pixel(90, 190), _white);
    expect(pixel(310, 190), _green.toARGB32());
    expect(pixel(310, 240), _white);
    expect(pixel(310, 110), _white);
    expect(pixel(200, 110), _white, reason: 'between the bars');
    expect(pixel(2, 110), _red.toARGB32(), reason: 'the first bar starts at the left edge');
    expect(pixel(397, 190), _green.toARGB32(), reason: 'the last bar ends at the right edge');

    pixel = await renderPixels(
      tester,
      const Sparkline.bars(<double>[5, -5], range: range, color: _red),
    );
    expect(pixel(310, 190), _red.toARGB32());

    // From a baseline of 5: a value of 8 grows up from 75 px, one of 0 down.
    pixel = await renderPixels(
      tester,
      const Sparkline.bars(
        <double>[8, 0],
        range: range,
        baseline: 5,
        color: _red,
        negativeColor: _green,
      ),
    );
    expect(pixel(90, 50), _red.toARGB32());
    expect(pixel(90, 100), _white);
    expect(pixel(310, 100), _green.toARGB32());
    expect(pixel(310, 160), _white);
  });

  testWidgets('the default range of bars reaches to zero', (WidgetTester tester) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline.bars(<double>[100, 110], color: _red),
    );
    // Without zero the first bar would be a sliver at the bottom.
    expect(pixel(90, 150), _red.toARGB32());
    expect(pixel(90, 298), _red.toARGB32(), reason: 'the bars stand on the bottom edge');
    expect(pixel(90, 20), _white);
  });

  testWidgets('a level line at the baseline, which the range makes room for', (
    WidgetTester tester,
  ) async {
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline(<double>[5, 5], range: _ten, width: 0, baseline: 2),
    );
    // A value of 2 is at 240 px.
    expect(pixel(200, 240), isNot(_white));
    expect(pixel(5, 240), isNot(_white));
    expect(pixel(395, 240), isNot(_white));
    expect(pixel(200, 238), _white);
    expect(pixel(200, 242), _white);

    // The values 5 and 6 alone would fill the height; with a baseline of
    // zero they are in its upper part, and the line is near the bottom.
    pixel = await renderPixels(
      tester,
      const Sparkline(<double>[5, 6], width: 4, color: _red, baseline: 0),
    );
    int rows(bool Function(int argb) test) {
      int count = 0;
      for (int y = 0; y < 300; y++) {
        if (test(pixel(200, y))) count++;
      }
      return count;
    }

    int lowest(bool Function(int argb) test) {
      for (int y = 299; y >= 0; y--) {
        if (test(pixel(200, y))) return y;
      }
      return -1;
    }

    expect(rows((int argb) => argb == _red.toARGB32()), greaterThan(0));
    expect(lowest((int argb) => argb == _red.toARGB32()), lessThan(100));
    // The range is -0.6 to 6.6, so zero is at 275 px.
    expect(pixel(200, 275), isNot(_white));
    expect(pixel(200, 275), isNot(_red.toARGB32()));

    // The line of bars is drawn only when it is given.
    pixel = await renderPixels(
      tester,
      const Sparkline.bars(<double>[5, 5], range: FixedRange(-10, 10), color: _red),
    );
    expect(pixel(200, 150), _white);
    pixel = await renderPixels(
      tester,
      const Sparkline.bars(<double>[5, 5], range: FixedRange(-10, 10), color: _red, baseline: 0),
    );
    expect(pixel(200, 150), isNot(_white));
  });

  testWidgets('no values, missing values and one value', (WidgetTester tester) async {
    bool blank(int Function(int x, int y) pixel) {
      for (int y = 0; y < 300; y += 3) {
        for (int x = 0; x < 400; x += 3) {
          if (pixel(x, y) != _white) return false;
        }
      }
      return true;
    }

    const List<double> none = <double>[];
    const List<double> missing = <double>[double.nan, double.nan, double.nan];
    for (final List<double> values in <List<double>>[none, missing]) {
      for (final SparklinePoints points in SparklinePoints.values) {
        final int Function(int x, int y) pixel = await renderPixels(
          tester,
          Sparkline(values, color: _red, fill: true, points: points),
        );
        expect(tester.takeException(), isNull);
        expect(blank(pixel), isTrue, reason: '$values with $points');
      }
      final int Function(int x, int y) pixel = await renderPixels(
        tester,
        Sparkline.bars(values, color: _red),
      );
      expect(tester.takeException(), isNull);
      expect(blank(pixel), isTrue);
    }

    // One value is a dot in the middle, as wide as the line.
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline(<double>[3], width: 8, color: _red),
    );
    expect(pixel(200, 150), _red.toARGB32());
    expect(pixel(190, 150), _white);
    expect(pixel(200, 160), _white);

    // Or one bar.
    pixel = await renderPixels(tester, const Sparkline.bars(<double>[3], color: _red));
    expect(pixel(200, 150), _red.toARGB32());
    expect(pixel(200, 10), _white);

    // An infinite value is left out like a missing one.
    pixel = await renderPixels(
      tester,
      const Sparkline(
        <double>[double.infinity, 5, 5],
        range: _ten,
        width: 4,
        color: _red,
        points: SparklinePoints.all,
        pointRadius: 0,
      ),
    );
    expect(tester.takeException(), isNull);
    expect(pixel(300, 150), _red.toARGB32());
  });

  testWidgets('no gesture recognizers, no listeners and no layers of its own', (
    WidgetTester tester,
  ) async {
    for (final Widget sparkline in const <Widget>[
      Sparkline(<double>[1, 3, 2], fill: true, points: SparklinePoints.all, baseline: 2),
      Sparkline.bars(<double>[1, -3, 2], baseline: 0),
    ]) {
      await tester.pumpWidget(host(sparkline));
      expect(find.byType(RawGestureDetector), findsNothing);
      expect(find.byType(Listener), findsNothing);
      expect(find.byType(MouseRegion), findsNothing);
      expect(find.byType(ChartPanZoom), findsNothing);
      expect(find.byType(ChartCrosshair), findsNothing);
      final List<RenderObject> layers = tester.renderObjectList(find.byType(ChartPaint)).toList();
      expect(layers, isNotEmpty);
      for (final RenderObject layer in layers) {
        expect(layer.isRepaintBoundary, isFalse);
      }
      // Nothing is waiting for a frame either: no ticker runs.
      expect(tester.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('a description for assistive technologies', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(const Sparkline(<double>[1, 3, 2], semanticLabel: 'Visits, last 7 days')),
    );
    expect(find.bySemanticsLabel('Visits, last 7 days'), findsOneWidget);
    await tester.pumpWidget(
      host(const Sparkline.bars(<double>[1, 3, 2], semanticLabel: 'Wins and losses')),
    );
    expect(find.bySemanticsLabel('Wins and losses'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('without a colour it takes the first colour of the theme', (
    WidgetTester tester,
  ) async {
    final ChartThemeData theme = ChartThemeData.fallback().copyWith(
      palette: const <Color>[_green, _blue],
    );
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      ChartTheme(
        data: theme,
        child: const Sparkline(
          <double>[0, 10],
          range: _ten,
          width: 4,
          points: SparklinePoints.last,
          pointRadius: 10,
        ),
      ),
    );
    // 10 px of room: the line runs from (10, 290) to (390, 10).
    expect(pixel(200, 150), _green.toARGB32());
    expect(pixel(396, 10), _green.toARGB32(), reason: 'the dot too, not the second colour');

    pixel = await renderPixels(
      tester,
      ChartTheme(
        data: theme,
        child: const Sparkline.bars(<double>[5, 5], range: _ten),
      ),
    );
    expect(pixel(90, 200), _green.toARGB32());

    // And the default palette without a theme.
    pixel = await renderPixels(tester, const Sparkline(<double>[0, 10], range: _ten, width: 4));
    expect(pixel(200, 150), ChartThemeData.defaultPalette.first.toARGB32());
  });

  testWidgets('a curve and a width of the line', (WidgetTester tester) async {
    // A step holds the value until the next one: level at 0, then up.
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      const Sparkline(<double>[2, 8], range: _ten, width: 6, color: _red, curve: LineCurve.step),
    );
    expect(pixel(200, 240), _red.toARGB32(), reason: 'level at the first value');
    expect(pixel(200, 150), _white, reason: 'not on the straight line');
    final LineSeries line = tester.widget(find.byType(LineSeries));
    expect(line.width, 6);
    expect(line.curve, LineCurve.step);
    expect(line.isolate, isFalse);
  });
}
