import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';
import 'package:plot_twist_example/demos/a18_accessibility.dart';
import 'package:plot_twist_example/demos/a19_transitions.dart';
import 'package:plot_twist_example/demos/a21_polar.dart';
import 'package:plot_twist_example/demos/a24_sparklines.dart';
import 'package:plot_twist_example/demos/a26_candlesticks.dart';
import 'package:plot_twist_example/demos/a27_dials.dart';
import 'package:plot_twist_example/demos/a28_axis_labels.dart';
import 'package:plot_twist_example/demos/a29_heatmaps.dart';
import 'package:plot_twist_example/demos/a30_json_chart.dart';
import 'package:plot_twist_example/demos/a31_treemap.dart';
import 'package:plot_twist_example/demos/a32_timeline.dart';
import 'package:plot_twist_example/demos/a33_locale.dart';
import 'package:plot_twist_example/demos/a35_percent_stack.dart';
import 'package:plot_twist_example/main.dart';
import 'package:plot_twist_example/shared/fake.dart';
import 'package:plot_twist_example/shared/ui.dart';

/// Where screenshots of every demo are written for visual inspection.
final Directory screenshots = Directory('build/screenshots');

Future<void> _loadFonts() async {
  final String fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$fonts/$name').readAsBytes());
  final FontLoader roboto = FontLoader('Roboto')
    ..addFont(read('Roboto-Regular.ttf'))
    ..addFont(read('Roboto-Medium.ttf'))
    ..addFont(read('Roboto-Bold.ttf'));
  final FontLoader icons = FontLoader('MaterialIcons')..addFont(read('MaterialIcons-Regular.otf'));
  await roboto.load();
  await icons.load();
  // The JSON of A30 is set in the platform's fixed-width font. Where this one is at hand, the
  // screenshot shows it; elsewhere the test font draws boxes, which the checks do not look at.
  final File mono = File('/System/Library/Fonts/SFNSMono.ttf');
  if (mono.existsSync()) {
    await (FontLoader(
      'monospace',
    )..addFont(Future<ByteData>.value(ByteData.sublistView(mono.readAsBytesSync())))).load();
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    screenshots.createSync(recursive: true);
  });

  for (final Demo demo in demos) {
    testWidgets('${demo.id} ${demo.title} runs and survives interaction', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(2000, 1400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final GlobalKey shot = GlobalKey();

      await tester.pumpWidget(
        RepaintBoundary(
          key: shot,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
            home: DemoPage(demo: demo),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull, reason: 'while building');
      expect(find.byType(Chart), findsWidgets);

      // Poke it the way a user would: hover, drag across the plot, scroll.
      final Offset centre = tester.getCenter(find.byType(Chart).first);
      final TestPointer mouse = TestPointer(99, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(centre));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: 'while hovering');

      final TestGesture drag = await tester.startGesture(centre + const Offset(40, 0));
      await drag.moveBy(const Offset(-24, 4));
      await drag.moveBy(const Offset(-90, 12));
      await tester.pump();
      await drag.up();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'while dragging');

      await tester.sendEventToBinding(mouse.hover(centre + const Offset(30, -10)));
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -80)));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'while scrolling the wheel');

      final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(shot));
      await tester.runAsync(() async {
        final ui.Image image = await boundary.toImage(pixelRatio: 2);
        final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${screenshots.path}/${demo.id.toLowerCase()}.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
        image.dispose();
      });

      // Dispose the demo and let its timers run out.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull, reason: 'while disposing');
    });
  }

  testWidgets('A18: a screen reader can step through the bars; arrow keys move the focus', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: AccessibilityDemo()),
        ),
      ),
    );
    await tester.pump();
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    final ChartView view = chart.view!;

    expect(find.bySemanticsLabel(RegExp('^Revenue by month')), findsOneWidget);
    for (final String month in months) {
      expect(find.bySemanticsLabel(RegExp('^$month: ')), findsOneWidget);
    }
    // The node covers its bar: March is band 2.
    final Rect march = tester.getRect(find.bySemanticsLabel('Mar: 4.2 thousand'));
    final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
    expect(march.center.dx, moreOrLessEquals(plot.dx + view.x.toPixel(2), epsilon: 0.01));
    expect(
      march.width,
      moreOrLessEquals(view.x.toPixel(2.35) - view.x.toPixel(1.65), epsilon: 0.01),
    );

    // Activating a node focuses its bar, which is what the tooltip follows.
    tester.semantics.tap(find.semantics.byLabel('Mar: 4.2 thousand'));
    await tester.pump();
    expect(chart.focus.value?.x, 2);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(chart.focus.value?.x, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(chart.focus.value?.x, 1);
    semantics.dispose();
  });

  testWidgets('A19: the button lays the bars down, and every bar keeps its label', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final GlobalKey shot = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
          home: const Scaffold(
            body: Padding(padding: EdgeInsets.all(16), child: TransitionsDemo()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    int labels() {
      final TestRecordingCanvas canvas = TestRecordingCanvas();
      tester
          .renderObject(
            find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
          )
          .paint(TestRecordingPaintingContext(canvas), Offset.zero);
      return canvas.invocations
          .where((RecordedInvocation i) => i.invocation.memberName == #drawParagraph)
          .length;
    }

    // Seven columns: the bands run along x and the values up.
    expect(chart.x.range, const ChartRange(-0.5, 6.5));
    expect(chart.hitsAt(2).single.valueAxis, Axis.vertical);
    expect(labels(), 7);

    await tester.tap(find.byIcon(Icons.rotate_90_degrees_cw));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    // The same data, lying: the bands run down y, and the values start at zero on x.
    expect(chart.y.range, const ChartRange(-0.5, 6.5));
    expect(chart.x.range.min, 0);
    final ChartView view = chart.view!;
    expect(view.y.toPixel(0), lessThan(view.y.toPixel(6)), reason: 'the first bar is on top');
    final ChartHit bar = chart
        .hitTest(Offset(10, view.y.toPixel(2)), mode: ChartHitMode.nearestY)
        .single;
    expect(bar.valueAxis, Axis.horizontal);
    expect(bar.index, 2);
    expect(bar.rect!.left, moreOrLessEquals(view.x.toPixel(0), epsilon: 0.01));
    expect(labels(), 7);

    // The transition between periods works lying down too.
    await tester.tap(find.text('Year'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
    expect(chart.y.range, const ChartRange(-0.5, 11.5));
    expect(labels(), 12);

    final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(shot));
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 2);
      final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${screenshots.path}/a19_lying.png').writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
  });

  testWidgets('A21: the legend pulls a slice out, the slider moves the gauge, the radar is hit', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
        home: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: PolarDemo()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    ChartController chartOf(Type series) =>
        ChartScope.of(tester.element(find.byType(series).first)).controller;
    Offset plotOf(Type series) => tester.getTopLeft(
      find.ancestor(of: find.byType(series).first, matching: find.byType(ChartStack)).first,
    );

    // The doughnut: five slices, each with a share and a legend item.
    final ChartController pie = chartOf(PieSeries);
    List<ChartHit> slices() {
      final List<ChartHit> marks = <ChartHit>[];
      pie.series.single.visitMarks(pie.view!, (ChartHit mark) {
        marks.add(mark);
        return true;
      });
      return marks;
    }

    expect(slices().map((ChartHit mark) => mark.label), <String>[
      'Rent',
      'Food',
      'Travel',
      'Savings',
      'Fun',
    ]);
    // Every share stands beside the doughnut, joined to its slice by a line.
    final TestRecordingCanvas labels = TestRecordingCanvas();
    tester
        .renderObject(
          find.descendant(of: find.byType(ChartDataLabels), matching: find.byType(ChartPaint)),
        )
        .paint(TestRecordingPaintingContext(labels), Offset.zero);
    int drawn(Symbol method) => labels.invocations
        .where((RecordedInvocation call) => call.invocation.memberName == method)
        .length;
    expect(drawn(#drawParagraph), 5);
    expect(drawn(#drawPath), 5);

    final Offset before = slices()[1].sector!.center;
    await tester.tap(find.text('Food'));
    await tester.pump();
    expect((slices()[1].sector!.center - before).distance, moreOrLessEquals(8, epsilon: 1e-6));
    expect(slices()[0].sector!.center, before, reason: 'the others stay');

    // Pointing at a slice names it.
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(plotOf(PieSeries) + slices()[0].position));
    await tester.pump();
    expect(find.text('Rent: '), findsOneWidget);

    // The gauge reads 72 and follows the slider.
    final ChartController gauge = chartOf(RadialBarSeries);
    double reading() => gauge.series.single.bounds()!.x!.max;
    expect(find.text('72%'), findsOneWidget);
    expect(reading(), 72);
    final Rect slider = tester.getRect(find.byType(Slider));
    await tester.tapAt(Offset(slider.left + slider.width * 0.25, slider.center.dy));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final int value = int.parse(
      tester.widget<Text>(find.textContaining('%').last).data!.replaceAll('%', ''),
    );
    expect(value, inInclusiveRange(20, 30));
    expect(reading(), moreOrLessEquals(value.toDouble(), epsilon: 0.5));

    // The radar: pointing between the centre and "Range" lists both models.
    final ChartController radar = chartOf(RadarSeries);
    final ChartView view = radar.view!;
    final ChartPolarView circle = ChartPolarScope.of(tester.element(find.byType(RadarSeries).first))
        .resolve(view);
    await tester.sendEventToBinding(mouse.hover(plotOf(RadarSeries) + circle.toPixel(1, 3)));
    await tester.pump();
    expect(find.text('Model A: '), findsOneWidget);
    expect(find.text('Model B: '), findsOneWidget);
    expect(radar.hitsFor(radar.focus.value!).map((ChartHit hit) => hit.value).toSet(), <double>{
      6,
      9,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('A27: a drag turns the dial and stops at its end, the rings read their numbers, '
      'a bar of the rose is hit', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
        home: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: DialsDemo()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    ChartController chartOf(Type layer) =>
        ChartScope.of(tester.element(find.byType(layer).first)).controller;
    Offset plotOf(Type layer) => tester.getTopLeft(
      find.ancestor(of: find.byType(layer).first, matching: find.byType(ChartStack)).first,
    );
    ChartPolarView circleOf(Type layer) =>
        ChartPolarScope.of(tester.element(find.byType(layer).first)).resolve(chartOf(layer).view!);

    // The dial reads 21 °C. Dragging to 26 turns the needle there, in steps
    // of half a degree.
    expect(find.text('21.0 °C'), findsOneWidget);
    final ChartPolarView dial = circleOf(ChartPolarDrag);
    Offset at(double degrees) =>
        plotOf(ChartPolarDrag) + dial.pointAt(dial.angleOf(degrees), dial.radius * 0.6);
    final TestGesture drag = await tester.startGesture(at(21), kind: PointerDeviceKind.mouse);
    await drag.moveTo(at(23.2));
    await drag.moveTo(at(26.1));
    await tester.pump();
    expect(find.text('26.0 °C'), findsOneWidget);
    expect(tester.widget<ChartNeedle>(find.byType(ChartNeedle)).value, 26);
    // Past the end of the scale, through the empty part of the dial and on
    // to where the scale starts: the needle stays at 30.
    await drag.moveTo(at(29.5));
    await drag.moveTo(plotOf(ChartPolarDrag) + dial.center + Offset(20, dial.radius * 0.6));
    await drag.moveTo(plotOf(ChartPolarDrag) + dial.center + Offset(-20, dial.radius * 0.6));
    await drag.moveTo(at(11));
    await tester.pump();
    expect(find.text('30.0 °C'), findsOneWidget);
    await drag.up();
    // A tap sets it as well.
    await tester.tapAt(at(18));
    await tester.pump();
    expect(find.text('18.0 °C'), findsOneWidget);

    // Three rings, each a series with a name, at 45, 64 and 82 of 100.
    final ChartController rings = chartOf(RadialBarSeries);
    expect(rings.series.map((ChartSeries s) => s.label), <String>['Stand', 'Exercise', 'Move']);
    expect(rings.series.map((ChartSeries s) => s.bounds()!.x!.max), <double>[45, 64, 82]);
    expect(find.text('Exercise'), findsOneWidget, reason: 'the legend');

    // The rose: pointing at the bar of November names the series and its value.
    final ChartPolarView rose = circleOf(RoseSeries);
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(plotOf(RoseSeries) + rose.toPixel(10, 50)));
    await tester.pump();
    expect(find.text('Rain, mm: '), findsOneWidget);
    expect(find.text('96'), findsOneWidget);
    expect(chartOf(RoseSeries).series.single.entries, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A28: hidden by default; turned, in rows or cut short with a fit; level again '
      'when zoomed in', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
        home: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: AxisLabelsDemo()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    const List<String> teams = <String>[
      'Payments', 'Onboarding', 'Notifications', 'Search', 'Checkout', 'Infrastructure', //
      'Identity', 'Analytics', 'Billing', 'Design system', 'Localisation', 'Docs', //
    ];
    // The four panes in order: hidden, turned, in rows, cut short. A label
    // that is painted can be hit where it stands.
    bool shown(String team, int pane) =>
        find.text(team).at(pane).hitTestable().evaluate().isNotEmpty;
    RenderBox box(String team, int pane) => tester.renderObject(find.text(team).at(pane));
    bool level(String team, int pane) =>
        box(team, pane).localToGlobal(Offset.zero).dy ==
        box(team, pane).localToGlobal(Offset(box(team, pane).size.width, 0)).dy;
    int count(int pane) => teams.where((String team) => shown(team, pane)).length;

    expect(count(0), inInclusiveRange(4, 8), reason: 'the default hides those that collide');
    expect(teams.every((String team) => level(team, 0)), isTrue);

    expect(count(1), 12, reason: 'turned, all of them have room');
    expect(teams.any((String team) => level(team, 1)), isFalse);
    // The end of a turned label is under its bar.
    final ChartController turned = ChartScope.of(tester.element(find.byType(BarSeries).at(1)))
        .controller;
    final Offset plot = tester.getTopLeft(
      find.ancestor(of: find.byType(BarSeries).at(1), matching: find.byType(ChartStack)).first,
    );
    final RenderBox search = box('Search', 1);
    expect(
      search.localToGlobal(Offset(search.size.width, search.size.height / 2)).dx,
      moreOrLessEquals(plot.dx + turned.view!.x.toPixel(3), epsilon: 0.01),
    );

    expect(count(2), 12, reason: 'two rows hold all of them');
    expect(
      teams.map((String team) => tester.getTopLeft(find.text(team).at(2)).dy).toSet(),
      hasLength(2),
    );
    expect(
      tester.getTopLeft(find.text('Onboarding').at(2)).dy,
      greaterThan(tester.getTopLeft(find.text('Payments').at(2)).dy),
    );

    expect(count(3), 12, reason: 'cut short, each fits under its own bar');
    final RenderParagraph cut = tester.renderObject(find.text('Infrastructure').at(3));
    expect(cut.didExceedMaxLines, isTrue);
    expect(cut.size.width, lessThan(turned.view!.x.lengthToPixels(1)));
    expect(
      tester.renderObject<RenderParagraph>(find.text('Docs').at(3)).didExceedMaxLines,
      isFalse,
    );

    // Zoomed in on four bars there is room: the turned labels lie level
    // again, and the axis gives the plot its room back.
    final double before = turned.view!.size.height;
    turned.scale(kChartX).jumpTo(-0.5, 3.5);
    await tester.pump();
    expect(level('Search', 1), isTrue);
    expect(shown('Search', 1), isTrue);
    expect(turned.view!.size.height, greaterThan(before + 20));
    expect(tester.takeException(), isNull);
  });

  testWidgets('A29: a cell of the week and a day of the year answer the pointer, and the legend '
      'lists the colours', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
        home: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: HeatmapsDemo()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    ChartController chartOf(int index) =>
        ChartScope.of(tester.element(find.byType(HeatmapSeries).at(index))).controller;
    Offset plotOf(int index) => tester.getTopLeft(
      find
          .ancestor(of: find.byType(HeatmapSeries).at(index), matching: find.byType(ChartStack))
          .first,
    );

    // The week: 24 rows of seven values, in five bands the legend lists.
    final ChartController week = chartOf(0);
    final ChartSeries visits = week.series.single;
    expect(
      visits.bounds(),
      const ChartDataBounds(x: ChartRange(-0.5, 23.5), y: ChartRange(-0.5, 6.5)),
    );
    expect(visits.entries, hasLength(5));
    for (final ChartSeriesEntry entry in visits.entries) {
      expect(find.text(entry.label!), findsOneWidget, reason: 'the legend');
    }
    // Every hour and every day has its label, and the hours lie level.
    expect(find.text('23:00').hitTestable(), findsOneWidget);
    expect(find.text('Tue').hitTestable(), findsOneWidget);

    // Pointing at Thursday, 11:00: the cell, its value and its colour.
    final Offset cell = Offset(week.view!.x.toPixel(11), week.view!.y.toPixel(3));
    final ChartHit hit = week.hitTest(cell, mode: ChartHitMode.nearest).single;
    expect((hit.x, hit.y), (11.0, 3.0));
    expect(hit.value, greaterThan(60));
    expect(hit.color, visits.entries.last.color, reason: 'the peak is in the top band');
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(plotOf(0) + cell));
    await tester.pump();
    expect(find.text('Thu 11:00\n${hit.value.round()} visits'), findsOneWidget);
    // Monday is the line on top.
    expect(week.view!.y.toPixel(0), lessThan(week.view!.y.toPixel(6)));

    // The year: 53 weeks from Monday 29 December. Its first day is a Thursday.
    final ChartController year = chartOf(1);
    expect(year.series.single.entries, hasLength(4));
    final ChartRange weeks = year.series.single.bounds()!.x!;
    expect(
      DateTime.fromMillisecondsSinceEpoch(weeks.min.round(), isUtc: true),
      DateTime.utc(2025, 12, 29),
    );
    expect(
      DateTime.fromMillisecondsSinceEpoch(weeks.max.round(), isUtc: true),
      DateTime.utc(2027, 1, 4),
    );
    final double first = weeks.min + ChartData.millisecondsPerWeek / 2;
    Offset day(int weekday) =>
        Offset(year.view!.x.toPixel(first), year.view!.y.toPixel(weekday.toDouble()));
    expect(
      year.hitTest(day(2), mode: ChartHitMode.nearest, maxDistance: 1),
      isEmpty,
      reason: 'Wednesday 31 December',
    );
    final ChartHit january = year.hitTest(day(3), mode: ChartHitMode.nearest).single;
    expect(ChartData.calendarDay(january.x, january.y.round()), DateTime.utc(2026));
    await tester.sendEventToBinding(mouse.hover(plotOf(1) + day(3)));
    await tester.pump();
    expect(find.text('Thu 1 Jan\n${january.value.round()} commits'), findsOneWidget);
    // The time scale writes the months above the weeks.
    expect(find.text('Mar'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A26: the window follows the trading candle; zoomed out, a pixel column is one', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: CandlesticksDemo()),
        ),
      ),
    );
    await tester.pump();
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    final ChartSeries candles = chart.series.firstWhere((ChartSeries s) => s.label == 'ACME');
    final ChartSeries mean = chart.series.firstWhere((ChartSeries s) => s.label == 'SMA 20');
    String price(int day) => candles.valueAt(day.toDouble())!.toStringAsFixed(2);
    double average(int day) {
      double sum = 0;
      for (int i = day - 19; i <= day; i++) {
        sum += candles.valueAt(i.toDouble())!;
      }
      return sum / 20;
    }

    // 5,000 days are loaded. The window shows the newest 90, with room for
    // two more, and the pill on the axis shows the last close.
    expect(candles.bounds()!.x!.max, 4999.35);
    expect(chart.x.range, const ChartRange(4911.35, 5001.35));
    expect(find.text(price(4999)), findsOneWidget);
    expect(mean.valueAt(18), isNull);
    expect(mean.valueAt(19), closeTo(average(19), 1e-10));
    expect(mean.valueAt(4999), closeTo(average(4999), 1e-10));

    // A trade arrives every 100 ms and a day is 30 trades: the last candle
    // moves, then the next one opens and the window follows it.
    final String before = price(4999);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(price(4999), isNot(before));
    expect(mean.valueAt(4999), closeTo(average(4999), 1e-10));
    expect(find.text(price(4999)), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump();
    expect(candles.valueAt(5000), isNotNull);
    expect(mean.valueAt(5000), closeTo(average(5000), 1e-10));
    expect(chart.x.range, const ChartRange(4912.35, 5002.35));

    // Pointing at a candle shows its four prices, volume and moving average.
    chart.focus.value = const ChartFocus(x: 4990);
    await tester.pump();
    final ChartCandle pointed = chart
        .hitsAt(4990)
        .map((ChartHit hit) => hit.datum)
        .whereType<ChartCandle>()
        .single;
    expect(find.textContaining('C ${pointed.close.toStringAsFixed(2)}'), findsOneWidget);
    expect(find.textContaining('Vol '), findsOneWidget);
    expect(find.textContaining('SMA 20  ${average(4990).toStringAsFixed(2)}'), findsOneWidget);
    chart.focus.value = null;

    // Panning away stops the following until the scale is reset.
    await tester.dragFrom(tester.getCenter(find.byType(ChartGrid)), const Offset(200, 0));
    await tester.pump(const Duration(milliseconds: 3000));
    expect(chart.x.isAuto, isFalse);
    expect(chart.x.max, lessThan(5002));

    // All 5,003 days at once: fewer boxes than candles, at most one per
    // pixel column.
    chart.x.jumpTo(-10, 5010);
    await tester.pump();
    final ChartView view = chart.view!;
    final ChartPainter painter = tester
        .widgetList<ChartPaint>(find.byType(ChartPaint))
        .map((ChartPaint paint) => paint.painter)
        .firstWhere((ChartPainter painter) => painter is CandlestickSeriesPainter);
    final TestRecordingCanvas canvas = TestRecordingCanvas();
    painter.paint(ChartPaintContext(canvas: canvas, view: view));
    final int boxes = canvas.invocations.fold(
      0,
      (int sum, RecordedInvocation call) =>
          sum + (call.invocation.positionalArguments.first as ui.Path).computeMetrics().length,
    );
    expect(view.size.width, lessThan(5000));
    expect(boxes, inInclusiveRange(view.size.width * 0.9, view.size.width));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('A30 on a phone scrolls from validation errors to the last valid chart', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final demo = demos[demoIndexOf('/a30')!];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: DemoPage(demo: demo),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('With mistakes'));
    await tester.pumpAndSettle();
    expect(find.textContaining('categorys:'), findsOneWidget);
    await tester.ensureVisible(find.byType(JsonChart));
    await tester.pumpAndSettle();
    expect(find.byType(BarSeries), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('A30: every preset is drawn; a description with mistakes lists them and the chart '
      'stays; a repaired one is drawn', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
        home: const Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: JsonChartDemo()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    Future<void> choose(String preset) async {
      await tester.tap(find.widgetWithText(ActionChip, preset));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: preset);
    }

    // The first preset: two series of bars, a target line and a legend.
    expect(find.byType(BarSeries), findsNWidgets(2));
    expect(find.byType(ChartReferenceLine), findsOneWidget);
    expect(find.byType(ChartLegend), findsOneWidget);
    expect(find.text('ChartSpec.check found no problems.'), findsOneWidget);

    await choose('Two axes');
    expect(find.byType(LineSeries), findsOneWidget);
    expect(tester.widget<Chart>(find.byType(Chart)).yScales, hasLength(1));
    await choose('Doughnut');
    expect(find.byType(PieSeries), findsOneWidget);
    await choose('Dial');
    expect(find.byType(ChartNeedle), findsOneWidget);
    expect(find.text('27 °C'), findsOneWidget);

    // Three mistakes, each with its place. The dial stays.
    await choose('With mistakes');
    expect(find.byType(ChartNeedle), findsOneWidget);
    final String problems = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text text) => text.data ?? '')
        .firstWhere((String text) => text.startsWith('categorys'));
    expect(problems.split('\n'), <Matcher>[
      equals('categorys: unknown property; did you mean "categories"?'),
      startsWith('series[0].type: expected one of "line", "area", "bar"'),
      equals('series[1].data[1]: expected a number or null, got the string "15"'),
    ]);

    // Repaired by hand, as a model would with these three lines.
    final String repaired = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text
        .replaceFirst('categorys', 'categories')
        .replaceFirst('"bars"', '"bar"')
        .replaceFirst('"15"', '15');
    await tester.enterText(find.byType(TextField), repaired);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('ChartSpec.check found no problems.'), findsOneWidget);
    expect(find.byType(ChartNeedle), findsNothing);
    expect(find.byType(BarSeries), findsOneWidget);
    expect(find.byType(LineSeries), findsOneWidget);
    expect(find.text('Q3'), findsOneWidget);

    // Text that is no JSON yet, as while it is being typed, changes nothing.
    await tester.enterText(find.byType(TextField), '{"series": [');
    await tester.pump();
    expect(find.byType(BarSeries), findsOneWidget);
    expect(find.textContaining('not valid JSON'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  Future<void> pumpDemo(WidgetTester tester, Widget demo) async {
    tester.view.physicalSize = const Size(2000, 1400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorSchemeSeed: const Color(0xFF3F6FB5), fontFamily: 'Roboto'),
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(16), child: demo),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('A24: two sparklines a row, built as the rows scroll in, with no recognizers', (
    WidgetTester tester,
  ) async {
    await pumpDemo(tester, const SparklinesDemo());
    final int rows = find.textContaining('Ticker ').evaluate().length;
    expect(rows, greaterThan(5));
    expect(find.byType(Sparkline), findsNWidgets(rows * 2));
    expect(
      find.descendant(of: find.byType(Sparkline), matching: find.byType(RawGestureDetector)),
      findsNothing,
    );
    final Sparkline bars = tester.widgetList<Sparkline>(find.byType(Sparkline)).elementAt(1);
    expect(bars.values, hasLength(20));
    expect(find.text('Ticker 500'), findsNothing);
    await tester.scrollUntilVisible(find.text('Ticker 500'), 5000);
    expect(find.text('Ticker 500'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A31: a tap zooms into the sector of the tile; a double tap shows all again', (
    WidgetTester tester,
  ) async {
    await pumpDemo(tester, const TreemapDemo());
    final ChartController chart = ChartScope.of(tester.element(find.byType(TreemapSeries)))
        .controller;
    final Rect plot = tester.getRect(find.byType(TreemapSeries));
    expect(find.text('Tap a sector to zoom into it.'), findsOneWidget);

    // The tile at the centre of the plot, and the sector it is in.
    final ChartTreemapTile tile =
        chart
                .hitTest(plot.size.center(Offset.zero), mode: ChartHitMode.nearest, maxDistance: 0)
                .single
                .datum!
            as ChartTreemapTile;
    final ChartDataBounds sector = tile.groupBounds.first;
    await tester.tapAt(plot.center);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('${tile.groups.first}. Double tap to see all.'), findsOneWidget);
    expect(chart.x.min, moreOrLessEquals(sector.x!.min));
    expect(chart.x.max, moreOrLessEquals(sector.x!.max));
    expect(chart.y.min, moreOrLessEquals(sector.y!.min));
    expect(chart.y.max, moreOrLessEquals(sector.y!.max));

    await tester.tapAt(plot.center);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(plot.center);
    await tester.pumpAndSettle();
    expect(chart.x.isAuto, isTrue);
    expect(find.text('Tap a sector to zoom into it.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A32: tasks share the row of their lane; a task under the pointer gives its days', (
    WidgetTester tester,
  ) async {
    await pumpDemo(tester, const TimelineDemo());
    expect(find.byType(BarSeries), findsNWidgets(3));
    expect(find.text('Today'), findsOneWidget);
    for (final String lane in <String>['Design', 'Backend', 'Mobile', 'Web', 'Tests', 'Launch']) {
      expect(find.text(lane), findsOneWidget);
    }
    final ChartController chart = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    final ChartView view = chart.view!;
    final Offset plot = tester.getTopLeft(find.byType(ChartGrid));
    // Payments, in the lane of the backend, from day 33 of the plan for 21 days.
    final double middle = DateTime.utc(2027, 1, 4).add(const Duration(days: 43)).chartValue;
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(plot + Offset(view.x.toPixel(middle), view.y.toPixel(1)));
    await tester.pump();
    expect(find.text('Payments · Backend\nFeb 6 – Feb 26 · 21 days · In progress'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'A33: the numbers and dates of a language; Arabic mirrors; a seed gives the colours',
    (WidgetTester tester) async {
      await pumpDemo(tester, const LocaleDemo());
      List<String> texts() => tester
          .widgetList<Text>(find.descendant(of: find.byType(Chart), matching: find.byType(Text)))
          .map((Text text) => text.data ?? '')
          .toList();
      expect(texts(), containsAll(<String>['1,400', 'Mar', '2026', 'Solar', 'Electricity, MWh']));

      await tester.tap(find.text('Deutsch'));
      await tester.pumpAndSettle();
      expect(texts(), containsAll(<String>['1.400', 'Mär', 'Okt', '2026', 'Sonne', 'Strom, MWh']));
      final Rect german = tester.getRect(find.text('1.400'));

      await tester.tap(find.text('العربية'));
      await tester.pumpAndSettle();
      final String arabic = NumberFormat.decimalPatternDigits(
        locale: 'ar_EG',
        decimalDigits: 0,
      ).format(1400);
      expect(arabic, isNot('1,400'));
      expect(texts(), containsAll(<String>[arabic, 'الشمس']));
      // The axis has moved to the right side.
      expect(tester.getRect(find.text(arabic)).left, greaterThan(german.right + 800));

      // The colours of the series start from the seed.
      final Element series = tester.element(find.byType(LineSeries).first);
      expect(ChartTheme.of(series).palette.first, const Color(0xFF2F6FDE));
      await tester.tap(find.byTooltip('Seed colour').at(2));
      await tester.pumpAndSettle();
      final ChartThemeData theme = ChartTheme.of(tester.element(find.byType(LineSeries).first));
      expect(theme.palette.first, const Color(0xFFE0712B));
      expect(theme.palette, ChartThemeData.seededPalette(const Color(0xFFE0712B)));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('A35 keeps both counts and shares when switching bars and areas', (tester) async {
    await pumpDemo(tester, const PercentStackDemo());
    ChartData webBars() => tester.widget<BarSeries>(find.byType(BarSeries).first).data;
    ChartData webAreas() => tester.widget<LineSeries>(find.byType(LineSeries).first).data;
    expect(webBars().shareAt(0), (value: 30.0, percent: 60.0));
    expect(webBars().shareAt(1), (value: 60.0, percent: 60.0));
    await tester.tap(find.byType(FilterChip));
    await tester.pumpAndSettle();
    expect(webBars().y(0), 30);
    await tester.tap(find.text('Areas'));
    await tester.pumpAndSettle();
    expect(webAreas().y(1), 60);
    await tester.tap(find.byType(FilterChip));
    await tester.pumpAndSettle();
    expect(webAreas().shareAt(0), (value: 30.0, percent: 60.0));
    expect(tester.widget<LineSeries>(find.byType(LineSeries).last).data.y(0), 100);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A36 changes the target and the reading together on a phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final demo = demos[demoIndexOf('/a36')!];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: DemoPage(demo: demo),
      ),
    );
    await tester.pumpAndSettle();
    final c = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    ChartReferenceBand target() => tester
        .widgetList<ChartReferenceBand>(find.byType(ChartReferenceBand))
        .singleWhere((band) => band.dash != null);
    Future<void> read(int hour) async {
      c.focus.value = ChartFocus(x: DateTime.utc(2026, 6, 12, hour).chartValue);
      await tester.pumpAndSettle();
    }

    expect(find.byType(ChartReferenceBand), findsNWidgets(4));
    expect((target().from, target().to), (18.0, 24.0));
    await read(12);
    expect(find.textContaining('In range'), findsOneWidget);
    await tester.tap(find.text('20–22 °C'));
    await tester.pumpAndSettle();
    expect((target().from, target().to), (20.0, 22.0));
    await read(12);
    expect(find.textContaining('0.9° above target'), findsOneWidget);
    await read(7);
    expect(find.textContaining('3.2° below target'), findsOneWidget);
    await tester.tap(find.text('Fan hours'));
    await tester.pumpAndSettle();
    expect(find.byType(ChartReferenceBand), findsNWidgets(3));
    expect(find.text('Fan on'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A39 switches between two lines and one on a narrow radar and rose', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: DemoPage(demo: demos[demoIndexOf('/a39')!]),
      ),
    );
    await tester.pumpAndSettle();
    ChartPolarAxis axis() => tester.widget<ChartPolarAxis>(find.byType(ChartPolarAxis));
    expect(axis().labelFit, const ChartLabelFit.shorten(maxLines: 2));
    expect(axis().maxLabelWidth, 94);
    expect(find.byType(RadarSeries), findsNWidgets(2));
    await tester.tap(find.text('Wrap labels'));
    await tester.pumpAndSettle();
    expect(axis().labelFit, const ChartLabelFit.shorten());
    await tester.tap(find.text('Rose'));
    await tester.pumpAndSettle();
    expect(find.byType(RoseSeries), findsOneWidget);
    await tester.tap(find.text('Wrap labels'));
    await tester.pumpAndSettle();
    expect(axis().labelFit, const ChartLabelFit.shorten(maxLines: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('A40 changes interval widths and recounts new calls on a phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: DemoPage(demo: demos[demoIndexOf('/a40')!]),
      ),
    );
    await tester.pumpAndSettle();
    final c = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    ChartBin bin(double x) => c.hitsAt(x).single.bin!;
    expect(c.view!.size.height, greaterThan(200));
    expect(c.hitsAt(10).single.rect!.height, greaterThan(120));
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    expect(bin(10).count, 19);
    expect(bin(25).count, 4);
    await tap('Add 10 calls');
    expect(bin(25).count, 8);
    expect(find.text('Wait times for 74 calls'), findsOneWidget);
    await tap('10 min');
    expect(bin(10).count, 31);
    c.focus.value = const ChartFocus(x: 12);
    await tester.pumpAndSettle();
    expect(find.text('[10, 20) min'), findsOneWidget);
    await tap('Auto');
    expect(bin(1).lower, 1);
    expect(bin(47).upper, 47);
    await tap('Add 10 calls');
    await tap('5 min');
    expect(bin(25).count, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A38 changes bar widths and zooms to the weekend on a phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: DemoPage(demo: demos[demoIndexOf('/a38')!]),
      ),
    );
    await tester.pumpAndSettle();
    final c = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    double width() => c.hitsAt(5).first.rect!.width;
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    final narrow = width();
    expect(narrow, lessThan(24));
    await tap('Weekend');
    expect(width(), closeTo(24, 0.001));
    await tap('Auto');
    expect(width(), greaterThan(24));
    await tap('Fixed 10 px');
    expect(width(), closeTo(10, 0.001));
    await tap('Full week');
    expect(width(), closeTo(10, 0.001));
    c.focus.value = const ChartFocus(x: 5);
    await tester.pumpAndSettle();
    expect(find.text('Sat  ·  10.0 px per bar'), findsOneWidget);
    await tap('Max 24 px');
    expect(width(), closeTo(narrow, 0.001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('A37 compares the responses to a spike on a phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: DemoPage(demo: demos[demoIndexOf('/a37')!]),
      ),
    );
    await tester.pumpAndSettle();
    final c = ChartScope.of(tester.element(find.byType(ChartGrid))).controller;
    double at(int minute) => DateTime.utc(2026, 6, 12, 12, minute).chartValue;
    double value(String label, int minute) =>
        c.hitsAt(at(minute)).singleWhere((h) => h.series?.label == label).value;
    final peak = value('EMA 5', 15);
    final mean = value('SMA 5', 15);
    final later = value('EMA 5', 20);
    final laterMean = value('SMA 5', 20);
    await tester.tap(find.text('12:15 spike'));
    await tester.pumpAndSettle();
    expect(peak - value('EMA 5', 15), closeTo(168 / 3, 1e-10));
    expect(mean - value('SMA 5', 15), closeTo(168 / 5, 1e-10));
    expect(value('SMA 5', 20), laterMean);
    expect(value('EMA 5', 20), lessThan(later));
    await tester.tap(find.text('9 min'));
    await tester.pumpAndSettle();
    expect(c.hitsAt(at(7)), hasLength(1));
    expect(value('EMA 9', 8), value('SMA 9', 8));
    c.focus.value = ChartFocus(x: at(15));
    await tester.pumpAndSettle();
    expect(find.text('12:15  ·  ms'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('each aspect is easy', () {
    final RegExp import = RegExp(r'''^import\s+'([^']+)'(?:\s+as\s+\w+)?;''', multiLine: true);

    // Lines that are neither blank nor comments.
    int counted(String source) => source
        .split('\n')
        .where((String l) => l.trim().isNotEmpty && !l.trim().startsWith('//'))
        .length;

    test('every demo is one small file written against the public API', () {
      final List<File> files = Directory('lib/demos').listSync().whereType<File>().toList()
        ..sort((File a, File b) => a.path.compareTo(b.path));
      expect(files.length, demos.length);
      final StringBuffer report = StringBuffer();
      for (final File file in files) {
        final String source = file.readAsStringSync();
        final int lines = counted(source);
        report.writeln('${file.uri.pathSegments.last.padRight(32)} $lines');
        expect(lines, lessThanOrEqualTo(120), reason: '${file.path} is too long');
        for (final RegExpMatch match in import.allMatches(source)) {
          final String uri = match.group(1)!;
          final bool allowed =
              uri.startsWith('dart:') ||
              uri.startsWith('package:flutter/') ||
              uri == 'package:material_ui/material_ui.dart' ||
              uri == 'package:plot_twist/plot_twist.dart' ||
              // The numbers and dates of a language, as an app has them (A33).
              uri.startsWith('package:intl/') ||
              uri.startsWith('../shared/');
          expect(allowed, isTrue, reason: '${file.path} imports $uri');
        }
      }
      File('${screenshots.path}/line_counts.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync(report.toString());
    });

    test('each chart recipe links its live demo to the matching Dart file', () {
      final List<String> recipes = File('../doc/README.md').readAsLinesSync();
      for (final Demo demo in demos) {
        final String link = '(https://glynskyi.github.io/plot_twist/#${demo.route})';
        final String recipe = recipes.singleWhere((line) => line.contains(link));
        expect(recipe, contains('(../example/lib/demos/${demo.file})'));
      }
    });

    test('the gallery and package pages advertise the current number of demos', () {
      final RegExp count = RegExp(r'(\d+) (?:live (?:Flutter chart )?)?demos\b');
      for (final String path in [
        '../README.md',
        'example.md',
        'web/index.html',
        'web/manifest.json',
      ]) {
        final matches = count.allMatches(File(path).readAsStringSync());
        expect(matches, isNotEmpty, reason: path);
        for (final match in matches) {
          expect(int.parse(match[1]!), demos.length, reason: path);
        }
      }
    });

    test('the README and doc/aspects.md give the line counts of the demos', () {
      final Map<String, int> lines = <String, int>{
        for (final File file in Directory('lib/demos').listSync().whereType<File>())
          'A${int.parse(RegExp(r'^a(\d+)_').firstMatch(file.uri.pathSegments.last)!.group(1)!)}':
              counted(file.readAsStringSync()),
      };
      // The gallery table of the README: "| A2 | 2D pan and zoom | 54 |".
      final String readme = File('../README.md').readAsStringSync();
      final Map<String, int> inReadme = <String, int>{
        for (final RegExpMatch m in RegExp(r'\| (A\d+) \| [^|\n]+ \| (\d+) ').allMatches(readme))
          m.group(1)!: int.parse(m.group(2)!),
      };
      expect(inReadme, lines);
      // The summary table of doc/aspects.md, whose fifth column is the count,
      // and the sentence with the total.
      final String aspects = File('../doc/aspects.md').readAsStringSync();
      final Map<String, int> inAspects = <String, int>{
        for (final RegExpMatch m in RegExp(
          r'^\| (A\d+) \|[^|\n]+\|[^|\n]+\|[^|\n]+\| (\d+) \|',
          multiLine: true,
        ).allMatches(aspects))
          m.group(1)!: int.parse(m.group(2)!),
      };
      expect(inAspects, lines);
      final int total = lines.values.fold(0, (int sum, int n) => sum + n);
      final String grouped = total.toString().replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+$)'),
        (Match m) => '${m.group(1)},',
      );
      expect(
        aspects,
        contains(
          'The ${lines.length} demos have $grouped such lines in total, '
          '${(total / lines.length).round()} on average.',
        ),
      );
    });
  });
}
