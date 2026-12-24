import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

const Color _red = Color(0xFFFF0000);

// Counts how often it is painted.
class _CountingPainter extends ChartPainter {
  const _CountingPainter(this.paints);

  final Counter paints;

  @override
  void paint(ChartPaintContext context) => paints.value++;

  @override
  bool shouldRepaint(_CountingPainter oldDelegate) => false;
}

/// Data that changes while the scales stand still: a live value on a fixed
/// range, or one that is not the highest or the lowest.
void main() {
  const ChartScale fixed = LinearScale(range: FixedRange(0, 10));

  testWidgets('a layout builder looks again when the data changes', (WidgetTester tester) async {
    final ChartData data = ChartData.fromXY(<double>[1, 2, 3], <double>[4, 5, 6]);
    final ChartData other = ChartData.fromXY(<double>[1, 2, 3], <double>[1, 1, 1]);
    int builds = 0;
    await tester.pumpWidget(
      host(
        Chart(
          x: fixed,
          y: fixed,
          children: <Widget>[
            LineSeries(data: data),
            LineSeries(data: other),
            // A widget per row in view, as the photo pins of the gallery.
            ChartLayoutBuilder<(int, int)>(
              selector: (ChartView view) => data.indexRange(view.x.min, view.x.max, overscan: 0),
              builder: (BuildContext context, (int, int) rows) {
                builds++;
                return Text('${rows.$2 - rows.$1} rows');
              },
            ),
          ],
        ),
      ),
    );
    expect(find.text('3 rows'), findsOneWidget);
    expect(builds, 1);

    data.add(4, 7);
    await tester.pump();
    expect(find.text('4 rows'), findsOneWidget, reason: 'in the same frame');
    expect(builds, 2);

    // Changes that select the same rows build nothing.
    data.setValue(0, 9);
    other.add(4, 1);
    await tester.pump();
    expect(builds, 2);
  });

  testWidgets('a resolved position follows the data, without a rebuild', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final ChartData data = ChartData.fromXY(<double>[1, 2, 3], <double>[4, 5, 6]);
    final Counter builds = Counter();
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          x: fixed,
          y: fixed,
          children: <Widget>[
            LineSeries(data: data),
            ChartPositioned.resolve(
              position: (ChartView view) =>
                  view.toPixel(data.x(data.length - 1), data.y(data.length - 1)),
              child: CountingBox(key: const Key('marker'), builds: builds, layouts: Counter()),
            ),
          ],
        ),
      ),
    );
    expect(markerCenter(tester), c.view!.toPixel(3, 6));
    data.setValue(2, 1);
    await tester.pump();
    expect(markerCenter(tester), c.view!.toPixel(3, 1));
    data.add(8, 2);
    await tester.pump();
    expect(markerCenter(tester), c.view!.toPixel(8, 2));
    expect(builds.value, 1);
  });

  testWidgets('the dot of a crosshair stays on the line', (WidgetTester tester) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final ChartData data = ChartData.fromXY(<double>[0, 5, 10], <double>[5, 5, 5]);
    await renderPixels(
      tester,
      Chart(
        controller: c,
        x: fixed,
        y: fixed,
        children: <Widget>[
          LineSeries(data: data, color: _red),
          const ChartCrosshair(vertical: false, pointRadius: 6),
        ],
      ),
    );
    c.focus.value = const ChartFocus(x: 5);
    await tester.pump();
    Offset at = c.view!.toPixel(5, 5);
    int Function(int, int) pixel = await capturePixels(tester);
    // Beside the line, inside the dot.
    expect(pixel(at.dx.round(), at.dy.round() - 4), _red.toARGB32());

    data.setValue(1, 8);
    await tester.pump();
    final Offset old = at;
    at = c.view!.toPixel(5, 8);
    expect(at, isNot(old));
    pixel = await capturePixels(tester);
    expect(pixel(at.dx.round(), at.dy.round() - 4), _red.toARGB32());
    expect(pixel(old.dx.round(), old.dy.round() - 4), 0xFFFFFFFF);
  });

  testWidgets('a change of one series paints no other layer', (WidgetTester tester) async {
    final ChartData data = ChartData.fromXY(<double>[1, 2, 3], <double>[4, 5, 6]);
    final Counter paints = Counter();
    await tester.pumpWidget(
      host(
        Chart(
          x: fixed,
          y: fixed,
          children: <Widget>[
            LineSeries(data: data),
            ChartPaint(painter: _CountingPainter(paints)),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    expect(paints.value, 1);
    for (int i = 0; i < 10; i++) {
      data.setValue(1, 5 + i / 10);
      await tester.pump();
    }
    expect(paints.value, 1);
    // A change of the view still paints it.
    data.addAll(<double>[4, 5], <double>[1, 2]);
    await tester.pump();
    expect(paints.value, 1);
  });

  testWidgets('a tooltip is built again only for a change of what it shows', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final ChartData data = ChartData.fromXY(<double>[1, 2, 3], <double>[4, 5, 6]);
    final List<double> built = <double>[];
    await tester.pumpWidget(
      host(
        Chart(
          controller: c,
          x: fixed,
          y: fixed,
          children: <Widget>[
            LineSeries(data: data),
            ChartTooltip(
              builder: (BuildContext context, List<ChartHit> hits) {
                built.add(hits.single.value);
                return const SizedBox(key: Key('marker'), width: 10, height: 10);
              },
            ),
          ],
        ),
      ),
    );
    c.focus.value = const ChartFocus(x: 2);
    await tester.pump();
    expect(built, <double>[5]);
    final Offset before = markerCenter(tester);
    data.setValue(0, 9); // another row
    await tester.pump();
    expect(built, <double>[5]);
    data.setValue(1, 7);
    await tester.pump();
    expect(built, <double>[5, 7]);
    // It moved with the point, two of ten units of 300 pixels up.
    expect(markerCenter(tester) - before, const Offset(0, -60));
  });
}
