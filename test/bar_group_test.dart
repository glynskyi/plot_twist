import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);
const Color _blue = Color(0xFF0000FF);

/// Bars side by side: a `BarGroup` shares the width out between its series.
void main() {
  final ChartData a = ChartData.fromValues(const <double>[3, 5, 4, 2]);
  final ChartData b = ChartData.fromValues(const <double>[4, 2, 6, 3]);
  final ChartData c = ChartData.fromValues(const <double>[1, 6, 2, 5]);

  // Four bands of 100 px each, and a value of 1 is 30 px high.
  Future<ChartController> pump(
    WidgetTester tester,
    List<Widget> children, {
    Axis direction = Axis.vertical,
    TextDirection text = TextDirection.ltr,
    ChartScale rows = const BandScale(),
  }) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    const ChartScale values = LinearScale(range: FixedRange(0, 10));
    await tester.pumpWidget(
      host(
        Directionality(
          textDirection: text,
          child: Chart(
            controller: controller,
            x: direction == Axis.vertical ? rows : values,
            y: direction == Axis.vertical ? values : rows,
            children: children,
          ),
        ),
      ),
    );
    return controller;
  }

  List<ChartHit> marks(ChartController controller, Object label) {
    final List<ChartHit> result = <ChartHit>[];
    controller.series.firstWhere((ChartSeries s) => s.label == label).visitMarks(controller.view!, (
      ChartHit mark,
    ) {
      result.add(mark);
      return true;
    });
    return result;
  }

  Rect bar(ChartController controller, Object label, int row) =>
      marks(controller, label)[row].rect!;

  testWidgets('shares the width of a row out between its series', (WidgetTester tester) async {
    final ChartController two = await pump(tester, <Widget>[
      BarGroup(
        children: <Widget>[
          BarSeries(data: a, label: 'a'),
          BarSeries(data: b, label: 'b'),
        ],
      ),
    ]);
    // 80 of the 100 px, a place of 40 px each, and 2 px between the bars.
    expect(bar(two, 'a', 0), rectMoreOrLessEquals(const Rect.fromLTRB(11, 210, 49, 300)));
    expect(bar(two, 'b', 0), rectMoreOrLessEquals(const Rect.fromLTRB(51, 180, 89, 300)));
    expect(bar(two, 'a', 3).left, closeTo(311, 1e-9));

    final ChartController three = await pump(tester, <Widget>[
      BarGroup(
        widthFactor: 0.9,
        gap: 0,
        children: <Widget>[
          BarSeries(data: a, label: 'a'),
          BarSeries(data: b, label: 'b'),
          BarSeries(data: c, label: 'c'),
        ],
      ),
    ]);
    for (final (int i, String label) in <String>['a', 'b', 'c'].indexed) {
      expect(bar(three, label, 1).left, closeTo(105 + 30.0 * i, 1e-9));
      expect(bar(three, label, 1).width, closeTo(30, 1e-9));
    }

    final ChartController one = await pump(tester, <Widget>[
      BarGroup(
        children: <Widget>[BarSeries(data: a, label: 'a')],
      ),
    ]);
    expect(bar(one, 'a', 0).left, closeTo(10, 1e-9));
    expect(bar(one, 'a', 0).width, closeTo(80, 1e-9));
  });

  testWidgets('draws, picks and reports the bars where they stand', (WidgetTester tester) async {
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      Chart(
        x: const BandScale(),
        y: const LinearScale(range: FixedRange(0, 10)),
        children: <Widget>[
          BarGroup(
            children: <Widget>[
              BarSeries(data: a, color: _red, isolate: false),
              BarSeries(data: b, color: _green, isolate: false),
            ],
          ),
        ],
      ),
    );
    expect(pixel(30, 290), _red.toARGB32());
    expect(pixel(49, 290), 0xFFFFFFFF, reason: 'the gap');
    expect(pixel(50, 290), 0xFFFFFFFF, reason: 'the gap');
    expect(pixel(70, 290), _green.toARGB32());
    expect(pixel(95, 290), 0xFFFFFFFF, reason: 'between two rows');

    final ChartController controller = await pump(tester, <Widget>[
      BarGroup(
        children: <Widget>[
          BarSeries(data: a, label: 'a'),
          BarSeries(data: b, label: 'b'),
        ],
      ),
    ]);
    ChartHit at(double x, double y) =>
        controller.hitTest(Offset(x, y), mode: ChartHitMode.nearest, maxDistance: 0).single;
    expect(at(130, 290).series!.label, 'a');
    expect(at(130, 290).index, 1);
    expect(at(170, 290).series!.label, 'b');
    // Every bar stands for its row, wherever it is.
    expect(at(170, 290).x, 1);
    final ChartSeries second = controller.series.last;
    expect(second.valueAt(1.2), 2);
    expect(second.valueAt(0.9), isNull, reason: 'the place of the first series');
    expect(second.bounds()!.x!.max, closeTo(3.4, 1e-9));
    expect(second.bounds()!.x!.min, closeTo(0, 1e-9));
  });

  testWidgets('lies down, and reads from right to left', (WidgetTester tester) async {
    List<Widget> group(Axis direction) => <Widget>[
      BarGroup(
        gap: 0,
        children: <Widget>[
          BarSeries(data: a, label: 'a', direction: direction),
          BarSeries(data: b, label: 'b', direction: direction),
        ],
      ),
    ];
    final ChartController lying = await pump(
      tester,
      group(Axis.horizontal),
      direction: Axis.horizontal,
      rows: const BandScale(reversed: true),
    );
    // Bands of 75 px from the top; a value of 1 is 40 px long.
    expect(bar(lying, 'a', 0), rectMoreOrLessEquals(const Rect.fromLTRB(0, 7.5, 120, 37.5)));
    expect(bar(lying, 'b', 0), rectMoreOrLessEquals(const Rect.fromLTRB(0, 37.5, 160, 67.5)));

    final ChartController rtl = await pump(tester, group(Axis.vertical), text: TextDirection.rtl);
    expect(bar(rtl, 'a', 0), rectMoreOrLessEquals(const Rect.fromLTRB(350, 210, 390, 300)));
    expect(bar(rtl, 'b', 0), rectMoreOrLessEquals(const Rect.fromLTRB(310, 180, 350, 300)));
  });

  testWidgets('a hidden series gives its place up', (WidgetTester tester) async {
    Widget series(String label, ChartData data, {bool visible = true}) =>
        BarSeries(data: data, label: label, visible: visible);
    Future<ChartController> show(List<Widget> children) =>
        pump(tester, <Widget>[BarGroup(gap: 0, children: children)]);

    ChartController controller = await show(<Widget>[
      series('a', a),
      series('b', b, visible: false),
      ChartAppear(duration: Duration.zero, child: series('c', c)),
    ]);
    await tester.pump();
    expect(bar(controller, 'a', 0).left, closeTo(10, 1e-9));
    expect(bar(controller, 'a', 0).width, closeTo(40, 1e-9));
    expect(bar(controller, 'c', 0).left, closeTo(50, 1e-9));
    expect(marks(controller, 'b'), isEmpty);
    expect(controller.series.map((ChartSeries s) => s.label), <String>['a', 'b', 'c']);

    controller = await show(<Widget>[
      ChartAppear(duration: Duration.zero, child: series('a', a, visible: false)),
      ChartStack(
        children: <Widget>[series('b', b, visible: false), series('c', c, visible: false)],
      ),
      series('d', a),
    ]);
    expect(bar(controller, 'd', 0).width, closeTo(80, 1e-9));

    controller = await show(<Widget>[series('a', a, visible: false)]);
    expect(tester.takeException(), isNull);
    controller = await show(<Widget>[]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stacks stand beside each other', (WidgetTester tester) async {
    final List<ChartData> first = ChartData.stacked(<ChartData>[a, b]);
    final List<ChartData> second = ChartData.stacked(<ChartData>[c, a]);
    final ChartController controller = await pump(tester, <Widget>[
      BarGroup(
        gap: 0,
        children: <Widget>[
          for (final (int i, List<ChartData> stack) in <List<ChartData>>[first, second].indexed)
            ChartStack(
              children: <Widget>[
                for (final (int j, ChartData layer) in stack.indexed)
                  BarSeries(data: layer, baseColumn: 1, label: '$i$j'),
              ],
            ),
        ],
      ),
      const ChartCrosshair(),
      const ChartTooltip(),
    ]);
    expect(bar(controller, '00', 0), rectMoreOrLessEquals(const Rect.fromLTRB(10, 210, 50, 300)));
    expect(bar(controller, '01', 0), rectMoreOrLessEquals(const Rect.fromLTRB(10, 90, 50, 210)));
    expect(bar(controller, '10', 0), rectMoreOrLessEquals(const Rect.fromLTRB(50, 270, 90, 300)));
    expect(bar(controller, '11', 0), rectMoreOrLessEquals(const Rect.fromLTRB(50, 180, 90, 270)));
  });

  testWidgets('a pointer on one bar lists the row in the order of the series', (
    WidgetTester tester,
  ) async {
    final ChartController controller = await pump(
      tester,
      rows: const BandScale(labels: <String>['q', 'r', 's', 't']),
      <Widget>[
        BarGroup(
          children: <Widget>[
            BarSeries(data: a, label: 'a'),
            BarSeries(data: b, label: 'b'),
            BarSeries(data: c, label: 'c'),
          ],
        ),
        const ChartCrosshair(),
        const ChartTooltip(),
      ],
    );
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    for (final double x in <double>[112, 150, 188]) {
      await tester.sendEventToBinding(mouse.hover(Offset(x, 200)));
      await tester.pump();
      expect(controller.focus.value!.x, 1, reason: '$x');
      expect(
        tester
            .widgetList<Text>(
              find.descendant(of: find.byType(ChartTooltip), matching: find.byType(Text)),
            )
            .map((Text t) => t.data),
        <String>['r', 'a: ', '5', 'b: ', '2', 'c: ', '6'],
        reason: '$x',
      );
    }
    await tester.sendEventToBinding(mouse.removePointer());
  });

  testWidgets('a series without a bar in some bands is as wide as the others', (
    WidgetTester tester,
  ) async {
    final ChartData sparse = ChartData.fromXY(<double>[0, 3], <double>[2, 4]);
    final ChartData single = ChartData.fromXY(<double>[2], <double>[2]);
    final ChartController controller = await pump(tester, <Widget>[
      BarGroup(
        gap: 0,
        children: <Widget>[
          BarSeries(data: a, label: 'a'),
          BarSeries(data: sparse, label: 'sparse'),
          BarSeries(data: single, label: 'single'),
        ],
      ),
    ]);
    expect(bar(controller, 'sparse', 1).width, closeTo(80 / 3, 1e-9));
    expect(bar(controller, 'sparse', 1).center.dx, closeTo(350, 1e-9));
    expect(bar(controller, 'single', 0).center.dx, closeTo(250 + 80 / 3, 1e-9));
  });

  testWidgets('takes a step of its own on a time scale', (WidgetTester tester) async {
    const double day = 86400000;
    double at(int d) => d * day;
    final ChartData every = ChartData.generate(4, (int i) => (at(i), 3));
    final ChartData single = ChartData.fromXY(<double>[at(2)], <double>[2]);
    final ChartController controller = await pump(
      tester,
      rows: TimeScale(utc: true, range: FixedRange(at(0) - day / 2, at(3) + day / 2)),
      <Widget>[
        BarGroup(
          gap: 0,
          step: day,
          children: <Widget>[
            BarSeries(data: every, label: 'every'),
            BarSeries(data: single, label: 'single'),
          ],
        ),
      ],
    );
    expect(
      bar(controller, 'every', 0),
      rectMoreOrLessEquals(const Rect.fromLTRB(10, 210, 50, 300)),
    );
    expect(
      bar(controller, 'single', 0),
      rectMoreOrLessEquals(const Rect.fromLTRB(250, 240, 290, 300)),
    );
  });

  testWidgets('leaves at least half of its place to a narrow bar', (WidgetTester tester) async {
    final ChartData many = ChartData.generate(200, (int i) => (i * 1.0, 5));
    final ChartController controller = await pump(tester, <Widget>[
      BarGroup(
        gap: 6,
        children: <Widget>[
          BarSeries(data: many, label: 'a'),
          BarSeries(data: many, label: 'b'),
        ],
      ),
    ]);
    // A row has 2 px, the group 1.6 of them and each place 0.8.
    expect(bar(controller, 'a', 0).width, closeTo(0.4, 1e-9));
    expect(bar(controller, 'b', 0).left - bar(controller, 'a', 0).left, closeTo(0.8, 1e-9));
    expect(tester.takeException(), isNull);
  });

  testWidgets('follows live data, a new width and a new order', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final ChartData live = ChartData.fromValues(const <double>[3, 5]);
    Widget chart(List<Widget> children, {double widthFactor = 0.8}) => host(
      Chart(
        controller: controller,
        x: const BandScale(range: FixedRange(-0.5, 3.5)),
        y: const LinearScale(range: FixedRange(0, 10)),
        children: <Widget>[BarGroup(gap: 0, widthFactor: widthFactor, children: children)],
      ),
    );
    final GlobalKey global = GlobalKey();
    final Widget first = BarSeries(key: const ValueKey<String>('a'), data: live, label: 'a');
    final Widget second = BarSeries(key: global, data: b, label: 'b', color: _blue);
    await tester.pumpWidget(chart(<Widget>[first, second]));
    expect(marks(controller, 'a'), hasLength(2));
    live.add(2, 7);
    await tester.pump();
    expect(bar(controller, 'a', 2), rectMoreOrLessEquals(const Rect.fromLTRB(210, 90, 250, 300)));

    await tester.pumpWidget(chart(<Widget>[first, second], widthFactor: 0.6));
    expect(bar(controller, 'a', 0).left, closeTo(20, 1e-9));

    ChartSeries named(String label) =>
        controller.series.firstWhere((ChartSeries s) => s.label == label);
    final ChartSeries kept = named('a');
    await tester.pumpWidget(chart(<Widget>[second, first]));
    expect(tester.takeException(), isNull);
    expect(bar(controller, 'b', 0).left, closeTo(10, 1e-9));
    expect(bar(controller, 'a', 0).left, closeTo(50, 1e-9));
    expect(named('a'), same(kept));
  });

  testWidgets('a manual offset still moves a bar', (WidgetTester tester) async {
    final ChartController controller = await pump(tester, <Widget>[
      BarSeries(data: a, label: 'a', step: 1, widthFactor: 0.4, offset: -0.2),
      BarSeries(data: b, label: 'b', step: 1, widthFactor: 0.4, offset: 0.2),
    ]);
    expect(bar(controller, 'a', 0), rectMoreOrLessEquals(const Rect.fromLTRB(10, 210, 50, 300)));
    expect(bar(controller, 'b', 0), rectMoreOrLessEquals(const Rect.fromLTRB(50, 180, 90, 300)));
  });
}
