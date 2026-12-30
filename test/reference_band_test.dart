import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// 400 x 300, or 4 pixels per x unit and 3 pixels per y unit.
const ChartScale _fixed = LinearScale(range: FixedRange(0, 100));
const Color _blue = Color(0xFF3355FF);
const Color _red = Color(0xFFDD2233);
const int _white = 0xFFFFFFFF;

void main() {
  testWidgets('a horizontal band shades only its interval and strokes its two limits', (
    WidgetTester tester,
  ) async {
    final pixel = await renderPixels(
      tester,
      const Chart(
        x: _fixed,
        y: _fixed,
        children: [ChartReferenceBand.y(20, 60, color: _blue, borderColor: _red, borderWidth: 4)],
      ),
    );
    for (final int x in [0, 200, 399]) {
      expect(pixel(x, 117), _white);
      expect(pixel(x, 119), _red.toARGB32());
      expect(pixel(x, 122), _blue.toARGB32());
      expect(pixel(x, 237), _blue.toARGB32());
      expect(pixel(x, 241), _red.toARGB32());
      expect(pixel(x, 242), _white);
    }
  });

  testWidgets('reversed x scale, unordered ends and dashes that follow y on pan', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final pixel = await renderPixels(
      tester,
      Chart(
        controller: c,
        y: _fixed,
        xScales: const {'top': LinearScale(range: FixedRange(0, 10), reversed: true)},
        children: const [
          ChartReferenceBand.x(
            4,
            1,
            scale: 'top',
            color: _blue,
            borderColor: _red,
            borderWidth: 2,
            dash: [6, 6],
          ),
        ],
      ),
    );
    expect(pixel(220, 100), _white);
    expect(pixel(300, 100), _blue.toARGB32());
    expect(pixel(380, 100), _white);
    expect(pixel(240, 2), _red.toARGB32());
    expect(pixel(359, 2), _red.toARGB32());
    expect(pixel(240, 8), _blue.toARGB32());
    c.y.jumpTo(2, 102);
    await tester.pump();
    final after = await capturePixels(tester);
    expect(after(240, 2), _blue.toARGB32());
    expect(after(240, 8), _red.toARGB32());
  });

  testWidgets('zoom clips the fill without drawing new borders at the plot edges', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final pixel = await renderPixels(
      tester,
      Chart(
        controller: c,
        x: _fixed,
        y: _fixed,
        children: const [
          ChartReferenceBand.x(-10, 60, color: _blue, borderColor: _red, borderWidth: 4),
        ],
      ),
    );
    expect(pixel(0, 10), _blue.toARGB32());
    expect(pixel(240, 10), _red.toARGB32());
    expect(pixel(399, 10), _white);
    c.x.jumpTo(10, 11);
    await tester.pump();
    final zoom = await capturePixels(tester);
    expect(zoom(0, 10), _blue.toARGB32());
    expect(zoom(399, 10), _blue.toARGB32());
    c.x.jumpTo(70, 90);
    await tester.pump();
    final outside = await capturePixels(tester);
    expect(outside(0, 10), _white);
    expect(outside(399, 10), _white);
  });

  testWidgets('a widget label follows the visible part without rebuilding', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final Counter builds = Counter();
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          x: _fixed,
          y: _fixed,
          children: [
            ChartReferenceBand.x(
              25,
              75,
              label: CountingBox(builds: builds, layouts: Counter()),
            ),
          ],
        ),
      ),
    );
    final Finder label = find.byType(CountingBox);
    expect(tester.getRect(label), const Rect.fromLTWH(197, 4, 6, 6));
    c.x.jumpTo(50, 150);
    await tester.pump();
    expect(tester.getRect(label), const Rect.fromLTWH(47, 4, 6, 6));
    c.x.jumpTo(40, 50);
    await tester.pump();
    expect(tester.getRect(label), const Rect.fromLTWH(197, 4, 6, 6));
    expect(builds.value, 1);
  });

  testWidgets('labels use the theme, alignment and padding, then hide with the band', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          x: _fixed,
          y: _fixed,
          children: const [
            ChartReferenceBand.y(20, 40, label: Text('OK')),
            ChartReferenceBand.y(
              40,
              80,
              label: Text('high'),
              labelAlignment: Alignment.bottomLeft,
              labelPadding: EdgeInsets.all(9),
            ),
          ],
        ),
      ),
    );
    expect(tester.getRect(find.text('OK')).centerRight, const Offset(396, 210));
    expect(tester.getRect(find.text('high')).bottomLeft, const Offset(9, 171));
    expect(DefaultTextStyle.of(tester.element(find.text('OK'))).style.fontSize, 11);
    expect(find.text('OK').hitTestable(), findsOneWidget);
    c.y.jumpTo(40, 100);
    await tester.pump();
    expect(find.text('OK').hitTestable(), findsNothing);
    expect(find.text('high').hitTestable(), findsOneWidget);
  });

  testWidgets('only the named scale fits the band, including when its endpoints change', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final ChartData data = ChartData.fromValues([10, 20, 15]);
    addTearDown(data.dispose);
    Widget build(double to, {bool include = false}) => host(
      Chart(
        controller: c,
        yScales: const {'right': LinearScale()},
        children: [
          LineSeries(id: 'a', data: data),
          ChartReferenceBand.y(-10, to, scale: 'right', includeInRange: include),
          LineSeries(id: 'b', data: data, yScale: 'right'),
        ],
      ),
    );
    await tester.pumpWidget(build(50));
    expect(c.scale('right').range.max, lessThan(30));
    await tester.pumpWidget(build(50, include: true));
    await tester.pump();
    expect(c.scale('right').range.min, lessThanOrEqualTo(-10));
    expect(c.scale('right').range.max, greaterThanOrEqualTo(50));
    await tester.pumpWidget(build(90, include: true));
    await tester.pump();
    expect(c.scale('right').range.max, greaterThanOrEqualTo(90));
    expect(c.y.range.max, lessThan(30));
    expect(c.x.range.max, lessThan(4));
    expect(c.series.map((s) => s.id), ['a', 'b']);
    expect(c.series.last.color, ChartThemeData.defaultPalette[1]);
    expect(c.hitsAt(1), hasLength(2));
  });

  testWidgets('a scale change alone repaints the band, as do edits to fill and stroke', (
    WidgetTester tester,
  ) async {
    Widget chart(Object scale, Color color, double width) => Chart(
      x: _fixed,
      y: _fixed,
      yScales: const {'right': LinearScale(range: FixedRange(0, 50))},
      children: [
        ChartReferenceBand.y(
          10,
          20,
          color: color,
          scale: scale,
          borderColor: _red,
          borderWidth: width,
        ),
      ],
    );
    final left = await renderPixels(tester, chart(kChartY, _blue, 2));
    expect(left(50, 260), _blue.toARGB32());
    final right = await renderPixels(tester, chart('right', _blue, 2));
    expect(right(50, 260), _white);
    expect(right(50, 240), _red.toARGB32());
    final plain = await renderPixels(tester, chart('right', _blue, 0));
    expect(plain(50, 240), _white);
    final changed = await renderPixels(tester, chart('right', _red, 0));
    expect(changed(50, 220), _red.toARGB32());
  });

  testWidgets('a log axis places positive edges and ignores an invalid or empty interval', (
    WidgetTester tester,
  ) async {
    final pixel = await renderPixels(
      tester,
      const Chart(
        x: _fixed,
        y: LogScale(range: FixedRange(1, 1000)),
        children: [
          ChartReferenceBand.y(10, 100, color: _blue),
          ChartReferenceBand.y(0, 90, color: _red, borderColor: _red, label: Text('zero')),
          ChartReferenceBand.y(4, double.nan, color: _red, label: Text('gap')),
          ChartReferenceBand.y(2, 2, color: _red, label: Text('empty')),
          ChartReferenceBand.x(double.infinity, 70, color: _red, label: Text('infinite')),
        ],
      ),
    );
    expect(pixel(100, 99), _white);
    expect(pixel(100, 100), _blue.toARGB32());
    expect(pixel(100, 199), _blue.toARGB32());
    expect(pixel(100, 200), _white);
    expect(find.byType(Text).hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
