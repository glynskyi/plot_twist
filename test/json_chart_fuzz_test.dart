import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'spec_samples.dart';
import 'test_utils.dart';

// A language model writes descriptions nobody thought of. This test damages
// the samples at random, many times, and holds the two promises of the
// format: `ChartSpec.check` answers for anything without throwing, and a
// description it has no complaint about is drawn without an exception.
//
// flutter test --dart-define=FUZZ=5000 test/json_chart_fuzz_test.dart runs more of them,
// and --dart-define=FUZZ_FROM=4000 starts at round 4000, to run a round that failed again.

const int _rounds = int.fromEnvironment('FUZZ', defaultValue: 3000);
const int _from = int.fromEnvironment('FUZZ_FROM');

// Values a model may put where another was meant.
const List<Object?> _scalars = <Object?>[
  0, 1, -1, 2, 0.5, -0.5, 100, 1e-9, -1e-9, 1e12, -1e12, 1e300, -1e300, 5e-324, //
  1e21, -1e21, 1.0000000000000002e21, 9.99e20, 1e15, 8.64e15, -8.64e15, 1e-300, 1e22, //
  null, true, false, '', ' ', 'x', 'Q1', 'Mon', '12', '2026-03-01', '2026-03-01T10:00:00Z', //
  '1970-01-01', '9999-12-31', 'not a date', '#4E79A7', '#fff', 'red', 'line', 'bar', 'pie', //
  'gauge', 'heatmap', 'calendar', 'scatter', 'candlestick', 'radar', 'rose', 'area', 'y2', //
  'treemap', 'timeline', 'histogram', 'Design', 'Europe', '2026-03-01T10:00:00', '2026-02-28', //
  'time', 'log', 'category', 'linear', 'top', 'none', 'smooth', 'step', 'sunday', 'percent', //
  double.nan, double.infinity, double.negativeInfinity,
];

Object? _copy(Object? value) => switch (value) {
  final Map<String, Object?> map => <String, Object?>{
    for (final MapEntry<String, Object?> entry in map.entries) entry.key: _copy(entry.value),
  },
  final List<Object?> list => <Object?>[for (final Object? item in list) _copy(item)],
  _ => value,
};

// Every map and list of [root].
List<Object> _containers(Object? root) {
  final List<Object> found = <Object>[];
  void visit(Object? value) {
    if (value is Map<String, Object?>) {
      found.add(value);
      value.values.forEach(visit);
    } else if (value is List<Object?>) {
      found.add(value);
      value.forEach(visit);
    }
  }

  visit(root);
  return found;
}

Object? _random(math.Random random, Object? root) {
  final int kind = random.nextInt(10);
  if (kind < 6) return _scalars[random.nextInt(_scalars.length)];
  if (kind == 6) return <Object?>[];
  if (kind == 7) return <String, Object?>{};
  // A piece of the description itself, in another place.
  final List<Object> parts = _containers(root);
  return _copy(parts[random.nextInt(parts.length)]);
}

const List<String> _names = <String>[
  'type', 'data', 'value', 'categories', 'x', 'y', 'y2', 'min', 'max', 'stacked', 'horizontal', //
  'zoom', 'legend', 'colors', 'rows', 'steps', 'zones', 'needle', 'hole', 'axis', 'labels', //
  'referenceLines', 'reversed', 'show', 'title', 'prefix', 'suffix', 'weekStart', 'fill', //
  'curve', 'points', 'dash', 'width', 'style', 'grid', 'animate', 'tooltip', 'color', 'name', //
  'from', 'to', 'label', 'version', 'description', 'upColor', 'downColor', 'movingAverage',
  'referenceBands', 'borderColor', 'borderWidth', 'includeInRange', 'exponentialMovingAverage',
  'barWidth', 'minBarWidth', 'maxBarWidth', 'maxLabelWidth', 'maxLabelLines', 'bins', 'binWidth',
];

void _damage(math.Random random, Object? root) {
  final List<Object> parts = _containers(root);
  final Object part = parts[random.nextInt(parts.length)];
  if (part is Map<String, Object?>) {
    final List<String> keys = part.keys.toList();
    switch (random.nextInt(4)) {
      case 0 when keys.isNotEmpty:
        part.remove(keys[random.nextInt(keys.length)]);
      case 1 when keys.isNotEmpty:
        part[keys[random.nextInt(keys.length)]] = _random(random, root);
      default:
        part[_names[random.nextInt(_names.length)]] = _random(random, root);
    }
  } else if (part is List<Object?>) {
    switch (random.nextInt(7)) {
      case 0 when part.isNotEmpty:
        part.removeAt(random.nextInt(part.length));
      case 1 when part.isNotEmpty:
        part[random.nextInt(part.length)] = _random(random, root);
      case 2:
        part.insert(random.nextInt(part.length + 1), _random(random, root));
      case 3 when part.isNotEmpty:
        // The same thing again: a date, a category or a point given twice.
        part.add(_copy(part[random.nextInt(part.length)]));
      case 4:
        part.clear();
      case 5 when part.isNotEmpty:
        // Every element the same.
        final Object? one = part[random.nextInt(part.length)];
        for (int i = 0; i < part.length; i++) {
          part[i] = _copy(one);
        }
      default:
        part.shuffle(random);
    }
  }
}

void main() {
  final List<Object?> samples = <Object?>[for (final String s in specSamples.values) jsonDecode(s)];

  testWidgets('${_rounds - _from} damaged descriptions are refused with reasons or drawn', (
    WidgetTester tester,
  ) async {
    const List<Size> sizes = <Size>[Size(320, 240), Size(120, 80), Size(700, 160)];
    final TestPointer mouse = TestPointer(3, PointerDeviceKind.mouse);
    int drawn = 0;
    int refused = 0;
    for (int round = _from; round < _rounds; round++) {
      final math.Random random = math.Random(round);
      final Object? description = _copy(samples[round % samples.length]);
      for (int hits = 1 + random.nextInt(4); hits > 0; hits--) {
        _damage(random, description);
      }
      String told() => 'round $round: $description';

      late final List<ChartSpecError> errors;
      try {
        errors = ChartSpec.check(description);
      } on Object catch (error, stack) {
        fail('check threw $error for ${told()}\n$stack');
      }
      for (final ChartSpecError error in errors) {
        expect(error.message, isNotEmpty, reason: told());
      }
      expect(ChartSpec.tryParse(description) == null, errors.isNotEmpty, reason: told());
      if (errors.isNotEmpty) {
        refused++;
        // Drawn all the same: as its problems.
        if (round % 8 == 0) {
          await tester.pumpWidget(host(JsonChart(description)));
          expect(tester.takeException(), isNull, reason: told());
          expect(find.byType(Chart), findsNothing, reason: told());
        }
        continue;
      }
      drawn++;
      final Size size = sizes[round % sizes.length];
      await tester.pumpWidget(host(JsonChart(description), size: size));
      expect(tester.takeException(), isNull, reason: 'built ${told()}');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'drawn ${told()}');
      final Offset centre = Offset(size.width / 2, size.height / 2);
      for (final Offset at in <Offset>[
        centre,
        centre + const Offset(23, -11),
        const Offset(4, 4),
      ]) {
        await tester.sendEventToBinding(mouse.hover(at));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull, reason: 'hovered ${told()}');
      }
      // The wheel, for the charts that zoom.
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, -40)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'scrolled ${told()}');
      await tester.sendEventToBinding(mouse.hover(const Offset(790, 590)));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'disposed ${told()}');
    }
    // The damage is light enough to leave charts to draw, and heavy enough to break some.
    if (_rounds - _from >= 100) {
      expect(drawn, greaterThan((_rounds - _from) ~/ 10));
      expect(refused, greaterThan((_rounds - _from) ~/ 10));
    }
  });

  test('text that is not a description is refused, whatever it is', () {
    final math.Random random = math.Random(7);
    final List<String> texts = specSamples.values.toList();
    for (int round = 0; round < 300; round++) {
      String text = texts[round % texts.length];
      // Cut off, as a stream is; or with a piece missing, doubled or replaced.
      final int at = random.nextInt(text.length);
      final int length = random.nextInt(12);
      final int end = math.min(text.length, at + length);
      text = switch (round % 4) {
        0 => text.substring(0, at),
        1 => text.substring(0, at) + text.substring(end),
        2 => text.substring(0, end) + text.substring(at),
        _ => '${text.substring(0, at)}${'}]",:[{ 9e999'[random.nextInt(13)]}${text.substring(end)}',
      };
      final List<ChartSpecError> errors = ChartSpec.check(text);
      for (final ChartSpecError error in errors) {
        expect(error.message, isNotEmpty);
      }
    }
    for (final Object? source in <Object?>[
      null, 1, 1.5, true, '', ' ', '[]', 'null', '{', '```', '```json\n```', '```\n{}', //
      <Object?>[], <String, Object?>{}, <int, int>{1: 2}, <Object?, Object?>{null: null}, //
      double.nan, DateTime(2026), const Duration(seconds: 1), Object(),
    ]) {
      expect(ChartSpec.check(source), isNotEmpty, reason: '$source');
    }
  });
}
