import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

const _bands = BandScale(range: FixedRange(-0.5, 3.5), limits: ChartLimits());
const _values = LinearScale(range: FixedRange(0, 10));
const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

List<ChartHit> marks(ChartController c, [int series = 0]) {
  final hits = <ChartHit>[];
  c.series[series].visitMarks(c.view!, (hit) {
    hits.add(hit);
    return true;
  });
  return hits;
}

void main() {
  late ChartController c;
  late ChartData a;
  late ChartData b;
  setUp(() {
    c = ChartController();
    a = ChartData.fromValues([3, 5, 4, 2]);
    b = ChartData.fromValues([4, 2, 6, 3]);
  });
  tearDown(() {
    c.dispose();
    a.dispose();
    b.dispose();
  });

  Widget chart(Widget child, {ChartScale x = _bands, ChartScale y = _values}) =>
      Chart(controller: c, x: x, y: y, children: [child]);

  test('a width has value equality and rejects impossible limits', () {
    expect(const BarWidth.fixed(12), const BarWidth(min: 12, max: 12));
    expect(const BarWidth(max: 24), isNot(const BarWidth(max: 32)));
    for (final n in [0.0, -1.0, double.infinity, double.nan]) {
      expect(() => BarWidth.fixed(n), throwsAssertionError);
    }
    expect(() => BarWidth(min: 12, max: 5), throwsAssertionError);
    expect(() => BarWidth(min: -1), throwsAssertionError);
    expect(() => BarWidth(max: double.nan), throwsAssertionError);
    BarSeriesPainter painter(BarWidth? width) => BarSeriesPainter(data: a, width: width);
    expect(painter(const BarWidth.fixed(12)).shouldRepaint(painter(null)), isTrue);
    expect(
      painter(const BarWidth(max: 12)).shouldRepaint(painter(const BarWidth(max: 12))),
      isFalse,
    );
  });

  testWidgets('a fixed width controls paint, hits, labels and lookups on every zoom', (
    tester,
  ) async {
    final pixel = await renderPixels(
      tester,
      chart(BarSeries(data: a, width: const BarWidth.fixed(16), color: _red)),
    );
    expect(pixel(141, 200), 0xFFFFFFFF);
    expect(pixel(142, 200), _red.toARGB32());
    expect(pixel(157, 200), _red.toARGB32());
    expect(pixel(158, 200), 0xFFFFFFFF);
    final hit = c.hitsAt(1).single;
    expect(hit.rect, const Rect.fromLTRB(142, 150, 158, 300));
    expect(hit.position, const Offset(150, 150));
    expect(marks(c)[1].rect, hit.rect);
    expect(c.hitTest(const Offset(160, 200)).single.distance, 2);
    expect(c.hitTest(const Offset(160, 200), maxDistance: 1), isEmpty);
    expect(c.series.single.valueAt(1.07), 5);
    expect(c.series.single.valueAt(1.09), isNull);
    c.x.jumpTo(0, 2);
    await tester.pump();
    expect(c.hitsAt(1).single.rect, const Rect.fromLTRB(192, 150, 208, 300));
    expect(c.series.single.valueAt(1.07), isNull);
    expect(c.series.single.valueAt(0.98), 5);
    final after = await capturePixels(tester);
    expect(after(191, 200), 0xFFFFFFFF);
    expect(after(192, 200), _red.toARGB32());
    a.setValue(1, 8);
    await tester.pump();
    expect(c.hitsAt(1).single.rect, const Rect.fromLTRB(192, 60, 208, 300));
  });

  testWidgets('limits follow the available space and keep the original data range', (tester) async {
    const limits = BarWidth(min: 10, max: 24);
    Future<void> size(double width) => tester.pumpWidget(
      host(
        chart(BarSeries(data: a, widthFactor: 0.5, width: limits)),
        size: Size(width, 300),
      ),
    );
    await size(400);
    final before = c.series.single.bounds()!.x;
    expect(before, const ChartRange(-0.25, 3.25));
    expect(marks(c)[1].rect!.width, 24);
    await size(120);
    expect(marks(c)[1].rect!.width, 15);
    await size(64);
    expect(marks(c)[1].rect!.width, 10);
    expect(c.series.single.bounds()!.x, before);
    expect(marks(c)[1].position.dx, 24);
  });

  testWidgets('a group stays centred around the row, with the gap outside the cap', (tester) async {
    const width = BarWidth(max: 16);
    final first = BarSeries(data: a, label: 'a', color: _red);
    final second = BarSeries(data: b, label: 'b', color: _blue);
    Widget group(BarWidth width, {bool hide = false}) => chart(
      BarGroup(
        width: width,
        gap: 4,
        children: [
          first,
          if (hide) BarSeries(data: b, visible: false) else second,
        ],
      ),
    );
    final pixel = await renderPixels(tester, group(width));
    expect(marks(c).first.rect, const Rect.fromLTRB(32, 210, 48, 300));
    expect(marks(c, 1).first.rect, const Rect.fromLTRB(52, 180, 68, 300));
    expect(pixel(47, 280), _red.toARGB32());
    expect(pixel(48, 280), 0xFFFFFFFF);
    expect(pixel(51, 280), 0xFFFFFFFF);
    expect(pixel(52, 280), _blue.toARGB32());
    expect(pixel(68, 280), 0xFFFFFFFF);
    expect(c.hitsAt(0).map((h) => h.distance), [2, 2]);
    expect(c.hitTest(const Offset(50, 280), mode: ChartHitMode.nearest, maxDistance: 0), isEmpty);
    expect(
      c
          .hitTest(const Offset(35, 280), mode: ChartHitMode.nearest, maxDistance: 0)
          .single
          .series!
          .label,
      'a',
    );
    expect(c.series.first.valueAt(-0.1), 3);
    expect(c.series.first.valueAt(0), isNull);
    c.x.jumpTo(-0.5, 7.5);
    await tester.pump();
    expect(marks(c).first.rect!.width, 16);
    expect(marks(c).first.position.dx, 15);
    c.x.jumpTo(-0.5, 9.5);
    await tester.pump();
    expect(marks(c).first.rect!.width, 12);
    expect(marks(c).first.position.dx, 12);
    await tester.pumpWidget(host(group(const BarWidth.fixed(8))));
    expect(marks(c).first.rect!.width, 8);
    expect(marks(c).first.position.dx, 14);
    await tester.pumpWidget(host(group(width, hide: true)));
    expect(marks(c).first.position.dx, 20);
    expect(marks(c, 1), isEmpty);
  });

  testWidgets('horizontal, reversed, RTL and offset groups follow the row direction', (
    tester,
  ) async {
    Widget group(Axis axis) => BarGroup(
      width: const BarWidth.fixed(14),
      gap: 6,
      children: [
        BarSeries(data: a, direction: axis, offset: 0.1),
        BarSeries(data: b, direction: axis, offset: 0.1),
      ],
    );
    await tester.pumpWidget(
      host(Directionality(textDirection: TextDirection.rtl, child: chart(group(Axis.vertical)))),
    );
    expect(marks(c).first.rect, rectMoreOrLessEquals(const Rect.fromLTRB(343, 210, 357, 300)));
    expect(marks(c, 1).first.position.dx, closeTo(330, 1e-8));
    await tester.pumpWidget(
      host(
        chart(
          group(Axis.horizontal),
          x: _values,
          y: const BandScale(range: FixedRange(-0.5, 3.5), reversed: true),
        ),
      ),
    );
    final hit = c.hitTest(const Offset(40, 35), mode: ChartHitMode.nearestY, maxDistance: 0).single;
    expect(hit.rect, rectMoreOrLessEquals(const Rect.fromLTRB(0, 28, 120, 42)));
    expect(hit.position.dy, 35);
    expect(hit.argument, 0);
    expect(marks(c, 1).first.position.dy, 55);
    expect(c.series.first.valueAt(1), isNull);
  });

  testWidgets('stack layers share the same width, even in a group', (tester) async {
    final layers = ChartData.stacked([a, b], percent: true);
    await tester.pumpWidget(
      host(
        chart(
          BarGroup(
            width: const BarWidth.fixed(12),
            gap: 4,
            children: [
              ChartStack(
                children: [for (final layer in layers) BarSeries(data: layer, baseColumn: 1)],
              ),
              BarSeries(data: b),
            ],
          ),
          y: const LinearScale(range: FixedRange(0, 100)),
        ),
      ),
    );
    final lower = marks(c)[1];
    final upper = marks(c, 1)[1];
    expect(lower.rect!.width, 12);
    expect(upper.rect!.left, lower.rect!.left);
    expect(upper.rect!.bottom, lower.rect!.top);
    expect(upper.share!.value, 2);
    expect(marks(c, 2)[1].rect!.left - lower.rect!.right, 4);
  });

  testWidgets('a wide bar can enter through either edge with its centre outside', (tester) async {
    final data = ChartData.fromXY([-0.1, 2, 4.1], [8, 2, 7]);
    final pixel = await renderPixels(
      tester,
      chart(
        BarSeries(data: data, width: const BarWidth.fixed(40), step: 0.1, color: _blue),
        x: const LinearScale(range: FixedRange(0, 4)),
      ),
    );
    expect(pixel(4, 200), _blue.toARGB32());
    expect(pixel(395, 200), _blue.toARGB32());
    expect(marks(c).map((h) => h.index), [0, 1, 2]);
    expect(c.series.first.bounds(xWindow: const ChartRange(0, 4))!.y, const ChartRange(0, 8));
    expect(c.series.first.bounds(xWindow: const ChartRange(0.2, 3.8))!.y, const ChartRange(0, 2));
    expect(c.hitTest(const Offset(5, 200), maxDistance: 0).single.index, 0);
  });

  testWidgets('a point hits the visible bar when rows overlap', (tester) async {
    final data = ChartData.fromValues([8, 2]);
    addTearDown(data.dispose);
    await tester.pumpWidget(
      host(
        chart(
          BarSeries(data: data, width: const BarWidth.fixed(240)),
          x: const BandScale(range: FixedRange(-0.5, 1.5)),
        ),
      ),
    );
    int hit(double x, double y) =>
        c.hitTest(Offset(x, y), mode: ChartHitMode.nearest, maxDistance: 0).single.index!;
    expect(hit(210, 100), 0);
    expect(hit(190, 270), 1);
    expect(hit(170, 270), 0);
  });

  testWidgets('overlapping bars with repeated colours paint in row order', (tester) async {
    final pixel = await renderPixels(
      tester,
      chart(
        BarSeries(
          data: a,
          width: const BarWidth(min: 140),
          colorOf: (i, x, y) => i.isEven ? _red : _blue,
        ),
      ),
    );
    expect(pixel(170, 250), _blue.toARGB32());
    expect(pixel(190, 250), _red.toARGB32());
    expect(
      c.hitTest(const Offset(190, 250), mode: ChartHitMode.nearest, maxDistance: 0).single.index,
      2,
    );
  });

  testWidgets('a minimum on a log scale keeps a finite slot when one edge crosses zero', (
    tester,
  ) async {
    final data = ChartData.fromXY([1, 10, 100], [3, 5, 7]);
    addTearDown(data.dispose);
    await tester.pumpWidget(
      host(
        chart(
          BarSeries(data: data, width: const BarWidth(min: 12)),
          x: const LogScale(range: FixedRange(1, 100)),
        ),
      ),
    );
    final rects = marks(c).map((mark) => mark.rect!).toList();
    expect(rects, hasLength(3));
    expect(rects.first.center.dx, closeTo(0, 0.001));
    expect(rects.first.width, inInclusiveRange(12, 400));
    expect(rects.last.width, 12);
  });

  testWidgets('a fixed width survives tiny steps and a logarithmic row scale', (tester) async {
    final data = ChartData.fromXY([1, 10, 100], [3, 5, 7]);
    final pixel = await renderPixels(
      tester,
      chart(
        BarSeries(data: data, step: 0.001, width: const BarWidth.fixed(18), color: _red),
        x: const LogScale(range: FixedRange(1, 100)),
      ),
    );
    expect(pixel(192, 250), _red.toARGB32());
    expect(pixel(190, 250), 0xFFFFFFFF);
    expect(marks(c)[1].rect, rectMoreOrLessEquals(const Rect.fromLTRB(191, 150, 209, 300)));
    expect(c.hitsAt(5).single.index, 1);
    expect(c.hitsAt(10).single.rect!.width, 18);
  });

  testWidgets('timeline tasks keep their own span and share a fixed lane thickness', (
    tester,
  ) async {
    final tasks = ChartData(valueColumns: 2)
      ..addRows(
        [1, 1],
        [
          [4, 9],
          [1, 6],
        ],
      );
    await tester.pumpWidget(
      host(
        chart(
          BarSeries(
            data: tasks,
            direction: Axis.horizontal,
            baseColumn: 1,
            roundBase: true,
            width: const BarWidth.fixed(18),
          ),
          x: _values,
          y: _bands,
        ),
      ),
    );
    final hit = c
        .hitTest(const Offset(280, 187.5), mode: ChartHitMode.nearest, maxDistance: 0)
        .single;
    expect(hit.index, 1);
    expect(hit.rect, const Rect.fromLTRB(240, 178.5, 360, 196.5));
    expect(c.hitTest(const Offset(280, 199), mode: ChartHitMode.nearest, maxDistance: 0), isEmpty);
  });
}
