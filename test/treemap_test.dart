import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

const int _white = 0xFFFFFFFF;
const Color _blue = Color(0xFF0000FF);
const Color _red = Color(0xFFFF0000);
const Color _green = Color(0xFF00FF00);

// In the test font a letter is a square of the font size, so a line of this
// style is 10 pixels high and 10 pixels wide for each letter.
const TextStyle _style = TextStyle(fontSize: 10, height: 1, color: Color(0xFF000000));

String? _none(ChartHit tile) => null;

Widget _treemap(
  ChartData data, {
  ChartController? controller,
  ChartScale x = const LinearScale(),
  int column = 0,
  List<String>? labels,
  List<List<String>>? groups,
  int? colorColumn,
  List<Color>? colors = const <Color>[_blue, _red],
  double? min,
  double? max,
  int? steps,
  ChartTileColor? colorOf,
  ChartValueFormatter? format,
  String? Function(ChartHit tile)? tileLabel = _none,
  TextStyle? labelStyle = _style,
  double gap = 0,
  double groupGap = 6,
  double cornerRadius = 0,
  bool visible = true,
  List<Widget> bottom = const <Widget>[],
  List<Widget> more = const <Widget>[],
}) => Chart(
  controller: controller,
  x: x,
  bottom: bottom,
  children: <Widget>[
    TreemapSeries(
      data: data,
      column: column,
      labels: labels,
      groups: groups,
      colorColumn: colorColumn,
      colors: colors,
      min: min,
      max: max,
      steps: steps,
      colorOf: colorOf,
      format: format,
      tileLabel: tileLabel,
      labelStyle: labelStyle,
      gap: gap,
      groupGap: groupGap,
      cornerRadius: cornerRadius,
      visible: visible,
      label: 'Map',
    ),
    ...more,
  ],
);

TreemapSeriesPainter _painter(
  ChartData data, {
  List<List<String>>? groups,
  int? colorColumn,
  List<Color> palette = const <Color>[_green, _red, _blue],
  double? min,
  double? max,
  int? steps,
  ChartValueFormatter? format,
}) => TreemapSeriesPainter(
  data: data,
  groups: groups,
  colorColumn: colorColumn,
  colors: const <Color>[_blue, _red],
  palette: palette,
  min: min,
  max: max,
  steps: steps,
  format: format,
);

/// The tiles the chart shows, each as the mark the series reports for it.
List<ChartHit> _marks(ChartController controller) {
  final List<ChartHit> marks = <ChartHit>[];
  controller.series.first.visitMarks(controller.view!, (ChartHit mark) {
    marks.add(mark);
    return true;
  });
  return marks;
}

ChartTreemapTile _tile(ChartHit mark) => mark.datum! as ChartTreemapTile;

/// The rectangle of [bounds] in a plot of [size], counted from its top.
Rect _box(ChartDataBounds bounds, [Size size = const Size(400, 300)]) => Rect.fromLTRB(
  bounds.x!.min * size.width,
  (1 - bounds.y!.max) * size.height,
  bounds.x!.max * size.width,
  (1 - bounds.y!.min) * size.height,
);

Matcher _closeToRect(Rect rect, [double within = 1e-6]) => predicate<Rect>(
  (Rect other) =>
      (other.left - rect.left).abs() <= within &&
      (other.top - rect.top).abs() <= within &&
      (other.right - rect.right).abs() <= within &&
      (other.bottom - rect.bottom).abs() <= within,
  'is the rectangle $rect',
);

/// The rectangles of the texts the treemap paints, in the order it paints
/// them: the names of the groups first, then the lines of the tiles.
List<Rect> _texts(WidgetTester tester) {
  final RenderObject layer = tester.renderObject(
    find.descendant(of: find.byType(TreemapSeries), matching: find.byType(ChartPaint)),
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

// 4, 3, 2 and 1 in the 400 x 300 host: the 4 is the left 160 pixels, the 3
// the top half of the rest, and the 2 and the 1 share the bottom half,
// 160 and 80 pixels wide.
ChartData _four() => ChartData.fromValues(<double>[4, 3, 2, 1]);
const List<Offset> _fourCentres = <Offset>[
  Offset(80, 150),
  Offset(280, 75),
  Offset(240, 225),
  Offset(360, 225),
];

void main() {
  testWidgets('6, 6, 4, 3, 2, 2 and 1 in 600 by 400 are arranged as in the paper', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    const Size size = Size(600, 400);
    await tester.pumpWidget(
      host(
        _treemap(ChartData.fromValues(<double>[6, 6, 4, 3, 2, 2, 1]), controller: controller),
        size: size,
      ),
    );
    expect(tester.takeException(), isNull);
    final List<ChartHit> marks = _marks(controller);
    expect(<int?>[for (final ChartHit mark in marks) mark.index], <int>[0, 1, 2, 3, 4, 5, 6]);
    Rect box(int row) => _box(_tile(marks[row]).bounds, size);
    // The two sixes stand in a column at the left, the 4 and the 3 lie in a
    // row above the rest, and the 2, the 2 and the 1 stand side by side.
    expect(box(0), _closeToRect(const Rect.fromLTRB(0, 0, 300, 200)));
    expect(box(1), _closeToRect(const Rect.fromLTRB(0, 200, 300, 400)));
    expect(box(2), _closeToRect(const Rect.fromLTRB(300, 0, 300 + 1200 / 7, 700 / 3)));
    expect(box(3), _closeToRect(const Rect.fromLTRB(300 + 1200 / 7, 0, 600, 700 / 3)));
    expect(box(4), _closeToRect(const Rect.fromLTRB(300, 700 / 3, 420, 400)));
    expect(box(5), _closeToRect(const Rect.fromLTRB(420, 700 / 3, 540, 400)));
    expect(box(6), _closeToRect(const Rect.fromLTRB(540, 700 / 3, 600, 400)));
    // They are drawn on whole pixels.
    expect(marks[0].rect, const Rect.fromLTRB(0, 0, 300, 200));
    expect(marks[2].rect, const Rect.fromLTRB(300, 0, 471, 233));
    expect(marks[6].rect, const Rect.fromLTRB(540, 233, 600, 400));
    // The data of a tile.
    expect(_tile(marks[2]).index, 2);
    expect(_tile(marks[2]).value, 4);
    expect(_tile(marks[2]).label, isNull);
    expect(_tile(marks[2]).groups, isEmpty);
    expect(_tile(marks[2]).groupBounds, isEmpty);
  });

  testWidgets('the area of a tile is its share of the values, and the tiles cover the plot', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final math.Random random = math.Random(7);
    final List<double> values = <double>[for (int i = 0; i < 60; i++) 1 + random.nextDouble() * 99];
    final double total = values.reduce((double a, double b) => a + b);
    await tester.pumpWidget(host(_treemap(ChartData.fromValues(values), controller: controller)));
    final List<ChartHit> marks = _marks(controller);
    expect(marks, hasLength(60));
    final List<Rect> boxes = <Rect>[for (final ChartHit mark in marks) _box(_tile(mark).bounds)];
    double covered = 0;
    final List<double> ratios = <double>[];
    for (int i = 0; i < boxes.length; i++) {
      final Rect box = boxes[i];
      expect(box.width * box.height / (400 * 300), closeTo(values[i] / total, 1e-9));
      covered += box.width * box.height;
      ratios.add(math.max(box.width / box.height, box.height / box.width));
      expect(box.left, greaterThanOrEqualTo(-1e-9));
      expect(box.top, greaterThanOrEqualTo(-1e-9));
      expect(box.right, lessThanOrEqualTo(400 + 1e-9));
      expect(box.bottom, lessThanOrEqualTo(300 + 1e-9));
      for (int j = 0; j < i; j++) {
        final Rect shared = box.intersect(boxes[j]);
        expect(
          shared.width > 1e-6 && shared.height > 1e-6,
          isFalse,
          reason: 'tiles $i and $j overlap',
        );
      }
    }
    expect(covered, closeTo(400 * 300, 1e-6));
    // Close to squares: a strip for each value would be 60 times as long as
    // it is wide.
    ratios.sort();
    expect(ratios[ratios.length ~/ 2], lessThan(1.6));
    expect(ratios.last, lessThan(4));
  });

  testWidgets('a row whose value is zero, negative or not a number has no tile', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[3, 0, -2, double.nan, double.infinity, 1]),
          controller: controller,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final List<ChartHit> marks = _marks(controller);
    expect(<int?>[for (final ChartHit mark in marks) mark.index], <int>[0, 5]);
    // The two that have one share the plot, three to one.
    expect(_box(_tile(marks[0]).bounds), _closeToRect(const Rect.fromLTRB(0, 0, 300, 300)));
    expect(_box(_tile(marks[1]).bounds), _closeToRect(const Rect.fromLTRB(300, 0, 400, 300)));
  });

  testWidgets('data without a tile draws nothing and has no bounds', (WidgetTester tester) async {
    expect(_painter(ChartData()).bounds(), isNull);
    expect(_painter(ChartData.fromValues(<double>[0, -1, double.nan])).bounds(), isNull);
    expect(
      _painter(ChartData.fromValues(<double>[0, 2])).bounds(),
      const ChartDataBounds(x: ChartRange(0, 1), y: ChartRange(0, 1)),
    );
    expect(_painter(ChartData()).entries, isEmpty);

    for (final ChartData data in <ChartData>[
      ChartData(),
      ChartData.fromValues(<double>[0, -1, double.nan]),
    ]) {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      final int Function(int x, int y) pixel = await renderPixels(
        tester,
        _treemap(
          data,
          controller: controller,
          tileLabel: null,
          more: const <Widget>[ChartCrosshair.point(), ChartTooltip()],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(pixel(200, 150), _white);
      expect(pixel(1, 1), _white);
      expect(_marks(controller), isEmpty);
      expect(controller.hitTest(const Offset(200, 150), mode: ChartHitMode.nearest), isEmpty);
    }
  });

  testWidgets('the tiles of a group lie together under its name, a gap from the next group', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[4, 4, 4, 4]),
          controller: controller,
          groups: const <List<String>>[
            <String>['A'],
            <String>['A'],
            <String>['B'],
            <String>['B'],
          ],
        ),
      ),
    );
    final List<ChartHit> marks = _marks(controller);
    expect(marks, hasLength(4));
    // Each group has half of the plot less 3 pixels on every side, and its
    // name takes a line of 10 pixels and 4 more above its tiles.
    const Rect a = Rect.fromLTRB(3, 3, 197, 297);
    const Rect b = Rect.fromLTRB(203, 3, 397, 297);
    expect(_tile(marks[0]).groups, <String>['A']);
    expect(_tile(marks[2]).groups, <String>['B']);
    expect(_box(_tile(marks[0]).groupBounds.single), _closeToRect(a));
    expect(_box(_tile(marks[1]).groupBounds.single), _closeToRect(a));
    expect(_box(_tile(marks[2]).groupBounds.single), _closeToRect(b));
    expect(_box(_tile(marks[0]).bounds), _closeToRect(const Rect.fromLTRB(3, 17, 197, 157)));
    expect(_box(_tile(marks[1]).bounds), _closeToRect(const Rect.fromLTRB(3, 157, 197, 297)));
    expect(_box(_tile(marks[2]).bounds), _closeToRect(const Rect.fromLTRB(203, 17, 397, 157)));
    expect(_box(_tile(marks[3]).bounds), _closeToRect(const Rect.fromLTRB(203, 157, 397, 297)));
    // The names, in the middle of their 14 pixels, a pixel in from the edge.
    final List<Rect> texts = _texts(tester);
    expect(texts, hasLength(2));
    expect(texts[0], _closeToRect(const Rect.fromLTWH(4, 5, 10, 10)));
    expect(texts[1], _closeToRect(const Rect.fromLTWH(204, 5, 10, 10)));

    // Without a gap the groups touch.
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[4, 4, 4, 4]),
          controller: controller,
          groupGap: 0,
          groups: const <List<String>>[
            <String>['A'],
            <String>['A'],
            <String>['B'],
            <String>['B'],
          ],
        ),
      ),
    );
    final List<ChartHit> touching = _marks(controller);
    expect(
      _box(_tile(touching[0]).groupBounds.single),
      _closeToRect(const Rect.fromLTRB(0, 0, 200, 300)),
    );
    expect(
      _box(_tile(touching[2]).groupBounds.single),
      _closeToRect(const Rect.fromLTRB(200, 0, 400, 300)),
    );
  });

  testWidgets('a group too narrow or too low for its name has none', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    const List<List<String>> groups = <List<String>>[
      <String>['Large'],
      <String>['Small'],
    ];
    // 99 to 1 in 400 by 300: the small group is a strip 4 pixels wide.
    await tester.pumpWidget(
      host(_treemap(ChartData.fromValues(<double>[99, 1]), controller: controller, groups: groups)),
    );
    expect(tester.takeException(), isNull);
    List<Rect> texts = _texts(tester);
    expect(texts, hasLength(1));
    expect(texts.single.left, closeTo(4, 1e-6));
    List<ChartHit> marks = _marks(controller);
    Rect group = _box(_tile(marks[1]).groupBounds.single);
    // It keeps half of its width where the gap would take it all.
    expect(group, _closeToRect(const Rect.fromLTRB(397, 1, 399, 299)));
    expect(_box(_tile(marks[1]).bounds), _closeToRect(group), reason: 'no room taken for a name');

    // 95 to 5 in 300 by 400: the small group is a strip 20 pixels high.
    const Size tall = Size(300, 400);
    await tester.pumpWidget(
      host(
        _treemap(ChartData.fromValues(<double>[95, 5]), controller: controller, groups: groups),
        size: tall,
      ),
    );
    texts = _texts(tester);
    expect(texts, hasLength(1));
    marks = _marks(controller);
    group = _box(_tile(marks[1]).groupBounds.single, tall);
    expect(group, _closeToRect(const Rect.fromLTRB(3, 383, 297, 397)));
    expect(_box(_tile(marks[1]).bounds, tall), _closeToRect(group));

    // A group without a name has none to write, and no room is kept for it:
    // the two rows are in the one group named ''.
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[1, 1]),
          controller: controller,
          groups: const <List<String>>[
            <String>[''],
            <String>[''],
          ],
        ),
      ),
    );
    expect(_texts(tester), isEmpty);
    marks = _marks(controller);
    expect(
      _box(_tile(marks[0]).groupBounds.single),
      _closeToRect(_box(_tile(marks[0]).bounds).expandToInclude(_box(_tile(marks[1]).bounds))),
    );
    expect(_tile(marks[1]).groupBounds, _tile(marks[0]).groupBounds);
  });

  testWidgets('groups nest, and rows can be at different depths', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[4, 2, 2, 1, 3]),
          controller: controller,
          groups: const <List<String>>[
            <String>['A', 'x'],
            <String>['A', 'y'],
            <String>['A'],
            <String>['B'],
            <String>[],
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final List<ChartHit> marks = _marks(controller);
    expect(marks, hasLength(5));
    final List<ChartTreemapTile> tiles = <ChartTreemapTile>[
      for (final ChartHit mark in marks) _tile(mark),
    ];
    expect(tiles[0].groups, <String>['A', 'x']);
    expect(tiles[1].groups, <String>['A', 'y']);
    expect(tiles[2].groups, <String>['A']);
    expect(tiles[3].groups, <String>['B']);
    expect(tiles[4].groups, isEmpty);
    expect(tiles[4].groupBounds, isEmpty);
    bool inside(ChartDataBounds inner, ChartDataBounds outer) =>
        inner.x!.min >= outer.x!.min - 1e-9 &&
        inner.x!.max <= outer.x!.max + 1e-9 &&
        inner.y!.min >= outer.y!.min - 1e-9 &&
        inner.y!.max <= outer.y!.max + 1e-9;
    for (final ChartTreemapTile tile in tiles) {
      expect(tile.groupBounds, hasLength(tile.groups.length));
      ChartDataBounds inner = tile.bounds;
      for (final ChartDataBounds outer in tile.groupBounds.reversed) {
        expect(inside(inner, outer), isTrue, reason: '$tile lies in its groups');
        inner = outer;
      }
    }
    // Rows of one group report the same rectangle for it.
    expect(tiles[0].groupBounds.first, tiles[1].groupBounds.first);
    expect(tiles[0].groupBounds.first, tiles[2].groupBounds.single);
    expect(tiles[0].groupBounds.last, isNot(tiles[1].groupBounds.last));
    // A is 8 of the 12, and its three parts share what its name leaves.
    final Rect a = _box(tiles[0].groupBounds.first);
    expect(a.width * a.height, closeTo(400 * 300 * 8 / 12, 6 * (400 + 300)));
    // The tile in no group is as large as its value: nothing is taken off.
    final Rect free = _box(tiles[4].bounds);
    expect(free.width * free.height, closeTo(400 * 300 * 3 / 12, 1e-6));
    // The names: A, B, x and y each have room for one.
    expect(_texts(tester), hasLength(4));
  });

  testWidgets('a zoom magnifies the tiles; a new size or new data arranges them again', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final ChartData data = ChartData.fromValues(<double>[6, 6, 4, 3, 2, 2, 1]);
    Widget chart() => _treemap(
      data,
      controller: controller,
      groups: const <List<String>>[
        <String>['A'],
        <String>['A'],
        <String>['A'],
        <String>['B'],
        <String>['B'],
        <String>['B'],
        <String>['B'],
      ],
    );
    Map<int, ChartTreemapTile> tiles() => <int, ChartTreemapTile>{
      for (final ChartHit mark in _marks(controller)) mark.index!: _tile(mark),
    };
    await tester.pumpWidget(host(chart()));
    final Map<int, ChartTreemapTile> before = tiles();
    final Map<int, Rect> drawn = <int, Rect>{
      for (final ChartHit mark in _marks(controller)) mark.index!: mark.rect!,
    };
    expect(before, hasLength(7));

    // Twice as large around the middle.
    controller.x.jumpTo(0.25, 0.75);
    controller.y.jumpTo(0.25, 0.75);
    await tester.pump();
    final List<ChartHit> zoomed = _marks(controller);
    expect(zoomed, isNotEmpty);
    for (final ChartHit mark in zoomed) {
      expect(_tile(mark), before[mark.index], reason: 'tile ${mark.index} keeps its place');
      // Twice the size, give or take the pixel each edge is rounded by.
      final ChartDataBounds bounds = _tile(mark).bounds;
      expect(mark.rect!.width, closeTo(bounds.x!.span * 400 * 2, 1.01));
      expect(mark.rect!.height, closeTo(bounds.y!.span * 300 * 2, 1.01));
      expect(mark.rect!.width, greaterThan(drawn[mark.index]!.width * 1.9));
    }
    // A tile out of view is not among the marks.
    expect(zoomed.length, lessThan(7));

    // The same widget again changes nothing.
    await tester.pumpWidget(host(chart()));
    for (final ChartHit mark in _marks(controller)) {
      expect(_tile(mark), before[mark.index]);
    }

    controller.x.resetToAuto();
    controller.y.resetToAuto();
    await tester.pumpWidget(host(chart(), size: const Size(300, 400)));
    final Map<int, ChartTreemapTile> resized = tiles();
    expect(resized, hasLength(7));
    expect(resized[0]!.bounds, isNot(before[0]!.bounds));

    await tester.pumpWidget(host(chart()));
    expect(tiles(), before);
    data.setValue(6, 30);
    await tester.pump();
    final Map<int, ChartTreemapTile> changed = tiles();
    expect(changed[6]!.value, 30);
    expect(changed[6]!.bounds, isNot(before[6]!.bounds));
    expect(changed[0]!.bounds, isNot(before[0]!.bounds));
  });

  testWidgets('without groups a tile has the colour of its value', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      _treemap(_four(), controller: controller),
    );
    int at(int row) => pixel(_fourCentres[row].dx.round(), _fourCentres[row].dy.round());
    int red(int argb) => (argb >> 16) & 0xFF;
    // From the first colour for the smallest to the last for the largest.
    expect(at(0), _red.toARGB32());
    expect(at(3), _blue.toARGB32());
    expect(red(at(1)), closeTo(170, 4));
    expect(red(at(2)), closeTo(85, 4));
    // Without a gap the tiles touch, and fill the plot to its edges.
    expect(pixel(0, 0), _red.toARGB32());
    expect(pixel(159, 299), _red.toARGB32());
    expect(pixel(160, 149), at(1));
    expect(pixel(160, 150), at(2));
    expect(pixel(319, 299), at(2));
    expect(pixel(320, 299), _blue.toARGB32());
    expect(pixel(399, 299), _blue.toARGB32());
    // What is drawn is what the marks say.
    for (final ChartHit mark in _marks(controller)) {
      expect(at(mark.index!), mark.color!.toARGB32());
    }

    // In steps: two bands from 1 to 4.
    pixel = await renderPixels(tester, _treemap(_four(), steps: 2));
    expect(at(0), _red.toARGB32());
    expect(at(1), _red.toARGB32());
    expect(at(2), _blue.toARGB32());
    expect(at(3), _blue.toARGB32());

    // min and max say which values the ends stand for.
    pixel = await renderPixels(tester, _treemap(_four(), min: 3, max: 3.5));
    expect(at(0), _red.toARGB32());
    expect(at(1), _blue.toARGB32());
    expect(at(3), _blue.toARGB32());

    // One colour for one tile, the usual one for the others.
    pixel = await renderPixels(
      tester,
      _treemap(_four(), colorOf: (int row, double value) => row == 1 ? _green : null),
    );
    expect(at(0), _red.toARGB32());
    expect(at(1), _green.toARGB32());
    expect(at(3), _blue.toARGB32());
  });

  testWidgets('a colour column colours the tiles, with groups too', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    ChartData data() => ChartData.fromRows(<List<double>>[
      <double>[4, -5],
      <double>[3, 5],
      <double>[2, 0],
      <double>[1, double.nan],
      // No tile, so its value is not one of those the colours stand for.
      <double>[0, 100],
    ]);
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      _treemap(data(), controller: controller, colorColumn: 1),
    );
    int at(int row) => pixel(_fourCentres[row].dx.round(), _fourCentres[row].dy.round());
    expect(at(0), _blue.toARGB32());
    expect(at(1), _red.toARGB32());
    expect((at(2) >> 16) & 0xFF, closeTo(128, 4));
    expect(at(3), _blue.toARGB32(), reason: 'without a value, the first colour');
    expect(_marks(controller)[1].value, 3, reason: 'the value of a tile is its size');

    // The sizes can come from another column.
    pixel = await renderPixels(
      tester,
      _treemap(
        ChartData.fromRows(<List<double>>[
          <double>[9, 4],
          <double>[0, 3],
          <double>[5, 2],
          <double>[9, 1],
        ]),
        column: 1,
        colorColumn: 0,
      ),
    );
    expect(at(0), _red.toARGB32());
    expect(at(1), _blue.toARGB32());
    expect(at(3), _red.toARGB32());

    // In groups, the colour column still decides.
    await renderPixels(
      tester,
      _treemap(
        data(),
        controller: controller,
        colorColumn: 1,
        groups: const <List<String>>[
          <String>['A'],
          <String>['B'],
          <String>['A'],
          <String>['B'],
        ],
      ),
    );
    final int Function(int x, int y) grouped = await capturePixels(tester);
    final List<ChartHit> marks = _marks(controller);
    expect(marks[0].color, _blue);
    expect(marks[1].color, _red);
    for (final ChartHit mark in marks) {
      final Offset centre = mark.rect!.center;
      expect(grouped(centre.dx.round(), centre.dy.round()), mark.color!.toARGB32());
    }
  });

  testWidgets('the tiles of a group have its colour of the palette', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    Widget chart(ChartData data, {ChartTileColor? colorOf}) => ChartTheme(
      data: ChartThemeData.fallback().copyWith(palette: const <Color>[_green, _red]),
      child: _treemap(
        data,
        controller: controller,
        colorOf: colorOf,
        groups: const <List<String>>[
          <String>['A', 'inner'],
          <String>['B'],
          <String>['A'],
          <String>['C'],
          <String>[],
        ],
      ),
    );
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      chart(ChartData.fromValues(<double>[4, 3, 2, 1, 2])),
    );
    List<ChartHit> marks = _marks(controller);
    expect(marks, hasLength(5));
    // A and B take the two colours, C the first again; a tile in no group
    // has the colour of the series, which is the last of `colors`.
    expect(marks[0].color, _green);
    expect(marks[1].color, _red);
    expect(marks[2].color, _green);
    expect(marks[3].color, _green);
    expect(marks[4].color, _red);
    for (final ChartHit mark in marks) {
      final Offset centre = mark.rect!.center;
      expect(pixel(centre.dx.round(), centre.dy.round()), mark.color!.toARGB32());
    }

    // A group keeps its colour when the one before it loses its tiles.
    pixel = await renderPixels(tester, chart(ChartData.fromValues(<double>[0, 3, 0, 1, 2])));
    marks = _marks(controller);
    expect(<int?>[for (final ChartHit mark in marks) mark.index], <int>[1, 3, 4]);
    expect(marks[0].color, _red);
    expect(marks[1].color, _green);

    // colorOf comes first here too.
    pixel = await renderPixels(
      tester,
      chart(
        ChartData.fromValues(<double>[4, 3, 2, 1, 2]),
        colorOf: (int row, double value) => value == 3 ? _blue : null,
      ),
    );
    marks = _marks(controller);
    expect(marks[1].color, _blue);
    expect(marks[0].color, _green);
    final Offset centre = marks[1].rect!.center;
    expect(pixel(centre.dx.round(), centre.dy.round()), _blue.toARGB32());
  });

  test('colorFor reads a value off the colours', () {
    final ChartData data = ChartData.fromValues(<double>[0, 10, 5, -3]);
    TreemapSeriesPainter painter = _painter(data);
    // The values of the tiles: 5 and 10.
    expect(painter.colorFor(5), _blue);
    expect(painter.colorFor(10), _red);
    expect(painter.colorFor(0), _blue);
    expect(painter.colorFor(7.5)!.r, closeTo(0.5, 0.02));
    expect(painter.colorFor(double.nan), isNull);

    painter = _painter(data, min: 0, max: 20);
    expect(painter.colorFor(0), _blue);
    expect(painter.colorFor(10)!.r, closeTo(0.5, 0.02));
    expect(painter.colorFor(30), _red);

    painter = _painter(data, min: 0, steps: 5);
    expect(painter.colorFor(0), painter.colorFor(1.9));
    expect(painter.colorFor(2), isNot(painter.colorFor(1.9)));

    // A new value moves the range.
    painter = _painter(data);
    data.setValue(0, 30);
    expect(painter.colorFor(10), isNot(_red));
    expect(painter.colorFor(30), _red);

    // By group there is no value to read, and without a tile none to
    // compare with.
    expect(
      _painter(
        data,
        groups: const <List<String>>[
          <String>['A'],
        ],
      ).colorFor(5),
      isNull,
    );
    expect(_painter(ChartData()).colorFor(1), isNull);
    // One value has the colour in the middle.
    expect(_painter(ChartData.fromValues(<double>[3])).colorFor(3)!.r, closeTo(0.5, 0.02));
  });

  testWidgets('a legend shows the groups, or the colours with their values', (
    WidgetTester tester,
  ) async {
    List<String?> labels(TreemapSeriesPainter painter) => <String?>[
      for (final ChartSeriesEntry entry in painter.entries) entry.label,
    ];
    // By value: as a heatmap does.
    final ChartData data = ChartData.fromValues(<double>[0, 10, 2, 5]);
    TreemapSeriesPainter painter = _painter(data, min: 0, steps: 5);
    expect(labels(painter), <String>['0 – 2', '2 – 4', '4 – 6', '6 – 8', '8 – 10']);
    expect(painter.entries.first.color, _blue);
    expect(painter.entries.last.color, _red);
    expect(painter.entries[2].color, painter.colorFor(5));
    painter = _painter(data, min: 0);
    expect(labels(painter), <String>['0.0', '2.5', '5.0', '7.5', '10.0']);
    // The values of the tiles alone: 2, 5 and 10.
    expect(labels(_painter(data)), <String>['2', '4', '6', '8', '10']);
    expect(
      labels(_painter(data, min: 0, steps: 2, format: (double value) => '${value.round()} kg')),
      <String>['0 kg – 5 kg', '5 kg – 10 kg'],
    );
    expect(labels(_painter(ChartData.fromValues(<double>[3, 3]))), <String>['3']);

    // By group: an entry for each outermost group, in the order of the data.
    const List<List<String>> groups = <List<String>>[
      <String>['Empty'],
      <String>['A', 'x'],
      <String>['B'],
      <String>['A'],
      <String>[],
    ];
    painter = _painter(ChartData.fromValues(<double>[0, 10, 2, 5, 1]), groups: groups);
    expect(labels(painter), <String>['Empty', 'A', 'B']);
    expect(
      <Color>[for (final ChartSeriesEntry entry in painter.entries) entry.color],
      <Color>[_green, _red, _blue],
    );
    expect(
      <bool>[for (final ChartSeriesEntry entry in painter.entries) entry.visible],
      <bool>[false, true, true],
    );
    // A colour column takes the legend back.
    expect(
      labels(
        _painter(ChartData.fromValues(<double>[0, 10, 2, 5, 1]), groups: groups, colorColumn: 0),
      ),
      <String>['1.0', '3.3', '5.5', '7.8', '10.0'],
    );

    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[0, 10, 2, 5, 1]),
          groups: groups,
          bottom: const <Widget>[ChartLegend()],
        ),
      ),
    );
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Empty'), findsOneWidget);
    expect(find.text('Map'), findsNothing, reason: 'the groups stand for the series');

    await tester.pumpWidget(
      host(_treemap(data, min: 0, steps: 5, bottom: const <Widget>[ChartLegend()])),
    );
    expect(find.text('4 – 6'), findsOneWidget);
    expect(find.text('8 – 10'), findsOneWidget);
  });

  testWidgets('the tile under the pointer answers a position', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          _four(),
          controller: controller,
          gap: 1,
          labels: const <String>['four', 'three', 'two'],
        ),
      ),
    );
    List<ChartHit> at(Offset position, {double maxDistance = double.infinity}) =>
        controller.hitTest(position, mode: ChartHitMode.nearest, maxDistance: maxDistance);

    final ChartHit hit = at(const Offset(250, 200)).single;
    expect(hit.index, 2);
    expect(hit.value, 2);
    expect(hit.label, 'two');
    expect(hit.x, closeTo(0.6, 1e-9));
    expect(hit.y, closeTo(0.25, 1e-9));
    // A gap of one pixel is taken off the far side.
    expect(hit.rect, const Rect.fromLTRB(160, 150, 319, 299));
    expect(hit.position, const Offset(239.5, 150));
    expect(hit.distance, 0);
    expect(hit.color, at(const Offset(250, 200)).single.color);
    expect(hit.series!.label, 'Map');
    final ChartTreemapTile tile = _tile(hit);
    expect(tile.index, 2);
    expect(tile.label, 'two');
    expect(tile.value, 2);
    expect(_box(tile.bounds), _closeToRect(const Rect.fromLTRB(160, 150, 320, 300)));

    expect(at(const Offset(10, 10)).single.index, 0);
    expect(at(const Offset(10, 10)).single.label, 'four');
    expect(at(const Offset(399, 299 - 1)).single.index, 3);
    expect(at(const Offset(399, 299 - 1)).single.label, isNull, reason: 'a row without a name');
    // In the gap, the tile beside it is half a pixel away.
    expect(at(const Offset(319.5, 200)).single.distance, closeTo(0.5, 1e-9));
    expect(at(const Offset(319.5, 200), maxDistance: 0.25), isEmpty);
    // Beside the treemap, the nearest tile.
    final ChartHit beside = at(const Offset(-20, 100)).single;
    expect(beside.index, 0);
    expect(beside.distance, 20);
    // A tile is picked by position: there is not one at an x, or at a y.
    expect(controller.hitTest(const Offset(250, 200)), isEmpty);
    expect(controller.hitTest(const Offset(250, 200), mode: ChartHitMode.nearestY), isEmpty);
  });

  testWidgets('a hit says which groups its tile is in, and under a name the tile below answers', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[4, 4, 4, 4]),
          controller: controller,
          groups: const <List<String>>[
            <String>['A'],
            <String>['A'],
            <String>['B'],
            <String>['B'],
          ],
        ),
      ),
    );
    List<ChartHit> at(Offset position, {double maxDistance = double.infinity}) =>
        controller.hitTest(position, mode: ChartHitMode.nearest, maxDistance: maxDistance);
    final ChartHit inside = at(const Offset(300, 200)).single;
    expect(inside.index, 3);
    expect(inside.distance, 0);
    expect(_tile(inside).groups, <String>['B']);
    expect(
      _box(_tile(inside).groupBounds.single),
      _closeToRect(const Rect.fromLTRB(203, 3, 397, 297)),
    );
    // The name of B is above its first tile, which starts at 17.
    final ChartHit name = at(const Offset(300, 10)).single;
    expect(name.index, 2);
    expect(name.distance, closeTo(7, 1e-9));
    expect(at(const Offset(300, 10), maxDistance: 5), isEmpty);
    // Between the groups, the nearer one.
    expect(at(const Offset(199, 100)).single.index, 0);
    expect(at(const Offset(202, 100)).single.index, 2);
  });

  testWidgets('ChartCrosshair.point and a tooltip show the tile under the pointer', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      host(
        _treemap(
          _four(),
          labels: const <String>['four', 'three', 'two', 'one'],
          more: const <Widget>[ChartCrosshair.point(), ChartTooltip()],
        ),
      ),
    );
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(250, 200)));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('two: '), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.sendEventToBinding(mouse.hover(const Offset(20, 20)));
    await tester.pump();
    expect(find.text('four: '), findsOneWidget);
    expect(find.text('two: '), findsNothing);
  });

  testWidgets('a tile has its name and its value, as many lines as fit', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          _four(),
          controller: controller,
          tileLabel: null,
          labels: const <String>['Tea', 'Coffee', 'Milk'],
          format: (double value) => '$value kg',
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    // Four pixels in from the left and the top; the value on a line below.
    expect(_texts(tester), <Matcher>[
      _closeToRect(const Rect.fromLTWH(4, 4, 30, 10)),
      _closeToRect(const Rect.fromLTWH(4, 14, 60, 10)),
      _closeToRect(const Rect.fromLTWH(164, 4, 60, 10)),
      _closeToRect(const Rect.fromLTWH(164, 14, 60, 10)),
      _closeToRect(const Rect.fromLTWH(164, 154, 40, 10)),
      _closeToRect(const Rect.fromLTWH(164, 164, 60, 10)),
      // A row without a name has its value alone.
      _closeToRect(const Rect.fromLTWH(324, 154, 60, 10)),
    ]);

    // Without a format, the value as a tick is written.
    await tester.pumpWidget(host(_treemap(_four(), tileLabel: null)));
    expect(_texts(tester).first, _closeToRect(const Rect.fromLTWH(4, 4, 10, 10)));

    // A plot 100 by 40: the 4 is a square of 40, the 3 stands beside it 30
    // wide, and the 2 and the 1 share the last 30 pixels, 27 and 13 high.
    // As many lines as fit below the padding: two, two, one, and in a tile
    // too low for the padding one line in its middle.
    await tester.pumpWidget(
      host(
        _treemap(
          _four(),
          controller: controller,
          tileLabel: null,
          labels: const <String>['A', 'B', 'C', 'D'],
        ),
        size: const Size(100, 40),
      ),
    );
    expect(
      <Rect?>[for (final ChartHit mark in _marks(controller)) mark.rect],
      const <Rect>[
        Rect.fromLTRB(0, 0, 40, 40),
        Rect.fromLTRB(40, 0, 70, 40),
        Rect.fromLTRB(70, 0, 100, 27),
        Rect.fromLTRB(70, 27, 100, 40),
      ],
    );
    expect(_texts(tester), <Matcher>[
      _closeToRect(const Rect.fromLTWH(4, 4, 10, 10)),
      _closeToRect(const Rect.fromLTWH(4, 14, 10, 10)),
      _closeToRect(const Rect.fromLTWH(44, 4, 10, 10)),
      _closeToRect(const Rect.fromLTWH(44, 14, 10, 10)),
      _closeToRect(const Rect.fromLTWH(74, 4, 10, 10)),
      _closeToRect(const Rect.fromLTWH(74, 28.5, 10, 10)),
    ]);

    // A tile narrower than 24 pixels has none: 9 and 1 in 100 by 40 leave
    // the 1 a strip of 10.
    await tester.pumpWidget(
      host(
        _treemap(
          ChartData.fromValues(<double>[9, 1]),
          controller: controller,
          tileLabel: null,
          labels: const <String>['A', 'B'],
        ),
        size: const Size(100, 40),
      ),
    );
    expect(_marks(controller)[1].rect, const Rect.fromLTRB(90, 0, 100, 40));
    expect(_texts(tester), <Matcher>[
      _closeToRect(const Rect.fromLTWH(4, 4, 10, 10)),
      _closeToRect(const Rect.fromLTWH(4, 14, 10, 10)),
    ]);

    // Too low for the padding, a line stands in the middle; lower than a
    // line, there is none.
    await tester.pumpWidget(
      host(_treemap(ChartData.fromValues(<double>[1]), tileLabel: null), size: const Size(100, 14)),
    );
    expect(_texts(tester).single, _closeToRect(const Rect.fromLTWH(4, 2, 10, 10)));
    await tester.pumpWidget(
      host(_treemap(ChartData.fromValues(<double>[1]), tileLabel: null), size: const Size(100, 11)),
    );
    expect(_texts(tester).single, _closeToRect(const Rect.fromLTWH(4, 0.5, 10, 10)));
    await tester.pumpWidget(
      host(_treemap(ChartData.fromValues(<double>[1]), tileLabel: null), size: const Size(100, 9)),
    );
    expect(_texts(tester), isEmpty);
  });

  testWidgets('tileLabel writes the text of a tile, and a line too wide is cut short', (
    WidgetTester tester,
  ) async {
    final List<ChartHit> asked = <ChartHit>[];
    Widget chart(String? Function(ChartHit tile) label) => _treemap(
      _four(),
      labels: const <String>['Tea', 'Coffee', 'Milk', 'Oats'],
      tileLabel: label,
    );
    await tester.pumpWidget(
      host(
        chart((ChartHit tile) {
          asked.add(tile);
          return switch (tile.index) {
            0 => 'A very long name of a tile\nthat goes on',
            1 => '',
            2 => null,
            _ => '${tile.label}: ${_tile(tile).value.round()}',
          };
        }),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(<int?>{for (final ChartHit tile in asked) tile.index}, <int>{0, 1, 2, 3});
    expect(asked.first.label, 'Tea');
    expect(asked.first.rect, const Rect.fromLTRB(0, 0, 160, 300));
    final List<Rect> texts = _texts(tester);
    // The two lines of the first tile, each cut to the 152 pixels it has,
    // and the one line of the last, which fits: "Oats: 1".
    expect(texts, hasLength(3));
    expect(texts[0].topLeft, const Offset(4, 4));
    expect(texts[0].width, lessThanOrEqualTo(152));
    expect(texts[0].width, greaterThan(100));
    expect(texts[1], _closeToRect(const Rect.fromLTWH(4, 14, 120, 10)));
    expect(texts[2], _closeToRect(const Rect.fromLTWH(324, 154, 70, 10)));

    // Each line of a text is one line: none is wrapped onto the next.
    await tester.pumpWidget(host(chart((ChartHit tile) => 'W' * 40)));
    for (final Rect text in _texts(tester)) {
      expect(text.height, 10);
    }
    expect(_texts(tester), hasLength(4));
  });

  testWidgets('from right to left the texts stand at the right', (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 300,
            child: _treemap(
              ChartData.fromValues(<double>[4, 4, 4, 4]),
              tileLabel: (ChartHit tile) => 'ab',
              groups: const <List<String>>[
                <String>['A'],
                <String>['A'],
                <String>['B'],
                <String>['B'],
              ],
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    final List<Rect> texts = _texts(tester);
    expect(texts, hasLength(6));
    // The chart is mirrored, so the first group, A, is on the right. The
    // names of the groups end a pixel before their right edges.
    expect(texts[0], _closeToRect(const Rect.fromLTWH(386, 5, 10, 10)));
    expect(texts[1], _closeToRect(const Rect.fromLTWH(186, 5, 10, 10)));
    // The texts of the tiles end four pixels before theirs.
    expect(texts[2], _closeToRect(const Rect.fromLTWH(373, 21, 20, 10)));
    expect(texts[3], _closeToRect(const Rect.fromLTWH(373, 161, 20, 10)));
    expect(texts[4], _closeToRect(const Rect.fromLTWH(173, 21, 20, 10)));
  });

  testWidgets('the text of a tile is white on a dark tile and dark on a light one', (
    WidgetTester tester,
  ) async {
    // A text of capital letters is a solid bar in the test font.
    Widget chart({TextStyle? style}) => _treemap(
      ChartData.fromValues(<double>[1, 1]),
      colors: const <Color>[Color(0xFF102040), Color(0xFFF0F0C0)],
      colorOf: (int row, double value) =>
          row == 0 ? const Color(0xFF102040) : const Color(0xFFF0F0C0),
      tileLabel: (ChartHit tile) => 'XXXX',
      labelStyle: style,
    );
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      chart(style: const TextStyle(fontSize: 10, height: 1)),
    );
    // Two tiles of 200 by 300; the text starts 4 pixels in.
    expect(pixel(100, 150), 0xFF102040);
    expect(pixel(10, 9), 0xFFFFFFFF);
    expect(pixel(300, 150), 0xFFF0F0C0);
    expect(pixel(210, 9), 0xFF1F1F1F);

    // A colour in the style is used as it is.
    pixel = await renderPixels(tester, chart(style: _style.copyWith(color: _green)));
    expect(pixel(10, 9), _green.toARGB32());
    expect(pixel(210, 9), _green.toARGB32());
  });

  testWidgets('a gap is whole pixels, and corners can be rounded', (WidgetTester tester) async {
    int Function(int x, int y) pixel = await renderPixels(
      tester,
      _treemap(_four(), gap: 2, steps: 2),
    );
    // One pixel off each side of every tile.
    expect(pixel(0, 150), _white);
    expect(pixel(1, 150), _red.toARGB32());
    expect(pixel(158, 150), _red.toARGB32());
    expect(pixel(159, 150), _white);
    expect(pixel(160, 75), _white);
    expect(pixel(161, 75), _red.toARGB32());
    expect(pixel(240, 149), _white);
    expect(pixel(240, 150), _white);
    expect(pixel(240, 151), _blue.toARGB32());

    pixel = await renderPixels(tester, _treemap(_four(), steps: 2, cornerRadius: 12));
    expect(tester.takeException(), isNull);
    expect(pixel(1, 1), _white, reason: 'the corner is cut');
    expect(pixel(80, 150), _red.toARGB32());
    expect(pixel(12, 1), _red.toARGB32());
  });

  testWidgets('a reversed x scale mirrors the treemap', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(
        _treemap(
          _four(),
          controller: controller,
          x: const LinearScale(reversed: true),
          tileLabel: (ChartHit tile) => 'ab',
        ),
      ),
    );
    final List<ChartHit> marks = _marks(controller);
    expect(marks[0].rect, const Rect.fromLTRB(240, 0, 400, 300));
    expect(marks[1].rect, const Rect.fromLTRB(0, 0, 240, 150));
    expect(marks[3].rect, const Rect.fromLTRB(0, 150, 80, 300));
    expect(controller.hitTest(const Offset(390, 10), mode: ChartHitMode.nearest).single.index, 0);
    // The text keeps its side of the tile: the reading direction decides it.
    expect(_texts(tester).first, _closeToRect(const Rect.fromLTWH(244, 4, 20, 10)));
  });

  testWidgets('a hidden treemap is not drawn and not hit', (WidgetTester tester) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final int Function(int x, int y) pixel = await renderPixels(
      tester,
      _treemap(_four(), controller: controller, visible: false),
    );
    expect(pixel(80, 150), _white);
    expect(controller.hitTest(const Offset(80, 150), mode: ChartHitMode.nearest), isEmpty);
    expect(controller.series.single.label, 'Map', reason: 'still listed, for a legend');
  });

  testWidgets('new groups, labels or colours of the same data are shown', (
    WidgetTester tester,
  ) async {
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    final ChartData data = ChartData.fromValues(<double>[4, 4, 4, 4]);
    Widget chart(List<List<String>>? groups) => _treemap(
      data,
      controller: controller,
      groups: groups,
      tileLabel: null,
      labels: const <String>['a', 'b', 'c', 'd'],
    );
    await tester.pumpWidget(host(chart(null)));
    expect(_tile(_marks(controller)[0]).groups, isEmpty);
    expect(_texts(tester), hasLength(8));

    List<List<String>> groups() => <List<String>>[
      <String>['A'],
      <String>['A'],
      <String>['B'],
      <String>['B'],
    ];
    await tester.pumpWidget(host(chart(groups())));
    final ChartTreemapTile first = _tile(_marks(controller)[0]);
    expect(first.groups, <String>['A']);
    expect(_texts(tester), hasLength(10));
    // An equal list of groups, made again, is the same arrangement.
    await tester.pumpWidget(host(chart(groups())));
    expect(_tile(_marks(controller)[0]), first);
    // Another one is not.
    await tester.pumpWidget(
      host(
        chart(const <List<String>>[
          <String>['A'],
          <String>['B'],
          <String>['B'],
          <String>['B'],
        ]),
      ),
    );
    expect(_tile(_marks(controller)[1]).groups, <String>['B']);
    expect(_tile(_marks(controller)[0]).bounds, isNot(first.bounds));
  });

  testWidgets('a small plot and five thousand tiles are drawn without a problem', (
    WidgetTester tester,
  ) async {
    final math.Random random = math.Random(3);
    final ChartController controller = ChartController();
    addTearDown(controller.dispose);
    for (final Size size in const <Size>[Size(120, 80), Size(400, 300), Size(3, 2), Size(0, 0)]) {
      await tester.pumpWidget(
        host(
          _treemap(
            ChartData.fromValues(<double>[6, 6, 4, 3, 2, 2, 1]),
            tileLabel: null,
            gap: 1,
            cornerRadius: 3,
            labels: const <String>['One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven'],
            groups: const <List<String>>[
              <String>['North', 'Left'],
              <String>['North', 'Right'],
              <String>['South'],
              <String>['South'],
              <String>['East', 'A', 'B', 'C'],
              <String>['East', 'A', 'B', 'C'],
              <String>[],
            ],
            more: const <Widget>[ChartCrosshair.point(), ChartTooltip(), ChartDataLabels()],
            bottom: const <Widget>[ChartLegend()],
          ),
          size: size,
        ),
      );
      expect(tester.takeException(), isNull, reason: 'at $size');
    }

    final List<double> values = <double>[
      for (int i = 0; i < 5000; i++) random.nextDouble() * random.nextDouble() * 100,
    ];
    final List<String> names = <String>[for (int i = 0; i < 5000; i++) 'Tile $i'];
    for (final List<List<String>>? groups in <List<List<String>>?>[
      null,
      <List<String>>[
        for (int i = 0; i < 5000; i++) <String>['Group ${i % 50}', 'Part ${i % 7}'],
      ],
    ]) {
      await tester.pumpWidget(
        host(
          _treemap(
            ChartData.fromValues(values),
            controller: controller,
            tileLabel: null,
            gap: 1,
            labels: names,
            groups: groups,
            more: const <Widget>[ChartCrosshair.point(), ChartTooltip(), ChartPanZoom()],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_marks(controller).length, greaterThan(4000));
      expect(controller.hitTest(const Offset(200, 150), mode: ChartHitMode.nearest), hasLength(1));
      controller.x.jumpTo(0.4, 0.5);
      controller.y.jumpTo(0.4, 0.5);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_marks(controller).length, lessThan(1000));
      controller.x.resetToAuto();
      controller.y.resetToAuto();
      await tester.pump();
    }

    // Values too large to add up leave nothing to share the plot by.
    await tester.pumpWidget(
      host(_treemap(ChartData.fromValues(<double>[1e308, 1e308, 1e308]), tileLabel: null)),
    );
    expect(tester.takeException(), isNull);
  });
}
