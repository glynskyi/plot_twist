import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';
import 'package:plot_twist/src/rendering/render_chart_axis.dart' show RenderChartAxis;

import 'test_utils.dart';

// In the test font every glyph is a square, so a label of n letters is
// 10n by 10 with this style.
const TextStyle _style = TextStyle(fontSize: 10, height: 1);

// The axis draws a 4 pixel tick and leaves 4 more before its labels.
const double _chrome = 8;

List<String> _names(int count, {String stem = 'name'}) =>
    List<String>.generate(count, (int i) => '$stem${i.toString().padLeft(2, '0')}');

/// A chart whose only scale with labels is a band scale of [names], on the
/// axis at [side]. Every band has a tick. Without [hosted] it is the chart
/// alone, for a caller that hosts it.
Widget _chart(
  List<String> names, {
  ChartSide side = ChartSide.bottom,
  double rotation = 0,
  ChartLabelFit fit = const ChartLabelFit.hide(),
  double spacing = 6,
  ChartAxisExtent extent = const ChartAxisExtent.auto(),
  ChartController? controller,
  ChartTickLabelBuilder? labelBuilder,
  Widget? prototype,
  Size size = const Size(400, 300),
  bool hosted = true,
}) {
  final ChartScale bands = BandScale(
    labels: names,
    range: FixedRange(-0.5, names.length - 0.5),
    ticks: const ChartTicks.band(spacing: 1),
  );
  const ChartScale plain = LinearScale(range: FixedRange(0, 1));
  final List<Widget> axis = <Widget>[
    ChartAxis(
      labelRotation: rotation,
      labelFit: fit,
      labelSpacing: spacing,
      labelStyle: _style,
      extent: extent,
      labelBuilder: labelBuilder,
      prototype: prototype,
    ),
  ];
  final Widget chart = Chart(
    controller: controller,
    x: side.isHorizontal ? bands : plain,
    y: side.isHorizontal ? plain : bands,
    left: side == ChartSide.left ? axis : const <Widget>[],
    top: side == ChartSide.top ? axis : const <Widget>[],
    right: side == ChartSide.right ? axis : const <Widget>[],
    bottom: side == ChartSide.bottom ? axis : const <Widget>[],
  );
  return hosted ? host(chart, size: size) : chart;
}

RenderBox _box(WidgetTester tester, String text) =>
    tester.renderObject<RenderBox>(find.text(text, skipOffstage: false));

/// Where a point of the label [text] is on screen: [at] is a point of its own
/// box, before it is turned.
Offset _point(WidgetTester tester, String text, Alignment at) {
  final RenderBox box = _box(tester, text);
  return box.localToGlobal(at.alongSize(box.size));
}

/// Whether the axis paints the label [text].
bool _shown(WidgetTester tester, String text) {
  RenderObject node = _box(tester, text);
  while (node.parent is! RenderChartAxis) {
    node = node.parent!;
  }
  return (node.parent! as RenderChartAxis).paintsChild(node as RenderBox);
}

List<String> _shownOf(WidgetTester tester, List<String> names) => <String>[
  for (final String name in names)
    if (_shown(tester, name)) name,
];

Size _axisSize(WidgetTester tester) => tester.getSize(find.byType(ChartAxis));

Matcher _near(Offset expected) => within<Offset>(distance: 0.01, from: expected);

void main() {
  testWidgets('a turned label ends at its tick, and the axis is as thick as it needs', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(8);
    await tester.pumpWidget(_chart(names, rotation: -math.pi / 4));
    expect(tester.takeException(), isNull);

    // 60 by 10, turned an eighth: (60 + 10) / sqrt(2) = 49.5 across the axis,
    // and 8 for the tick and the gap, in steps of 4.
    expect(_axisSize(tester), const Size(400, 60));
    const double top = 300 - 60;
    final double lift = 5 / math.sqrt2;
    for (int i = 0; i < names.length; i++) {
      // The end of the text is at the tick, just under the gap: the corner
      // above it touches the gap.
      final Offset end = _point(tester, names[i], Alignment.centerRight);
      expect(end, _near(Offset(25 + 50.0 * i, top + _chrome + lift)));
      expect(_point(tester, names[i], Alignment.topRight).dy, moreOrLessEquals(top + _chrome));
      // The text rises towards it from the left.
      final Offset start = _point(tester, names[i], Alignment.centerLeft);
      expect(start, _near(end + Offset(-60 / math.sqrt2, 60 / math.sqrt2)));
    }
    // No corner of a label is outside the room the axis took.
    expect(
      _point(tester, names[3], Alignment.bottomLeft).dy,
      moreOrLessEquals(top + _chrome + 70 / math.sqrt2),
    );
  });

  testWidgets('a label turned a quarter stands under its tick and reads upwards', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(8);
    await tester.pumpWidget(_chart(names, rotation: -math.pi / 2));
    expect(_axisSize(tester), const Size(400, 68));
    const double top = 300 - 68;
    expect(_point(tester, names[2], Alignment.centerRight), _near(const Offset(125, top + 8)));
    expect(_point(tester, names[2], Alignment.centerLeft), _near(const Offset(125, top + 68)));
    // Half the height of the text on each side of the tick.
    expect(_point(tester, names[2], Alignment.topRight), _near(const Offset(120, top + 8)));
    expect(_point(tester, names[2], Alignment.bottomRight), _near(const Offset(130, top + 8)));

    // Turned the other way it reads downwards, and starts at the tick.
    await tester.pumpWidget(_chart(names, rotation: math.pi / 2));
    expect(_point(tester, names[2], Alignment.centerLeft), _near(const Offset(125, top + 8)));
    expect(_point(tester, names[2], Alignment.centerRight), _near(const Offset(125, top + 68)));
  });

  testWidgets(
    'on every side the end of a turned label that is nearest to the line is at the tick',
    (WidgetTester tester) async {
      final List<String> names = _names(6);
      final double lift = 5 / math.sqrt2;

      // Left: the text rises to the right and ends at the line.
      await tester.pumpWidget(_chart(names, side: ChartSide.left, rotation: -math.pi / 4));
      expect(_axisSize(tester), const Size(60, 300));
      // Band 0 is at the bottom: 300 / 6 = 50 a band.
      expect(
        _point(tester, names[0], Alignment.centerRight),
        _near(Offset(60 - _chrome - lift, 275)),
      );
      expect(_point(tester, names[0], Alignment.bottomRight).dx, moreOrLessEquals(60 - _chrome));
      expect(_point(tester, names[0], Alignment.centerLeft).dx, lessThan(20));

      // Right: it starts at the line.
      await tester.pumpWidget(_chart(names, side: ChartSide.right, rotation: -math.pi / 4));
      expect(
        _point(tester, names[0], Alignment.centerLeft),
        _near(Offset(340 + _chrome + lift, 275)),
      );
      expect(_point(tester, names[0], Alignment.topLeft).dx, moreOrLessEquals(340 + _chrome));

      // Top: text that falls to the right ends at the line, text that rises
      // starts there.
      await tester.pumpWidget(_chart(names, side: ChartSide.top, rotation: math.pi / 4));
      expect(_axisSize(tester), const Size(400, 60));
      final double band = 400 / 6;
      expect(
        _point(tester, names[1], Alignment.centerRight),
        _near(Offset(band * 1.5, 60 - _chrome - lift)),
      );
      await tester.pumpWidget(_chart(names, side: ChartSide.top, rotation: -math.pi / 4));
      expect(
        _point(tester, names[1], Alignment.centerLeft),
        _near(Offset(band * 1.5, 60 - _chrome - lift)),
      );

      // Text that runs along a vertical axis is centred on its tick.
      await tester.pumpWidget(_chart(names, side: ChartSide.left, rotation: -math.pi / 2));
      expect(_axisSize(tester), const Size(20, 300));
      expect(
        _point(tester, names[0], Alignment.center),
        _near(const Offset(20 - _chrome - 5, 275)),
      );
    },
  );

  testWidgets('turned labels take less room along the axis, so more of them are shown', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(8);
    // Level: 60 wide and 50 apart, so every other one has to go.
    await tester.pumpWidget(_chart(names));
    expect(_shownOf(tester, names), <String>[names[0], names[2], names[4], names[6]]);
    expect(_axisSize(tester).height, 20);

    await tester.pumpWidget(_chart(names, rotation: -math.pi / 4));
    expect(_shownOf(tester, names), names);
    await tester.pumpWidget(_chart(names, rotation: math.pi / 2));
    expect(_shownOf(tester, names), names);
  });

  testWidgets('turned labels that collide are hidden, with the spacing measured along the axis', (
    WidgetTester tester,
  ) async {
    // Forty bands, 10 pixels each. Turned an eighth, two labels 10 high are
    // clear of each other from 14.2 pixels along the axis.
    final List<String> names = _names(40);
    await tester.pumpWidget(_chart(names, rotation: -math.pi / 4));
    // With 6 more between them that is every third.
    expect(_shownOf(tester, names), <String>[for (int i = 0; i < 40; i += 3) names[i]]);

    await tester.pumpWidget(_chart(names, rotation: -math.pi / 4, spacing: 0));
    expect(_shownOf(tester, names), <String>[for (int i = 0; i < 40; i += 2) names[i]]);

    // Upright, 10 pixels each is exactly enough with no spacing.
    await tester.pumpWidget(_chart(names, rotation: -math.pi / 2, spacing: 0));
    expect(_shownOf(tester, names), names);
    await tester.pumpWidget(_chart(names, rotation: -math.pi / 2, spacing: 1));
    expect(_shownOf(tester, names), <String>[for (int i = 0; i < 40; i += 2) names[i]]);

    // No two labels that are shown share a pixel: seen along the text, the
    // boxes of neighbours do not overlap.
    await tester.pumpWidget(_chart(names, rotation: -math.pi / 4, spacing: 0));
    final List<String> shown = _shownOf(tester, names);
    for (int i = 1; i < shown.length; i++) {
      final Offset a = _point(tester, shown[i - 1], Alignment.centerRight);
      final Offset b = _point(tester, shown[i], Alignment.centerRight);
      // Distance between the two lines of text.
      expect((b.dx - a.dx) / math.sqrt2, greaterThanOrEqualTo(10));
    }
  });

  testWidgets('a long label that is almost level hides the short ones that start inside it', (
    WidgetTester tester,
  ) async {
    final List<String> names = <String>['a' * 30, 'b', 'c', 'd', 'e', 'f', 'g', 'h'];
    await tester.pumpWidget(_chart(names, rotation: 0.05, spacing: 0));
    // The long one starts at its tick and is 300 long. A label up to 200
    // further along starts inside it: the slope carries the long one down
    // 2.5 pixels every 50, and a label is 10 high.
    expect(_shownOf(tester, names), <String>[names[0], 'f', 'g', 'h']);
  });

  testWidgets('ChartLabelFit.rotate turns the labels only while they collide', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(8);
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    Widget chart(double width) => _chart(
      names,
      fit: const ChartLabelFit.rotate(),
      controller: controller,
      size: Size(width, 300),
    );
    bool level(String name) =>
        _point(tester, name, Alignment.centerLeft).dy ==
        _point(tester, name, Alignment.centerRight).dy;

    // 100 pixels a band: 60 wide labels have room.
    await tester.pumpWidget(chart(800));
    expect(tester.takeException(), isNull);
    expect(names.every(level), isTrue);
    expect(_shownOf(tester, names), names);
    expect(_axisSize(tester).height, 20);
    expect(tester.getCenter(find.text(names[1])).dx, moreOrLessEquals(150));

    // 50 a band: they are turned at once, and all of them are still there.
    await tester.pumpWidget(chart(400));
    expect(names.any(level), isFalse);
    expect(_shownOf(tester, names), names);
    expect(_axisSize(tester).height, 60);
    expect(
      _point(tester, names[1], Alignment.centerRight),
      _near(Offset(75, 240 + _chrome + 5 / math.sqrt2)),
    );
    // The plot gave up the room.
    expect(controller.view!.size, const Size(400, 240));

    // 67 a band is 1 pixel more than they need. Not enough to turn back:
    // that takes 4 more than staying level does.
    await tester.pumpWidget(chart(536));
    expect(names.any(level), isFalse);
    // The same chart, had it never been turned, stays level.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(chart(536));
    expect(names.every(level), isTrue);
    expect(_shownOf(tester, names), names);

    // Back to turned, then room to spare: level again.
    await tester.pumpWidget(chart(400));
    expect(names.any(level), isFalse);
    await tester.pumpWidget(chart(568));
    expect(names.every(level), isTrue);
    expect(_axisSize(tester).height, 20);
  });

  testWidgets('ChartLabelFit.rotate waits for a gesture to end before it turns back', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(16);
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _chart(
        names,
        fit: const ChartLabelFit.rotate(angle: -math.pi / 2),
        controller: controller,
      ),
    );
    bool level(String name) =>
        _point(tester, name, Alignment.centerLeft).dy ==
        _point(tester, name, Alignment.centerRight).dy;
    // 25 a band.
    expect(level(names[4]), isFalse);
    expect(_axisSize(tester).height, 68);

    // Zoom in during a gesture until four bands fill the plot.
    final ChartScaleController x = controller.scale(kChartX);
    x.beginInteraction();
    x.jumpTo(3.5, 7.5);
    await tester.pump();
    expect(_shown(tester, names[4]), isTrue);
    expect(level(names[4]), isFalse, reason: 'still turned while the gesture runs');
    expect(_axisSize(tester).height, 68);

    x.endInteraction();
    await tester.pump();
    expect(level(names[4]), isTrue);
    expect(_axisSize(tester).height, 20);
    expect(tester.getCenter(find.text(names[4])).dx, moreOrLessEquals(50));

    // Zooming out turns them without waiting.
    x.beginInteraction();
    x.jumpTo(-0.5, 15.5);
    await tester.pump();
    expect(level(names[4]), isFalse);
    expect(_axisSize(tester).height, 68);
    x.endInteraction();
  });

  testWidgets('ChartLabelFit.stagger stands colliding labels in rows', (WidgetTester tester) async {
    final List<String> names = _names(10);
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    Widget chart(double width, {int rows = 2, List<String>? of}) => _chart(
      of ?? names,
      fit: ChartLabelFit.stagger(rows: rows),
      controller: controller,
      size: Size(width, 300),
    );

    // 40 a band, 60 wide labels: one row is not enough, two are.
    await tester.pumpWidget(chart(400));
    expect(tester.takeException(), isNull);
    expect(_shownOf(tester, names), names);
    // Two rows of 10 with 2 between them, and 8 for the tick and the gap.
    expect(_axisSize(tester).height, 32);
    const double top = 300 - 32;
    for (int i = 0; i < names.length; i++) {
      final Rect box = tester.getRect(find.text(names[i]));
      expect(box.top, top + _chrome + (i.isEven ? 0 : 12), reason: names[i]);
      // Each one stays centred on its tick; the ones at the ends are moved in.
      if (i > 0 && i < 9) expect(box.center.dx, moreOrLessEquals(20 + 40.0 * i));
    }

    // A label keeps its row when the chart is panned and another one comes
    // into view before it.
    controller.scale(kChartX).jumpTo(2.5, 9.5);
    await tester.pump();
    final double row5 = tester.getRect(find.text(names[5])).top;
    final double row6 = tester.getRect(find.text(names[6])).top;
    expect(row5, isNot(row6));
    controller.scale(kChartX).jumpTo(1.5, 8.5);
    await tester.pump();
    expect(tester.getRect(find.text(names[5])).top, row5);
    expect(tester.getRect(find.text(names[6])).top, row6);
    controller.scale(kChartX).resetToAuto();
    await tester.pump();

    // With room for all of them in one row there is one row.
    await tester.pumpWidget(chart(800));
    expect(_axisSize(tester).height, 20);
    expect(names.map((String n) => tester.getRect(find.text(n)).top).toSet(), hasLength(1));

    // Labels of 80 pixels need three rows; in two, some would be hidden.
    final List<String> long = _names(10, stem: 'longer');
    await tester.pumpWidget(chart(400, of: long));
    expect(_shownOf(tester, long).length, lessThan(10));
    await tester.pumpWidget(chart(400, rows: 3, of: long));
    expect(_shownOf(tester, long), long);
    expect(_axisSize(tester).height, 44);
    expect(long.map((String n) => tester.getRect(find.text(n)).top).toSet(), hasLength(3));
  });

  testWidgets('rows grow away from the plot above it, and a vertical axis has none', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(10);
    await tester.pumpWidget(_chart(names, side: ChartSide.top, fit: const ChartLabelFit.stagger()));
    expect(_axisSize(tester).height, 32);
    final Set<double> bottoms = names
        .map((String n) => tester.getRect(find.text(n)).bottom)
        .toSet();
    // The first row is the one beside the ticks.
    expect(bottoms, <double>{32 - _chrome, 32 - _chrome - 12});
    expect(_shownOf(tester, names), names);

    await tester.pumpWidget(
      _chart(_names(40), side: ChartSide.left, fit: const ChartLabelFit.stagger()),
    );
    expect(tester.takeException(), isNull);
    // One column, as wide as a label: those that collide are hidden.
    expect(_axisSize(tester).width, 68);
    expect(_shownOf(tester, _names(40)).length, lessThan(40));
  });

  testWidgets('ChartLabelFit.shorten gives each label the room of its tick', (
    WidgetTester tester,
  ) async {
    final List<String> names = <String>['abc', for (int i = 1; i < 8; i++) 'averylongname$i'];
    await tester.pumpWidget(_chart(names, fit: const ChartLabelFit.shorten()));
    expect(tester.takeException(), isNull);
    // 50 a band, less the spacing of 6.
    expect(_shownOf(tester, names), names);
    for (int i = 1; i < names.length; i++) {
      final RenderParagraph text = tester.renderObject(find.text(names[i]));
      expect(text.size.width, lessThanOrEqualTo(44), reason: names[i]);
      expect(text.size.width, greaterThan(30));
      expect(text.didExceedMaxLines, isTrue);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(tester.getCenter(find.text(names[i])).dx, moreOrLessEquals(25 + 50.0 * i));
    }
    // A label that fits is left alone, and the axis is one line thick.
    final RenderParagraph short = tester.renderObject(find.text('abc'));
    expect(short.size.width, 30);
    expect(short.didExceedMaxLines, isFalse);
    expect(_axisSize(tester).height, 20);

    // Without it the same labels are whole, and most of them hidden.
    await tester.pumpWidget(_chart(names));
    expect(_box(tester, names[1]).size.width, 140);
    expect(_shownOf(tester, names).length, 2);
  });

  testWidgets('a shortened label wraps when it may have more lines', (WidgetTester tester) async {
    final List<String> names = <String>[for (int i = 0; i < 8; i++) 'abcd efg$i'];
    await tester.pumpWidget(_chart(names, fit: const ChartLabelFit.shorten(maxLines: 2)));
    expect(_shownOf(tester, names), names);
    final RenderParagraph text = tester.renderObject(find.text(names[3]));
    // A paragraph that wraps is as wide as its room.
    expect(text.size, const Size(44, 20));
    expect(text.didExceedMaxLines, isFalse);
    expect(text.textAlign, TextAlign.center);
    // The axis made room for the second line.
    expect(_axisSize(tester).height, 28);
  });

  testWidgets('a shortened label is never narrower than minWidth, and the ends stay inside', (
    WidgetTester tester,
  ) async {
    // 10 pixels a band is less than a label can do with. Four bands, less
    // the spacing, is the least that is 32 or more: every fourth label is
    // shown, in the room of four.
    final List<String> names = _names(40);
    await tester.pumpWidget(_chart(names, fit: const ChartLabelFit.shorten()));
    expect(_box(tester, names[9]).size.width, 34);
    expect(_box(tester, names[9]).size.width, lessThan(60), reason: 'cut short');
    // The first is moved inside the axis, which costs the one 40 pixels on.
    expect(_shownOf(tester, names), <String>[names[0], for (int i = 5; i < 40; i += 4) names[i]]);

    await tester.pumpWidget(
      _chart(names, fit: const ChartLabelFit.shorten(minWidth: 14), spacing: 0),
    );
    expect(_box(tester, names[9]).size.width, 20, reason: 'two bands are the least over 14');
    expect(_shownOf(tester, names), <String>[for (int i = 0; i < 40; i += 2) names[i]]);

    // Just under the least room, the labels that stay are not kept that
    // small: 8 bands of 37 leave 31 each, and every second label gets 68.
    final List<String> eight = <String>[for (int i = 0; i < 8; i++) 'averylongname$i'];
    await tester.pumpWidget(
      _chart(eight, fit: const ChartLabelFit.shorten(), size: const Size(296, 300)),
    );
    expect(_box(tester, eight[2]).size.width, greaterThan(60));
    expect(_box(tester, eight[2]).size.width, lessThanOrEqualTo(68));
    expect(_shownOf(tester, eight), <String>[eight[0], eight[2], eight[4], eight[6]]);

    // Ticks at both ends of the axis: their labels are moved inside it, so
    // they get the half of their room that is there.
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        Chart(
          controller: controller,
          x: const LinearScale(range: FixedRange(0, 100), ticks: FixedTicks(<double>[0, 50, 100])),
          bottom: <Widget>[
            ChartAxis(
              labelStyle: _style,
              labelFit: const ChartLabelFit.shorten(),
              format: (ChartTick tick) => '${tick.value.round()}'.padRight(40, 'x'),
            ),
          ],
        ),
      ),
    );
    final String left = '0'.padRight(40, 'x');
    final String middle = '50'.padRight(40, 'x');
    final String right = '100'.padRight(40, 'x');
    expect(_shownOf(tester, <String>[left, middle, right]), <String>[left, middle, right]);
    final Rect a = tester.getRect(find.text(left));
    final Rect b = tester.getRect(find.text(middle));
    final Rect c = tester.getRect(find.text(right));
    expect(a.left, 0);
    expect(c.right, 400);
    expect(b.center.dx, moreOrLessEquals(200));
    expect(b.left - a.right, greaterThanOrEqualTo(6));
    expect(c.left - b.right, greaterThanOrEqualTo(6));
    // The middle one has the room between two ticks, the others half of it.
    expect(b.width, greaterThan(180));
    expect(a.width, greaterThan(90));
  });

  testWidgets('across a fixed axis a shortened label is cut to the thickness of the axis', (
    WidgetTester tester,
  ) async {
    final List<String> names = <String>[for (int i = 0; i < 6; i++) 'averylongname$i'];
    await tester.pumpWidget(
      _chart(
        names,
        side: ChartSide.left,
        fit: const ChartLabelFit.shorten(),
        extent: const ChartAxisExtent.fixed(58),
      ),
    );
    RenderParagraph text = tester.renderObject(find.text(names[2]));
    expect(text.size.width, lessThanOrEqualTo(50));
    expect(text.didExceedMaxLines, isTrue);
    expect(tester.getRect(find.text(names[2])).right, 50);

    // The same for text that stands upright under a horizontal axis.
    await tester.pumpWidget(
      _chart(
        names,
        rotation: -math.pi / 2,
        fit: const ChartLabelFit.shorten(),
        extent: const ChartAxisExtent.fixed(58),
      ),
    );
    text = tester.renderObject(find.text(names[2]));
    expect(text.size.width, lessThanOrEqualTo(50));
    expect(text.didExceedMaxLines, isTrue);
    expect(_point(tester, names[2], Alignment.centerRight).dy, moreOrLessEquals(242 + _chrome));
    expect(_point(tester, names[2], Alignment.centerLeft).dy, lessThanOrEqualTo(300));
  });

  testWidgets('a widget in a turned label is painted and hit where the label stands', (
    WidgetTester tester,
  ) async {
    final List<String> names = _names(8);
    final List<double> taps = <double>[];
    final Widget chart = _chart(
      names,
      hosted: false,
      rotation: -math.pi / 4,
      labelBuilder: (BuildContext context, ChartTick tick) => GestureDetector(
        onTap: () => taps.add(tick.value),
        child: SizedBox(
          key: ValueKey<String>('label${tick.value.round()}'),
          width: 60,
          height: 10,
          child: const ColoredBox(color: Color(0xFFCC0000)),
        ),
      ),
    );
    final int Function(int x, int y) pixel = await renderPixels(tester, chart);
    const double top = 240;
    final Offset end = Offset(125, top + _chrome + 5 / math.sqrt2);
    final Offset middle = end + Offset(-30 / math.sqrt2, 30 / math.sqrt2);
    expect(tester.getCenter(find.byKey(const ValueKey<String>('label2'))), _near(middle));
    expect(pixel(middle.dx.round(), middle.dy.round()), 0xFFCC0000);
    // Near both ends of the turned box.
    expect(pixel((end.dx - 3).round(), (end.dy + 3).round()), 0xFFCC0000);
    expect(pixel((end.dx - 39).round(), (end.dy + 39).round()), 0xFFCC0000);
    // Where the label would lie if it were level there is nothing.
    expect(pixel(110, (top + _chrome + 2).round()), isNot(0xFFCC0000));
    expect(pixel(140, (top + _chrome + 5).round()), isNot(0xFFCC0000));

    await tester.tapAt(middle);
    expect(taps, <double>[2]);
    await tester.tapAt(end + const Offset(-38, 38));
    expect(taps, <double>[2, 2]);
    // Beside the turned box, inside the level one: no label is there.
    await tester.tapAt(Offset(140, top + _chrome + 5));
    expect(taps, <double>[2, 2]);
    // Between two turned labels.
    await tester.tapAt(middle + const Offset(17, 17));
    expect(taps, <double>[2, 2]);
    // The first label reaches past the start of the axis, under the corner
    // of the chart: it is hit there as well.
    final Offset first = tester.getCenter(find.byKey(const ValueKey<String>('label0')));
    expect(first.dx, lessThan(4));
    await tester.tapAt(Offset(4, first.dy + (first.dx - 4)));
    expect(taps, <double>[2, 2, 0]);
  });

  testWidgets('a prototype reserves the room of a turned label', (WidgetTester tester) async {
    final List<String> names = _names(8);
    await tester.pumpWidget(
      _chart(names, rotation: -math.pi / 2, prototype: const Text('a prototype label')),
    );
    // 17 letters upright, and the tick and the gap.
    expect(_axisSize(tester).height, 180);
    await tester.pumpWidget(_chart(names, prototype: const Text('a prototype label')));
    expect(_axisSize(tester).height, 20);
  });

  testWidgets('markers stay level beside turned labels', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(
        Chart(
          x: const LinearScale(range: FixedRange(0, 100)),
          bottom: <Widget>[
            ChartAxis(
              labelStyle: _style,
              labelRotation: -math.pi / 2,
              markers: const <Widget>[
                ChartAxisMarker(
                  value: 50,
                  child: SizedBox(key: Key('marker'), width: 30, height: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final Rect marker = tester.getRect(find.byKey(const Key('marker')));
    expect(marker.size, const Size(30, 12));
    expect(marker.center.dx, moreOrLessEquals(200));
  });

  test('the fits compare by what they say', () {
    expect(const ChartLabelFit.hide(), const HideLabelFit());
    expect(const ChartLabelFit.rotate(), const RotateLabelFit(angle: -math.pi / 4));
    expect(const ChartLabelFit.rotate(angle: 1), isNot(const ChartLabelFit.rotate()));
    expect(const ChartLabelFit.stagger(), const StaggerLabelFit(rows: 2, gap: 2));
    expect(const ChartLabelFit.stagger(rows: 3), isNot(const ChartLabelFit.stagger()));
    expect(const ChartLabelFit.shorten(), const ShortenLabelFit(maxLines: 1, minWidth: 32));
    expect(const ChartLabelFit.shorten(maxLines: 2), isNot(const ChartLabelFit.shorten()));
    expect(const ChartLabelFit.hide(), isNot(const ChartLabelFit.rotate()));
    expect(
      const ChartTicks.band(spacing: 20, labels: <String>['a']),
      const BandTicks(spacing: 20, labels: <String>['a']),
    );
  });
}
