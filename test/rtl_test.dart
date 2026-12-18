import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// The charts whose pictures are compared: no text in them, which is not
// mirrored, and nothing placed by an `Alignment`.
Map<String, Widget Function(TextDirection direction)> _charts() {
  final ChartData wave = ChartData.generate(
    40,
    (int i) => (i.toDouble(), 4 + 3 * math.sin(i / 4) + (i % 7) / 3),
  );
  final ChartData dense = ChartData.generate(
    20000,
    (int i) => (i.toDouble(), math.sin(i / 900) * 5 + math.sin(i / 37)),
  );
  final ChartData lows = ChartData.fromRows(<List<double>>[
    for (int i = 0; i < 8; i++) <double>[2.0 + i % 3, 6.0 + (i * 5) % 4],
  ]);
  final ChartData candles = ChartData.fromRows(<List<double>>[
    for (int i = 0; i < 24; i++)
      <double>[10.0 + i % 5, 13.0 + i % 5, 8.0 + i % 4, i.isEven ? 12.0 + i % 3 : 9.0 + i % 3],
  ]);
  final ChartData cells = ChartData.fromRows(<List<double>>[
    for (int i = 0; i < 9; i++) <double>[for (int j = 0; j < 5; j++) ((i * 3 + j * 7) % 11) / 1.0],
  ]);
  final ChartData spans = ChartData.fromRows(<List<double>>[
    <double>[2, 6],
    <double>[5, 9],
    <double>[1, 3],
    <double>[7, 11],
  ]);
  return <String, Widget Function(TextDirection)>{
    'a line with a filled area and a grid': (TextDirection d) => Chart(
      textDirection: d,
      children: <Widget>[
        const ChartGrid(),
        LineSeries(data: wave, fillColor: const Color(0x334E79A7), curve: LineCurve.smooth),
      ],
    ),
    'a line of 20,000 points, which is drawn by pixel columns': (TextDirection d) => Chart(
      textDirection: d,
      children: <Widget>[LineSeries(data: dense, width: 1)],
    ),
    'bars with rounded ends, and floating bars': (TextDirection d) => Chart(
      textDirection: d,
      x: const ChartScale.band(),
      children: <Widget>[
        BarSeries(data: wave, cornerRadius: 3),
        BarSeries(data: lows, column: 1, baseColumn: 0, widthFactor: 0.3),
      ],
    ),
    'bars that lie down, from a base to a value': (TextDirection d) => Chart(
      textDirection: d,
      y: const ChartScale.band(),
      children: <Widget>[
        BarSeries(data: spans, column: 1, baseColumn: 0, direction: Axis.horizontal),
      ],
    ),
    'dots with a size of their own': (TextDirection d) => Chart(
      textDirection: d,
      x: const LinearScale(range: FitDataRange(padding: 0.1)),
      y: const LinearScale(range: FitDataRange(padding: 0.2)),
      children: <Widget>[ScatterSeries(data: lows, sizeColumn: 0)],
    ),
    'candles': (TextDirection d) => Chart(
      textDirection: d,
      x: const ChartScale.band(),
      y: const LinearScale(range: FitDataRange(padding: 0.1)),
      children: <Widget>[CandlestickSeries(data: candles)],
    ),
    'a heatmap': (TextDirection d) => Chart(
      textDirection: d,
      x: const ChartScale.band(),
      y: const ChartScale.band(),
      children: <Widget>[HeatmapSeries(data: cells, gap: 2)],
    ),
    'a reversed scale and a reference line': (TextDirection d) => Chart(
      textDirection: d,
      x: const LinearScale(reversed: true),
      children: <Widget>[
        LineSeries(data: wave),
        const ChartReferenceLine.x(12, color: Color(0xFFE15759), width: 2),
      ],
    ),
  };
}

void main() {
  group('A right-to-left chart is the mirror image of the left-to-right one:', () {
    _charts().forEach((String name, Widget Function(TextDirection) build) {
      testWidgets(name, (WidgetTester tester) async {
        final int Function(int, int) ltr = await renderPixels(tester, build(TextDirection.ltr));
        final List<int> expected = <int>[
          for (int y = 0; y < 300; y++)
            for (int x = 0; x < 400; x++) ltr(x, y),
        ];
        final int Function(int, int) rtl = await renderPixels(tester, build(TextDirection.rtl));
        int drawn = 0;
        int different = 0;
        for (int y = 0; y < 300; y++) {
          for (int x = 0; x < 400; x++) {
            final int a = expected[y * 400 + x];
            final int b = rtl(399 - x, y);
            if (a != 0xFFFFFFFF) drawn++;
            // An antialiased edge may round another way.
            bool far = false;
            for (int shift = 0; shift < 24; shift += 8) {
              if (((a >> shift) & 0xFF) - ((b >> shift) & 0xFF) case final int d
                  when d.abs() > 24) {
                far = true;
              }
            }
            if (far) different++;
          }
        }
        expect(drawn, greaterThan(250), reason: 'the chart draws something');
        expect(different, lessThan(drawn * 0.01), reason: '$different of $drawn pixels differ');
      });
    });
  });

  testWidgets('the direction comes from the Directionality, and textDirection overrides it', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final ChartData data = ChartData.fromValues(<double>[1, 2, 3, 4]);
    Widget chart({TextDirection? own}) => Chart(
      controller: controller,
      textDirection: own,
      children: <Widget>[LineSeries(data: data)],
    );
    Widget under(TextDirection ambient, Widget child) => Directionality(
      textDirection: ambient,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 400, height: 300, child: child),
      ),
    );

    await tester.pumpWidget(under(TextDirection.ltr, chart()));
    expect(controller.view!.x.toPixel(0), 0);
    expect(controller.view!.x.mirrored, isFalse);

    await tester.pumpWidget(under(TextDirection.rtl, chart()));
    expect(controller.view!.x.toPixel(0), 400);
    expect(controller.view!.x.toPixel(3), 0);
    expect(controller.view!.x.mirrored, isTrue);
    expect(controller.view!.y.mirrored, isFalse, reason: 'up stays up');

    await tester.pumpWidget(under(TextDirection.rtl, chart(own: TextDirection.ltr)));
    expect(controller.view!.x.toPixel(0), 0);

    await tester.pumpWidget(under(TextDirection.ltr, chart(own: TextDirection.rtl)));
    expect(controller.view!.x.toPixel(0), 400);
  });

  testWidgets('left and right change sides, each list read backwards', (WidgetTester tester) async {
    final ChartData data = ChartData.fromValues(<double>[1, 2, 3, 4]);
    Widget chart(TextDirection direction) => host(
      Chart(
        textDirection: direction,
        left: const <Widget>[
          SizedBox(key: Key('outer'), width: 10),
          SizedBox(key: Key('inner'), width: 30),
        ],
        right: const <Widget>[SizedBox(key: Key('right'), width: 50)],
        bottom: const <Widget>[SizedBox(key: Key('bottom'), height: 20)],
        children: <Widget>[
          LineSeries(data: data),
          const SizedBox.expand(key: Key('plot')),
        ],
      ),
    );
    await tester.pumpWidget(chart(TextDirection.ltr));
    expect(tester.getRect(find.byKey(const Key('outer'))).left, 0);
    expect(tester.getRect(find.byKey(const Key('inner'))).left, 10);
    expect(tester.getRect(find.byKey(const Key('plot'))), const Rect.fromLTRB(40, 0, 350, 280));
    expect(tester.getRect(find.byKey(const Key('right'))).left, 350);

    await tester.pumpWidget(chart(TextDirection.rtl));
    expect(tester.getRect(find.byKey(const Key('right'))).left, 0);
    expect(tester.getRect(find.byKey(const Key('plot'))), const Rect.fromLTRB(50, 0, 360, 280));
    expect(tester.getRect(find.byKey(const Key('inner'))).left, 360);
    expect(tester.getRect(find.byKey(const Key('outer'))).left, 390);
    expect(tester.getRect(find.byKey(const Key('bottom'))).left, 50, reason: 'under the plot');
  });

  testWidgets('an axis in left is drawn on the right, with its labels mirrored', (
    WidgetTester tester,
  ) async {
    final ChartData data = ChartData.fromValues(<double>[0, 10, 20, 30, 40]);
    Widget chart(TextDirection direction) => host(
      Chart(
        textDirection: direction,
        left: const <Widget>[ChartAxis()],
        bottom: const <Widget>[ChartAxis()],
        children: <Widget>[LineSeries(data: data)],
      ),
    );
    await tester.pumpWidget(chart(TextDirection.ltr));
    final Map<String, Offset> ltr = <String, Offset>{
      for (final Element e in find.byType(Text).evaluate())
        (e.widget as Text).data!: tester.getCenter(find.byWidget(e.widget)),
    };
    // Ticks of the two axes share texts such as "0"; tell them apart by place.
    final List<Offset> ltrAll = <Offset>[
      for (final Element e in find.byType(Text).evaluate())
        tester.getCenter(find.byWidget(e.widget)),
    ];
    expect(ltr, isNotEmpty);

    await tester.pumpWidget(chart(TextDirection.rtl));
    final List<Offset> rtlAll = <Offset>[
      for (final Element e in find.byType(Text).evaluate())
        tester.getCenter(find.byWidget(e.widget)),
    ];
    expect(rtlAll.length, ltrAll.length, reason: 'as many labels in both directions');
    for (final Offset at in ltrAll) {
      expect(
        rtlAll.any((Offset o) => (o.dx - (400 - at.dx)).abs() < 0.6 && (o.dy - at.dy).abs() < 0.6),
        isTrue,
        reason: 'the label at $at has a mirror image among $rtlAll',
      );
    }
  });

  testWidgets('a drag and a zoom follow the pointer in a mirrored chart', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final ChartData data = ChartData.generate(100, (int i) => (i.toDouble(), i % 9 / 1.0));
    await tester.pumpWidget(
      host(
        Chart(
          controller: controller,
          textDirection: TextDirection.rtl,
          x: const LinearScale(range: FixedRange(20, 60)),
          children: <Widget>[
            LineSeries(data: data),
            const ChartPanZoom(),
          ],
        ),
      ),
    );
    final double grabbed = controller.view!.x.toValue(300);
    expect(grabbed, closeTo(30, 1e-9), reason: 'low values are on the right');
    final TestGesture gesture = await tester.startGesture(const Offset(300, 150));
    // The first move is taken by the drag slop; from then on the value under
    // the finger moves with it.
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump();
    final double held = controller.view!.x.toValue(270);
    await gesture.moveBy(const Offset(-50, 0));
    await tester.pump();
    expect(controller.view!.x.toValue(220), closeTo(held, 1e-6));
    expect(controller.x.min, lessThan(20), reason: 'a drag to the left shows lower values');
    await gesture.up();
    await tester.pumpAndSettle();

    controller.x.jumpTo(20, 60);
    await tester.pump();
    final double under = controller.view!.x.toValue(100);
    final TestPointer wheel = TestPointer(1, PointerDeviceKind.mouse);
    wheel.hover(const Offset(100, 150));
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, -80)));
    await tester.pumpAndSettle();
    expect(controller.x.max - controller.x.min, lessThan(40), reason: 'zoomed in');
    expect(controller.view!.x.toValue(100), closeTo(under, 0.5), reason: 'around the pointer');
  });

  testWidgets('the point under the pointer is the mirrored one', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final ChartData data = ChartData.fromValues(<double>[5, 1, 4, 2, 3]);
    await tester.pumpWidget(
      host(
        Chart(
          controller: controller,
          textDirection: TextDirection.rtl,
          x: const ChartScale.band(),
          children: <Widget>[
            BarSeries(data: data),
            const ChartCrosshair(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    // Five bands of 80 px: the first is the rightmost.
    expect(controller.hitTest(const Offset(360, 150)).single.index, 0);
    expect(controller.hitTest(const Offset(40, 150)).single.index, 4);
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(350, 100));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget, reason: 'the tooltip of the first bar');
  });

  testWidgets('the dot of the tooltip is at the start of its row, before the name', (
    WidgetTester tester,
  ) async {
    final ChartData data = ChartData.fromValues(<double>[5, 1, 4, 2, 3]);
    await tester.pumpWidget(
      host(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Chart(
            x: const ChartScale.band(),
            children: <Widget>[
              BarSeries(data: data, label: 'Sales'),
              const ChartCrosshair(),
              const ChartTooltip(),
            ],
          ),
        ),
      ),
    );
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(350, 100));
    await tester.pumpAndSettle();
    final Rect name = tester.getRect(find.text('Sales: '));
    final Rect dot = tester.getRect(
      find.descendant(
        of: find.byType(ChartTooltip),
        matching: find.byWidgetPredicate((Widget w) => w is SizedBox && w.width == 8),
      ),
    );
    expect(dot.left - name.right, 6, reason: 'right of the name, with the gap between them');
  });

  testWidgets('in a JsonChart too, the dot of the tooltip is before the name', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: JsonChart(<String, Object?>{
            'categories': <String>['A', 'B', 'C', 'D', 'E'],
            'series': <Object?>[
              <String, Object?>{
                'type': 'bar',
                'name': 'Sales',
                'data': <double>[5, 1, 4, 2, 3],
              },
            ],
            'animate': false,
          }),
        ),
      ),
    );
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(200, 150));
    await tester.pumpAndSettle();
    final Rect name = tester.getRect(find.text('Sales: '));
    final Rect dot = tester.getRect(
      find.byWidgetPredicate((Widget w) => w is SizedBox && w.width == 8 && w.height == 8),
    );
    expect(dot.left - name.right, 6, reason: 'right of the name, with the gap between them');
  });

  testWidgets('a widget placed by a data value follows; one placed by pixels stays', (
    WidgetTester tester,
  ) async {
    final ChartData data = ChartData.fromValues(<double>[1, 2, 3, 4, 5]);
    Widget chart(TextDirection direction) => host(
      Chart(
        textDirection: direction,
        children: <Widget>[
          LineSeries(data: data),
          const ChartPositioned(
            x: ChartAnchor.value(1),
            y: ChartAnchor.value(2),
            child: SizedBox.square(key: Key('marker'), dimension: 8),
          ),
          const ChartPositioned(
            x: ChartAnchor.pixels(14),
            y: ChartAnchor.pixels(14),
            child: SizedBox.square(key: Key('fixed'), dimension: 8),
          ),
        ],
      ),
    );
    await tester.pumpWidget(chart(TextDirection.ltr));
    expect(markerCenter(tester).dx, closeTo(100, 1e-6));
    await tester.pumpWidget(chart(TextDirection.rtl));
    expect(markerCenter(tester).dx, closeTo(300, 1e-6));
    expect(tester.getTopLeft(find.byKey(const Key('fixed'))), const Offset(10, 10));
  });

  testWidgets('a polar chart keeps its circle and changes the sides of its docks', (
    WidgetTester tester,
  ) async {
    final ChartData data = ChartData.fromValues(<double>[5, 3, 2]);
    Widget chart(TextDirection direction) => PolarChart(
      textDirection: direction,
      left: const <Widget>[SizedBox(width: 100)],
      children: <Widget>[PieSeries(data: data)],
    );
    final int Function(int, int) ltr = await renderPixels(tester, chart(TextDirection.ltr));
    final List<int> expected = <int>[
      for (int y = 0; y < 300; y++)
        for (int x = 100; x < 400; x++) ltr(x, y),
    ];
    final int Function(int, int) rtl = await renderPixels(tester, chart(TextDirection.rtl));
    int different = 0;
    for (int y = 0; y < 300; y++) {
      for (int x = 0; x < 300; x++) {
        // The plot is on the left now, and its picture is the same one.
        if (rtl(x, y) != expected[y * 300 + x]) different++;
      }
    }
    // An arc is not antialiased the same to the last pixel 100 px further left.
    expect(different, lessThan(20));
    expect(rtl(350, 150), 0xFFFFFFFF, reason: 'the dock is on the right');
  });

  testWidgets('a legend reads from the right under a right-to-left Directionality', (
    WidgetTester tester,
  ) async {
    final ChartData data = ChartData.fromValues(<double>[1, 2, 3]);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 300,
            child: Chart(
              top: const <Widget>[ChartLegend()],
              children: <Widget>[
                LineSeries(data: data, label: 'First'),
                LineSeries(data: data, label: 'Second'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Rect first = tester.getRect(find.text('First'));
    final Rect second = tester.getRect(find.text('Second'));
    expect(first.right, greaterThan(second.right), reason: 'the first entry is the rightmost');
    expect(first.right, greaterThan(300), reason: 'the legend starts at the right edge');
  });
}
