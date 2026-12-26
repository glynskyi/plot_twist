import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

/// Taps on a chart. Without a word about taps, a crosshair takes the ones that
/// nothing else wants.
void main() {
  // Eleven points, 40 px apart.
  final ChartData data = ChartData.fromValues(<double>[for (int i = 0; i <= 10; i++) i * 10.0]);
  late ChartController c;

  setUp(() => c = ChartController());
  tearDown(() => c.dispose());

  Widget chart({
    List<Widget> behaviors = const <Widget>[ChartCrosshair()],
    Widget? series,
    ChartTooltip tooltip = const ChartTooltip(),
    ChartScale x = const LinearScale(range: FixedRange(0, 10)),
  }) => Chart(
    controller: c,
    x: x,
    y: const LinearScale(range: FixedRange(0, 100)),
    children: <Widget>[
      series ?? LineSeries(data: data),
      ...behaviors,
      tooltip,
    ],
  );

  Future<void> tap(WidgetTester tester, Offset at, {PointerDeviceKind? kind}) async {
    await tester.tapAt(at, kind: kind ?? PointerDeviceKind.touch);
    await tester.pump();
  }

  Future<void> wait(WidgetTester tester) => tester.pump(const Duration(milliseconds: 400));

  Finder tooltipText(String text) =>
      find.descendant(of: find.byType(ChartTooltip), matching: find.text(text));

  testWidgets('of a finger or a stylus shows the value until the next one', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(chart()));
    for (final PointerDeviceKind kind in <PointerDeviceKind>[
      PointerDeviceKind.touch,
      PointerDeviceKind.stylus,
    ]) {
      await tap(tester, const Offset(122, 150), kind: kind);
      expect(c.focus.value?.x, 3);
      expect(tooltipText('30'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(tooltipText('30'), findsOneWidget);
      await tap(tester, const Offset(245, 10), kind: kind);
      expect(tooltipText('60'), findsOneWidget);
      // The same data again.
      await tap(tester, const Offset(238, 250), kind: kind);
      expect(c.focus.value, isNull);
      expect(tooltipText('60'), findsNothing);
    }
  });

  testWidgets('of a mouse leaves the hover as it is', (WidgetTester tester) async {
    await tester.pumpWidget(host(chart()));
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(120, 150));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(121, 150));
    await tester.pump();
    expect(c.focus.value?.x, 3);
    await mouse.down(const Offset(121, 150));
    await mouse.up();
    await mouse.moveTo(const Offset(200, 150));
    await tester.pump();
    expect(c.focus.value?.x, 5);
    await mouse.moveTo(const Offset(500, 400));
    await tester.pump();
    expect(c.focus.value, isNull);
  });

  testWidgets('of a finger gives way to a mouse that moves', (WidgetTester tester) async {
    await tester.pumpWidget(host(chart()));
    await tap(tester, const Offset(120, 150));
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(280, 150));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(281, 150));
    await tester.pump();
    expect(c.focus.value?.x, 7);
    await mouse.moveTo(const Offset(500, 400));
    await tester.pump();
    expect(c.focus.value, isNull);
  });

  testWidgets('does nothing with tap: false', (WidgetTester tester) async {
    await tester.pumpWidget(host(chart(behaviors: const <Widget>[ChartCrosshair(tap: false)])));
    await tap(tester, const Offset(120, 150));
    expect(c.focus.value, isNull);
    expect(const ChartCrosshair(tap: false).tap, isFalse);
    expect(const ChartCrosshair().tap, isFalse);
    expect(const ChartCrosshair.point(tap: true).tap, isTrue);
  });

  group('that something else wants', () {
    testWidgets('goes to a widget around the chart, unless the crosshair takes every tap', (
      WidgetTester tester,
    ) async {
      for (final bool panZoom in <bool>[false, true]) {
        for (final bool every in <bool>[false, true]) {
          int opened = 0;
          c.focus.value = null;
          await tester.pumpWidget(
            host(
              GestureDetector(
                key: UniqueKey(),
                onTap: () => opened++,
                child: chart(
                  behaviors: <Widget>[
                    if (every) const ChartCrosshair(tap: true) else const ChartCrosshair(),
                    if (panZoom) const ChartPanZoom(),
                  ],
                ),
              ),
            ),
          );
          await tap(tester, const Offset(120, 150));
          await wait(tester);
          expect(opened, every ? 0 : 1, reason: 'pan and zoom: $panZoom');
          expect(c.focus.value?.x, every ? 3 : null, reason: 'pan and zoom: $panZoom');
        }
      }
    });

    testWidgets('goes to a widget in the chart', (WidgetTester tester) async {
      int pressed = 0;
      for (final bool panZoom in <bool>[false, true]) {
        await tester.pumpWidget(
          host(
            chart(
              behaviors: <Widget>[
                const ChartCrosshair(),
                if (panZoom) const ChartPanZoom(),
                ChartPositioned(
                  x: const ChartAnchor.value(5),
                  y: const ChartAnchor.value(50),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => pressed++,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ),
              ],
            ),
          ),
        );
        pressed = 0;
        await tap(tester, const Offset(200, 150));
        await wait(tester);
        expect(pressed, 1);
        expect(c.focus.value, isNull);
        await tap(tester, const Offset(120, 150));
        expect(c.focus.value?.x, 3);
        await wait(tester);
        await tap(tester, const Offset(120, 150));
        expect(c.focus.value, isNull);
        await wait(tester);
        expect(pressed, 1);
      }
    });

    testWidgets('goes to a recognizer of the app on the same chart', (WidgetTester tester) async {
      int own = 0;
      final Widget detector = ChartGestureDetector(
        gestures: <Type, GestureRecognizerFactory>{
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            TapGestureRecognizer.new,
            (TapGestureRecognizer recognizer) => recognizer.onTap = () => own++,
          ),
        },
      );
      for (final bool before in <bool>[true, false]) {
        own = 0;
        await tester.pumpWidget(
          host(
            KeyedSubtree(
              key: ValueKey<bool>(before),
              child: chart(
                behaviors: <Widget>[
                  if (before) detector,
                  const ChartCrosshair(),
                  if (!before) detector,
                ],
              ),
            ),
          ),
        );
        await tap(tester, const Offset(120, 150));
        expect(own, 1, reason: 'before the crosshair: $before');
        expect(c.focus.value, isNull);
      }
    });

    testWidgets('is kept away by a gesture shield', (WidgetTester tester) async {
      await tester.pumpWidget(
        host(
          chart(
            behaviors: const <Widget>[
              ChartCrosshair(),
              ChartPositioned(
                x: ChartAnchor.value(5),
                y: ChartAnchor.value(50),
                child: ChartGestureShield(
                  child: ColoredBox(
                    color: Color(0xFF00FF00),
                    child: SizedBox(width: 40, height: 40),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tap(tester, const Offset(200, 150));
      expect(c.focus.value, isNull);
      await tap(tester, const Offset(120, 150));
      expect(c.focus.value?.x, 3);
    });

    testWidgets('lands on an interactive tooltip and stays there', (WidgetTester tester) async {
      int pressed = 0;
      for (final bool panZoom in <bool>[false, true]) {
        c.focus.value = null;
        await tester.pumpWidget(
          host(
            KeyedSubtree(
              key: ValueKey<bool>(panZoom),
              child: chart(
                behaviors: <Widget>[const ChartCrosshair(), if (panZoom) const ChartPanZoom()],
                tooltip: ChartTooltip(
                  interactive: true,
                  builder: (BuildContext context, List<ChartHit> hits) => ColoredBox(
                    color: const Color(0xFF000000),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const SizedBox(key: Key('body'), width: 100, height: 40),
                        GestureDetector(
                          key: const Key('button'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => pressed++,
                          child: const SizedBox(width: 60, height: 40),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        pressed = 0;
        await tap(tester, const Offset(200, 150));
        await wait(tester);
        expect(c.focus.value?.x, 5);
        await tap(tester, tester.getCenter(find.byKey(const Key('body'))));
        await wait(tester);
        expect(c.focus.value?.x, 5);
        await tap(tester, tester.getCenter(find.byKey(const Key('button'))));
        await wait(tester);
        expect(pressed, 1);
        expect(c.focus.value?.x, 5);
      }
    });
  });

  group('with pan and zoom', () {
    Widget chartToZoom() => chart(
      behaviors: const <Widget>[ChartPanZoom(), ChartCrosshair()],
      x: const LinearScale(range: FixedRange(0, 10), limits: ChartLimits()),
    );
    // The same whichever comes first.
    for (final bool crosshairFirst in <bool>[true, false]) {
      final String order = crosshairFirst ? 'crosshair first' : 'crosshair last';
      Widget zoomable() => chart(
        behaviors: <Widget>[
          if (crosshairFirst) const ChartCrosshair(),
          const ChartPanZoom(),
          if (!crosshairFirst) const ChartCrosshair(),
        ],
        x: const LinearScale(range: FixedRange(0, 10), limits: ChartLimits()),
      );

      testWidgets('shows the value at once ($order)', (WidgetTester tester) async {
        await tester.pumpWidget(host(zoomable()));
        await tap(tester, const Offset(120, 150));
        expect(c.focus.value?.x, 3);
        await wait(tester);
        expect(c.focus.value?.x, 3);
        await tap(tester, const Offset(120, 150));
        expect(c.focus.value, isNull);
        await wait(tester);
        expect(c.focus.value, isNull);
      });

      testWidgets('a double tap resets the zoom and nothing else ($order)', (
        WidgetTester tester,
      ) async {
        await tester.pumpWidget(host(zoomable()));
        for (final double? pinned in <double?>[null, 4]) {
          c.x.jumpTo(2, 8);
          await tester.pump();
          if (pinned != null) {
            await tap(tester, Offset(c.view!.x.toPixel(pinned), 100));
            await wait(tester);
          }
          expect(c.focus.value?.x, pinned);
          await tap(tester, const Offset(300, 150));
          await tester.pump(const Duration(milliseconds: 100));
          await tap(tester, const Offset(303, 152));
          expect(c.focus.value?.x, pinned);
          await tester.pumpAndSettle();
          expect(c.focus.value?.x, pinned);
          expect(c.x.isAuto, isTrue);
        }
        // What was pinned before is let go by a tap on it.
        await tap(tester, Offset(c.view!.x.toPixel(4), 100));
        await wait(tester);
        expect(c.focus.value, isNull);
      });
    }

    testWidgets('a quick tap elsewhere moves on', (WidgetTester tester) async {
      await tester.pumpWidget(host(chartToZoom()));
      await tap(tester, const Offset(80, 150));
      expect(c.focus.value?.x, 2);
      await tester.pump(const Duration(milliseconds: 100));
      await tap(tester, const Offset(320, 150));
      await wait(tester);
      expect(c.focus.value?.x, 8);
      expect(c.x.range, const ChartRange(0, 10));
    });

    testWidgets('a drag, a pinch and a long press are no taps', (WidgetTester tester) async {
      await tester.pumpWidget(host(chartToZoom()));
      final TestGesture drag = await tester.startGesture(const Offset(200, 150));
      await drag.moveBy(const Offset(-30, 0));
      await drag.moveBy(const Offset(-30, 0));
      await drag.up();
      await tester.pumpAndSettle();
      await wait(tester);
      expect(c.focus.value, isNull);

      final TestGesture a = await tester.startGesture(const Offset(150, 150), pointer: 31);
      final TestGesture b = await tester.startGesture(const Offset(250, 150), pointer: 32);
      await a.up();
      await b.up();
      await wait(tester);
      expect(c.focus.value, isNull, reason: 'two fingers');

      final TestGesture press = await tester.startGesture(const Offset(200, 150), pointer: 33);
      await tester.pump(const Duration(milliseconds: 600));
      expect(c.focus.value, isNotNull);
      await press.up();
      await wait(tester);
      expect(c.focus.value, isNull, reason: 'a long press lasts as long as the finger is down');
    });

    testWidgets('a tap that stops a fling does only that', (WidgetTester tester) async {
      await tester.pumpWidget(host(chartToZoom()));
      await tester.flingFrom(const Offset(300, 150), const Offset(-120, 0), 2000);
      await tester.pump(const Duration(milliseconds: 60));
      final double moving = c.x.min;
      await tester.pump(const Duration(milliseconds: 20));
      expect(c.x.min, greaterThan(moving));
      await tap(tester, const Offset(200, 150));
      final double stopped = c.x.min;
      await wait(tester);
      expect(c.x.min, stopped);
      expect(c.focus.value, isNull);
      await tap(tester, const Offset(200, 150));
      expect(c.focus.value, isNotNull);
      await wait(tester);
    });

    testWidgets('the point stays pinned while the chart is panned', (WidgetTester tester) async {
      await tester.pumpWidget(host(chartToZoom()));
      await tap(tester, const Offset(200, 150));
      await wait(tester);
      final TestGesture drag = await tester.startGesture(const Offset(200, 150));
      await drag.moveBy(const Offset(-20, 0));
      await drag.moveBy(const Offset(-40, 0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(c.focus.value?.x, 5);
      expect(tooltipText('50'), findsOneWidget);
      await wait(tester);
    });

    testWidgets('removing the chart between two taps is safe', (WidgetTester tester) async {
      await tester.pumpWidget(host(chartToZoom()));
      await tester.tapAt(const Offset(200, 150));
      await tester.pumpWidget(const SizedBox());
      await wait(tester);
      await tester.pumpWidget(host(chartToZoom()));
      final TestGesture finger = await tester.startGesture(const Offset(200, 150));
      await tester.pumpWidget(const SizedBox());
      await finger.up();
      await wait(tester);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('works in a list, which still scrolls', (WidgetTester tester) async {
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      host(
        ListView(
          controller: scroll,
          children: <Widget>[
            SizedBox(
              height: 300,
              child: chart(behaviors: const <Widget>[ChartCrosshair(), ChartPanZoom()]),
            ),
            const SizedBox(height: 1000),
          ],
        ),
      ),
    );
    await tap(tester, const Offset(120, 150));
    expect(c.focus.value?.x, 3);
    await wait(tester);
    await tester.dragFrom(const Offset(200, 150), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(c.focus.value?.x, 3);
    await wait(tester);
  });

  testWidgets('beside the data of a chart picked by position hides the value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        chart(
          series: ScatterSeries(data: data),
          behaviors: const <Widget>[ChartCrosshair.point()],
        ),
      ),
    );
    await tap(tester, const Offset(203, 146));
    expect(tooltipText('50'), findsOneWidget);
    await tap(tester, const Offset(300, 250));
    expect(c.focus.value, isNull);
    await tap(tester, const Offset(300, 250));
    expect(c.focus.value, isNull);
    await tap(tester, const Offset(203, 146));
    expect(tooltipText('50'), findsOneWidget);
  });

  testWidgets('picks a slice of a pie and a bar of a JsonChart', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          children: <Widget>[
            PieSeries(
              data: ChartData.fromValues(const <double>[1, 1]),
              labels: const <String>['right', 'left'],
            ),
            const ChartCrosshair.point(),
            const ChartTooltip(),
          ],
        ),
      ),
    );
    await tap(tester, const Offset(100, 150));
    expect(tooltipText('left: '), findsOneWidget);
    await tap(tester, const Offset(300, 150));
    expect(tooltipText('right: '), findsOneWidget);
    await tap(tester, const Offset(300, 150));
    expect(tooltipText('right: '), findsNothing);

    await tester.pumpWidget(
      host(
        const JsonChart(<String, Object?>{
          'categories': <String>['a', 'b'],
          'series': <Object?>[
            <String, Object?>{
              'type': 'bar',
              'data': <num>[3, 5],
            },
          ],
        }),
      ),
    );
    await tap(tester, const Offset(330, 150));
    await wait(tester);
    expect(tooltipText('b'), findsOneWidget);
  });

  testWidgets('on a chart without data shows nothing', (WidgetTester tester) async {
    await tester.pumpWidget(host(chart(series: LineSeries(data: ChartData()))));
    await tap(tester, const Offset(120, 150));
    expect(c.focus.value, isNull);
    // A crosshair that does not snap shows a place, with data or without.
    await tester.pumpWidget(
      host(
        chart(
          series: LineSeries(data: ChartData()),
          behaviors: const <Widget>[ChartCrosshair(snap: false)],
        ),
      ),
    );
    await tap(tester, const Offset(120, 150));
    expect(c.focus.value?.x, closeTo(3, 1e-9));
  });

  testWidgets('moves the focus of linked charts', (WidgetTester tester) async {
    final ValueNotifier<ChartFocus?> focus = ValueNotifier<ChartFocus?>(null);
    addTearDown(focus.dispose);
    final ChartController a = ChartController(focus: focus);
    final ChartController b = ChartController(focus: focus);
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    Widget linked(ChartController controller) => Expanded(
      child: Chart(
        controller: controller,
        x: const LinearScale(range: FixedRange(0, 10)),
        children: <Widget>[
          LineSeries(data: data),
          const ChartCrosshair(),
          const ChartTooltip(),
        ],
      ),
    );
    await tester.pumpWidget(host(Column(children: <Widget>[linked(a), linked(b)])));
    await tap(tester, const Offset(120, 75));
    expect(tooltipText('30'), findsNWidgets(2));
    await tap(tester, const Offset(240, 225));
    expect(tooltipText('60'), findsNWidgets(2));
    await tap(tester, const Offset(240, 225));
    expect(focus.value, isNull);
  });
}
