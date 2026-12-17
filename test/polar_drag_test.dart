import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

// In the 400 x 300 host a polar chart is a circle of radius 150 around
// (200, 150). The angle scale shows 0 to 100 from twelve o'clock, clockwise:
// 25 is three o'clock, 50 six and 75 nine.
const ChartScale _percent = LinearScale(range: FixedRange(0, 100));

/// The position of [value] on the scale of a whole circle, [radius] px from
/// the centre.
Offset _at(double value, [double radius = 100]) =>
    const Offset(200, 150) + Offset.fromDirection(-math.pi / 2 + 2 * math.pi * value / 100, radius);

/// What a dial reported, in order: `start 25`, `25`, `end 30`.
class _Log {
  final List<String> events = <String>[];
  final List<double> values = <double>[];

  void changed(double value) {
    values.add(value);
    events.add(value.toStringAsFixed(0));
  }

  void started(double value) => events.add('start ${value.toStringAsFixed(0)}');

  void ended(double value) => events.add('end ${value.toStringAsFixed(0)}');
}

Widget _dial(
  _Log log, {
  double? value,
  double? step,
  bool tap = true,
  double startAngle = -math.pi / 2,
  double sweepAngle = 2 * math.pi,
  ChartScale angle = _percent,
  String? semanticLabel,
}) => PolarChart(
  angle: angle,
  startAngle: startAngle,
  sweepAngle: sweepAngle,
  children: <Widget>[
    ChartPolarDrag(
      value: value,
      step: step,
      tap: tap,
      semanticLabel: semanticLabel,
      onChanged: log.changed,
      onChangeStart: log.started,
      onChangeEnd: log.ended,
    ),
  ],
);

void _perform(WidgetTester tester, SemanticsNode node, SemanticsAction action) =>
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(type: action, nodeId: node.id, viewId: tester.view.viewId),
    );

void main() {
  testWidgets('a drag reports the value at the angle of the pointer, from start to end', (
    WidgetTester tester,
  ) async {
    final _Log log = _Log();
    await tester.pumpWidget(host(_dial(log)));
    final TestGesture drag = await tester.startGesture(_at(25), kind: PointerDeviceKind.mouse);
    expect(log.events, isEmpty, reason: 'a press alone is not a drag');
    await drag.moveTo(_at(30));
    expect(log.events.first, 'start 30');
    expect(log.values.single, closeTo(30, 1e-6));
    await drag.moveTo(_at(40));
    await drag.moveTo(_at(50));
    expect(log.values.last, closeTo(50, 1e-6));
    expect(log.events.any((String e) => e.startsWith('end')), isFalse);
    await drag.up();
    expect(log.events.last, 'end 50');
    expect(log.events.where((String e) => e.startsWith('start')), hasLength(1));
  });

  testWidgets('the value is that of the angle, at any distance from the centre', (
    WidgetTester tester,
  ) async {
    final _Log log = _Log();
    await tester.pumpWidget(host(_dial(log)));
    await tester.tapAt(_at(25, 20));
    await tester.tapAt(_at(25, 140));
    expect(log.values, hasLength(2));
    expect(log.values[0], closeTo(25, 1e-6));
    expect(log.values[1], closeTo(25, 1e-6));
  });

  testWidgets('a tap sets the value, unless taps are off', (WidgetTester tester) async {
    _Log log = _Log();
    await tester.pumpWidget(host(_dial(log)));
    await tester.tapAt(_at(75));
    expect(log.events, <String>['start 75', '75', 'end 75']);

    // Without taps a press alone changes nothing, and a drag still does.
    log = _Log();
    await tester.pumpWidget(host(_dial(log, tap: false)));
    await tester.tapAt(_at(75));
    expect(log.events, isEmpty);
    final TestGesture drag = await tester.startGesture(_at(75), kind: PointerDeviceKind.mouse);
    expect(log.events, isEmpty);
    await drag.moveTo(_at(70));
    expect(log.events, <String>['start 70', '70']);
    await drag.moveTo(_at(60));
    await drag.up();
    expect(log.events, <String>['start 70', '70', '60', 'end 60']);
  });

  testWidgets('a step makes the dial stop at its multiples', (WidgetTester tester) async {
    final _Log log = _Log();
    await tester.pumpWidget(host(_dial(log, step: 5)));
    final TestGesture drag = await tester.startGesture(_at(20), kind: PointerDeviceKind.mouse);
    for (final double value in <double>[21, 22, 23, 24, 26, 27, 28, 31, 33]) {
      await drag.moveTo(_at(value));
    }
    await drag.up();
    // One report per stop, and none while the pointer stays near one.
    expect(log.values, <double>[20, 25, 30, 35]);
    expect(log.events.last, 'end 35');
  });

  testWidgets('a drag stops at an end: it does not jump to the other one', (
    WidgetTester tester,
  ) async {
    // On a whole circle the two ends meet at twelve o'clock.
    _Log log = _Log();
    await tester.pumpWidget(host(_dial(log)));
    TestGesture drag = await tester.startGesture(_at(90), kind: PointerDeviceKind.mouse);
    await drag.moveTo(_at(95));
    await drag.moveTo(_at(99));
    await drag.moveTo(_at(3));
    expect(log.values.last, 100);
    await drag.moveTo(_at(10));
    expect(log.values.last, 100, reason: 'still past the end');
    await drag.moveTo(_at(98));
    expect(log.values.last, closeTo(98, 1e-6), reason: 'back on the scale');
    await drag.up();

    log = _Log();
    await tester.pumpWidget(host(_dial(log)));
    drag = await tester.startGesture(_at(8), kind: PointerDeviceKind.mouse);
    await drag.moveTo(_at(4));
    await drag.moveTo(_at(96));
    expect(log.values.last, 0);
    await drag.up();
    expect(log.events.last, 'end 0');
  });

  testWidgets('in the part of the circle a gauge leaves empty, the value is the nearer end', (
    WidgetTester tester,
  ) async {
    // Three quarters of a circle, from half past seven round to half past
    // four: a radius of about 150 around a centre the layout picks.
    final _Log log = _Log();
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      host(
        PolarChart(
          controller: c,
          angle: _percent,
          startAngle: 0.75 * math.pi,
          sweepAngle: 1.5 * math.pi,
          children: <Widget>[ChartPolarDrag(onChanged: log.changed)],
        ),
      ),
    );
    final ChartPolarView circle = const ChartPolar(
      startAngle: 0.75 * math.pi,
      sweepAngle: 1.5 * math.pi,
    ).resolve(c.view!);
    Offset at(double degrees) =>
        circle.center + Offset.fromDirection(degrees * math.pi / 180, circle.radius * 0.6);

    await tester.tapAt(at(-90));
    expect(log.values.last, closeTo(50, 1e-6), reason: 'twelve o\'clock is half way');
    // Six o'clock is in the empty quarter: just left of it is the start,
    // just right of it the end.
    await tester.tapAt(at(100));
    expect(log.values.last, 0);
    await tester.tapAt(at(80));
    expect(log.values.last, 100);

    // A drag from the end through the empty quarter stays at the end.
    final TestGesture drag = await tester.startGesture(at(30), kind: PointerDeviceKind.mouse);
    await drag.moveTo(at(40));
    await drag.moveTo(at(80));
    await drag.moveTo(at(100));
    await drag.moveTo(at(130));
    expect(log.values.last, 100);
    await drag.moveTo(at(150));
    expect(log.values.last, 100, reason: 'on the scale again, but at its other end');
    await drag.up();
  });

  testWidgets('a touch drag turns the dial as well', (WidgetTester tester) async {
    final _Log log = _Log();
    await tester.pumpWidget(host(_dial(log)));
    await tester.dragFrom(_at(25), _at(50) - _at(25));
    expect(log.events.first, startsWith('start'));
    expect(log.values.last, closeTo(50, 1e-6));
    expect(log.events.last, 'end 50');
  });

  testWidgets('in a list, a drag along the list scrolls it and a drag across it turns the dial', (
    WidgetTester tester,
  ) async {
    final _Log log = _Log();
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: scroll,
          children: <Widget>[
            SizedBox(height: 300, child: _dial(log)),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    final Offset centre = tester.getCenter(find.byType(PolarChart));
    await tester.dragFrom(centre + const Offset(0, 100), const Offset(0, -80));
    await tester.pump();
    expect(scroll.offset, greaterThan(0));
    expect(log.events, isEmpty);

    scroll.jumpTo(0);
    await tester.pump();
    await tester.dragFrom(centre + const Offset(-60, -100), const Offset(120, 0));
    await tester.pump();
    expect(scroll.offset, 0);
    expect(log.events.first, startsWith('start'));
    expect(log.events.last, startsWith('end'));
  });

  testWidgets('with a value, the dial is a slider for a screen reader', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final _Log log = _Log();
    await tester.pumpWidget(host(_dial(log, value: 40, step: 5, semanticLabel: 'Volume')));
    final SemanticsNode node = tester.getSemantics(find.bySemanticsLabel('Volume'));
    final SemanticsData data = node.getSemanticsData();
    expect(data.flagsCollection.isSlider, isTrue);
    expect(data.value, '40');
    expect(data.increasedValue, '45');
    expect(data.decreasedValue, '35');
    expect(data.hasAction(SemanticsAction.increase), isTrue);
    expect(data.hasAction(SemanticsAction.decrease), isTrue);

    _perform(tester, node, SemanticsAction.increase);
    expect(log.events, <String>['start 40', '45', 'end 45']);
    log.events.clear();
    _perform(tester, node, SemanticsAction.decrease);
    expect(log.events, <String>['start 40', '35', 'end 35']);

    // Without a step it moves by a tenth of the scale, and stops at its ends.
    log.events.clear();
    await tester.pumpWidget(host(_dial(log, value: 95, semanticLabel: 'Volume')));
    final SemanticsNode high = tester.getSemantics(find.bySemanticsLabel('Volume'));
    expect(high.getSemanticsData().increasedValue, '100');
    _perform(tester, high, SemanticsAction.increase);
    expect(log.events, <String>['start 95', '100', 'end 100']);
    handle.dispose();
  });

  testWidgets('without a value there is nothing for a screen reader', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(host(_dial(_Log(), semanticLabel: 'Volume')));
    expect(find.bySemanticsLabel('Volume'), findsNothing);
    handle.dispose();
  });

  testWidgets('outside a PolarChart a dial says where it belongs', (WidgetTester tester) async {
    await tester.pumpWidget(
      host(Chart(children: <Widget>[ChartPolarDrag(onChanged: (double value) {})])),
    );
    final Object? error = tester.takeException();
    expect(error, isFlutterError);
    expect(error.toString(), contains('must be placed in a PolarChart'));
  });

  testWidgets('ChartPolarView.angleValue is the inverse of angleFraction', (
    WidgetTester tester,
  ) async {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    Future<ChartPolarView> circleOf(ChartScale angle) async {
      await tester.pumpWidget(
        host(
          PolarChart(
            controller: c,
            angle: angle,
            children: <Widget>[
              RadarSeries(data: ChartData.fromValues(<double>[1, 1, 1, 1])),
            ],
          ),
        ),
      );
      return const ChartPolar().resolve(c.view!);
    }

    ChartPolarView circle = await circleOf(_percent);
    expect(circle.angleValue(0.25), closeTo(25, 1e-9));
    expect(circle.angleFraction(circle.angleValue(0.6)), closeTo(0.6, 1e-9));

    circle = await circleOf(const LinearScale(range: FixedRange(0, 100), reversed: true));
    expect(circle.angleValue(0.25), closeTo(75, 1e-9));

    // On a band scale the first band is centred on the start angle.
    circle = await circleOf(const ChartScale.band());
    expect(circle.angleValue(0), closeTo(0, 1e-9));
    expect(circle.angleValue(0.5), closeTo(2, 1e-9));
    expect(circle.angleFraction(circle.angleValue(0.3)), closeTo(0.3, 1e-9));
  });
}
