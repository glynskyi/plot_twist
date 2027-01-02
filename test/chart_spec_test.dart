import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';
import 'package:plot_twist/src/spec/chart_spec.dart' show specChartOf;
import 'package:plot_twist/src/spec/spec_model.dart';
import 'package:plot_twist/src/spec/spec_schema.dart';

import 'spec_samples.dart';

SpecChart read(Object? source) => specChartOf(ChartSpec.parse(source));

/// The errors of [source], each as `path: message`.
List<String> problems(Object? source) =>
    ChartSpec.check(source).map((ChartSpecError e) => '$e').toList();

Map<String, Object?> bars(Map<String, Object?> more) => <String, Object?>{
  'series': <Object?>[
    <String, Object?>{
      'type': 'bar',
      'data': <Object?>[1, 2, 3],
    },
  ],
  ...more,
};

Map<String, Object?> one(Map<String, Object?> series, [Map<String, Object?>? more]) =>
    <String, Object?>{
      'series': <Object?>[series],
      ...?more,
    };

// A validator for the part of JSON Schema the format's schema uses. It
// returns the first way [value] does not match [schema], or null.
String? mismatch(Object? value, Map<String, Object?> schema, [String path = r'$']) {
  final List<Object?>? anyOf = schema['anyOf'] as List<Object?>?;
  if (anyOf != null) {
    for (final Object? option in anyOf) {
      if (mismatch(value, option! as Map<String, Object?>, path) == null) return null;
    }
    return '$path matches none of anyOf';
  }
  final List<Object?>? allowed = schema['enum'] as List<Object?>?;
  if (allowed != null && !allowed.contains(value)) return '$path is not one of $allowed';
  switch (schema['type']) {
    case 'string':
      return value is String ? null : '$path is not a string';
    case 'number':
      return value is num ? null : '$path is not a number';
    case 'integer':
      return value is int ? null : '$path is not an integer';
    case 'boolean':
      return value is bool ? null : '$path is not a boolean';
    case 'null':
      return value == null ? null : '$path is not null';
    case 'array':
      if (value is! List<Object?>) return '$path is not an array';
      final Map<String, Object?> items = schema['items']! as Map<String, Object?>;
      for (final (int i, Object? item) in value.indexed) {
        final String? found = mismatch(item, items, '$path[$i]');
        if (found != null) return found;
      }
      return null;
    case 'object':
      if (value is! Map<String, Object?>) return '$path is not an object';
      final Map<String, Object?> properties = schema['properties']! as Map<String, Object?>;
      for (final Object? name in (schema['required'] as List<Object?>?) ?? const <Object?>[]) {
        if (!value.containsKey(name)) return '$path lacks $name';
      }
      for (final MapEntry<String, Object?> entry in value.entries) {
        final Object? property = properties[entry.key];
        if (property == null) return '$path.${entry.key} is not in the schema';
        final String? found = mismatch(
          entry.value,
          property as Map<String, Object?>,
          '$path.${entry.key}',
        );
        if (found != null) return found;
      }
      return null;
  }
  return '$path: the schema has no type';
}

// Every schema below [schema], with the path to it.
Iterable<(String, Map<String, Object?>)> schemas(
  Map<String, Object?> schema, [
  String path = r'$',
]) sync* {
  yield (path, schema);
  final Object? properties = schema['properties'];
  if (properties is Map<String, Object?>) {
    for (final MapEntry<String, Object?> entry in properties.entries) {
      yield* schemas(entry.value! as Map<String, Object?>, '$path.${entry.key}');
    }
  }
  final Object? items = schema['items'];
  if (items is Map<String, Object?>) yield* schemas(items, '$path[]');
  final Object? anyOf = schema['anyOf'];
  if (anyOf is List<Object?>) {
    for (final Object? option in anyOf) {
      yield* schemas(option! as Map<String, Object?>, '$path|');
    }
  }
}

/// [value] with every list and map as narrow as its items allow, as a
/// description written in Dart is: `<double>[1, 2]`, `<String>['a']`,
/// `<List<Object>>[...]`, `<String, Object>{...}`.
Object? typed(Object? value) {
  if (value is Map<String, Object?>) {
    final Map<String, Object?> items = value.map(
      (String key, Object? item) => MapEntry<String, Object?>(key, typed(item)),
    );
    return items.values.every((Object? item) => item != null)
        ? Map<String, Object>.from(items)
        : items;
  }
  if (value is! List<Object?>) return value;
  final List<Object?> items = value.map(typed).toList();
  if (items.isEmpty) return items;
  if (items.every((Object? item) => item is double)) return List<double>.from(items);
  if (items.every((Object? item) => item is int)) return List<int>.from(items);
  if (items.every((Object? item) => item is num)) return List<num>.from(items);
  if (items.every((Object? item) => item is String)) return List<String>.from(items);
  if (items.every((Object? item) => item is Map<String, Object?>)) {
    return List<Map<String, Object?>>.from(items);
  }
  if (items.every((Object? item) => item is List<Object?>)) return List<List<Object?>>.from(items);
  if (items.every((Object? item) => item != null)) return List<Object>.from(items);
  return items;
}

void main() {
  test('a histogram needs a flat sample and one optional sizing rule', () {
    final h = read(specSamples['histogram']);
    expect(h.x.type, SpecAxisType.linear);
    expect(h.series.single.type, SpecSeriesType.histogram);
    expect(h.series.single.binWidth, 5);
    expect(read(specSamples['histogram bins']).series.single.bins, 3);
    Map<String, Object?> hist(Map<String, Object?> options, [Map<String, Object?>? chart]) => one({
      'type': 'histogram',
      'data': [2, 1, null],
      ...options,
    }, chart);
    expect(problems(hist({})), isEmpty);
    expect(problems(hist({'bins': 4, 'binWidth': 2})), [
      'series[0].binWidth: choose either "bins" or "binWidth"',
    ]);
    for (final invalid in [0, -2, 2.5, 10001, '3']) {
      expect(problems(hist({'bins': invalid})).single, startsWith('series[0].bins:'));
    }
    expect(problems(hist({'binWidth': 0})), ['series[0].binWidth: must be greater than zero']);
    expect(
      problems(
        hist({
          'data': [
            [1, 2],
          ],
        }),
      ).single,
      startsWith('series[0].data:'),
    );
    expect(
      problems(
        hist({}, {
          'categories': ['A', 'B', 'C'],
        }),
      ),
      ['categories: a histogram needs a linear x axis'],
    );
    expect(
      problems(
        hist({}, {
          'x': {'type': 'log'},
        }),
      ),
      ['x.type: a histogram needs a linear x axis'],
    );
    expect(problems(hist({}, {'stacked': true})).single, startsWith('stacked:'));
    expect(problems(bars({'bins': 5})), isNotEmpty);
    expect(
      problems(
        one({
          'type': 'line',
          'data': [1],
          'binWidth': 2,
        }),
      ).single,
      startsWith('series[0].binWidth:'),
    );
  });

  test('adaptive angle labels apply to radar and rose charts only', () {
    final spec = read(specSamples['wrapped radar']);
    expect(spec.maxLabelWidth, 88);
    expect(spec.maxLabelLines, 2);
    expect(problems(specSamples['wrapped radar']!.replaceFirst('radar', 'rose')), isEmpty);
    expect(
      problems(bars({'maxLabelLines': 2})).single,
      startsWith('maxLabelLines: does not apply'),
    );
    expect(problems(specSamples['wrapped radar']!.replaceFirst('88', '0')), [
      'maxLabelWidth: must be greater than zero',
    ]);
    expect(
      problems(specSamples['wrapped radar']!.replaceFirst('": 2', '": 0')).single,
      startsWith('maxLabelLines:'),
    );
  });

  test('bar widths in logical pixels belong to the chart and must be consistent', () {
    expect(read(bars({})).barWidth, isNull);
    expect(read(specSamples['sized bars']).barWidth, const BarWidth.fixed(14));
    expect(read(specSamples['timeline']).barWidth, const BarWidth(min: 6, max: 20));
    expect(read(bars({'minBarWidth': 8})).barWidth, const BarWidth(min: 8));
    expect(read(bars({'maxBarWidth': 18})).barWidth, const BarWidth(max: 18));
    for (final key in ['barWidth', 'minBarWidth', 'maxBarWidth']) {
      expect(problems(bars({key: 0})), ['$key: must be greater than zero']);
      expect(problems(bars({key: -1})), ['$key: must be greater than zero']);
      expect(problems(bars({key: '10'})).single, startsWith('$key: expected'));
      expect(
        problems(
          one(
            {
              'type': 'line',
              'data': [1, 2],
            },
            {key: 10},
          ),
        ),
        ['$key: needs a bar or timeline series'],
      );
    }
    expect(problems(bars({'barWidth': 12, 'maxBarWidth': 20})), [
      'barWidth: use a fixed width or the limits "minBarWidth" and "maxBarWidth"',
    ]);
    expect(problems(bars({'minBarWidth': 24, 'maxBarWidth': 12})), [
      'maxBarWidth: must be at least minBarWidth, which is 24',
    ]);
  });

  group('reading', () {
    test('a description written in Dart, with typed lists and maps, reads as its JSON', () {
      for (final MapEntry<String, String> sample in specSamples.entries) {
        final Object? decoded = jsonDecode(sample.value);
        final Object? written = typed(decoded);
        expect(problems(written), problems(decoded), reason: sample.key);
        expect(problems(written), isEmpty, reason: sample.key);
        expect(read(written).series.length, read(decoded).series.length, reason: sample.key);
      }
      // And a damaged one is refused with the same reasons.
      expect(
        problems(<String, Object>{
          'series': <Map<String, Object>>[
            <String, Object>{
              'type': 'line',
              'data': <double>[1, 2, 3],
            },
            <String, Object>{
              'type': 'treemap',
              'data': <double>[1, 2],
            },
          ],
        }),
        isNotEmpty,
      );
      expect(
        problems(<String, Object>{
          'series': <Map<String, Object>>[
            <String, Object>{
              'type': 'timeline',
              'data': <List<Object>>[
                <Object>['Design', '2026-03-09', '2026-03-02'],
              ],
            },
          ],
        }),
        <String>['series[0].data[0][2]: must not be before the start, which is "2026-03-09"'],
      );
    });

    test('every sample is a description without problems', () {
      for (final MapEntry<String, String> sample in specSamples.entries) {
        expect(problems(sample.value), isEmpty, reason: sample.key);
      }
    });

    test('a string, the object it decodes to and a ChartSpec are read alike', () {
      final String text = specSamples['bars']!;
      final ChartSpec spec = ChartSpec.parse(text);
      expect(spec.title, 'Revenue by quarter');
      expect(ChartSpec.parse(jsonDecode(text)).title, 'Revenue by quarter');
      expect(ChartSpec.parse(spec), same(spec));
      expect(ChartSpec.tryParse(spec), same(spec));
      expect(ChartSpec.check(spec), isEmpty);
    });

    test('a string may be wrapped in a Markdown code fence', () {
      final String text = specSamples['bars']!;
      expect(ChartSpec.parse('```json\n$text\n```').title, 'Revenue by quarter');
      expect(ChartSpec.parse('  ```\n$text\n```\n').title, 'Revenue by quarter');
    });

    test('a property that is null counts as left out', () {
      final SpecChart chart = read(
        bars(<String, Object?>{
          'title': null,
          'categories': null,
          'x': null,
          'y': <String, Object?>{'min': null, 'prefix': null},
          'legend': null,
          'referenceLines': null,
        }),
      );
      expect(chart.title, isNull);
      expect(chart.y.min, isNull);
      expect(chart.legend, isNull);
    });

    test('the title and the description are exposed', () {
      final ChartSpec spec = ChartSpec.parse(
        bars(<String, Object?>{'title': 'Sales', 'description': 'Sales rose every month.'}),
      );
      expect(spec.title, 'Sales');
      expect(spec.description, 'Sales rose every month.');
    });

    test('parse throws a FormatException that lists the problems; tryParse returns null', () {
      const String bad = '{"series": [{"type": "bars", "data": [1]}]}';
      expect(ChartSpec.tryParse(bad), isNull);
      expect(
        () => ChartSpec.parse(bad),
        throwsA(
          isA<ChartSpecException>()
              .having((ChartSpecException e) => e.errors, 'errors', hasLength(1))
              .having((ChartSpecException e) => e.source, 'source', bad)
              .having(
                (ChartSpecException e) => e.message,
                'message',
                startsWith('series[0].type: expected one of "line", "area", "bar"'),
              ),
        ),
      );
      expect(() => ChartSpec.parse(bad), throwsFormatException);
    });

    test('colours are hex strings with three, four, six or eight digits', () {
      Color? of(String text) => read(
        one(<String, Object?>{
          'type': 'line',
          'data': <Object?>[1],
          'color': text,
        }),
      ).series.first.color;
      expect(of('#4E79A7'), const Color(0xFF4E79A7));
      expect(of('#4e79a780'), const Color(0x804E79A7));
      expect(of('#fa0'), const Color(0xFFFFAA00));
      expect(of('#fa08'), const Color(0x88FFAA00));
      expect(
        problems(
          one(<String, Object?>{
            'type': 'line',
            'data': <Object?>[1],
            'color': 'blue',
          }),
        ),
        <String>[
          'series[0].color: expected a colour as a hex string such as "#4E79A7", got the string '
              '"blue"',
        ],
      );
    });
  });

  test('a moving average takes a whole number of rows on a line', () {
    String line(Object? window) =>
        '{"series":[{"type":"line","data":[1,2,3],"movingAverage":${jsonEncode(window)}}]}';
    expect(read(line(null)).series.single.movingAverage, isNull);
    expect(read(line(3.0)).series.single.movingAverage, 3);
    for (final Object invalid in <Object>[0, -1, 4, 1.5, '2', true]) {
      expect(
        problems(line(invalid)).single,
        startsWith('series[0].movingAverage: expected a whole number from 1 to 3'),
      );
    }
    expect(
      problems(line(2).replaceFirst('[1,2,3]', '[]')).single,
      'series[0].movingAverage: needs at least one row of data',
    );
    expect(
      problems(line(2).replaceFirst('line', 'bar')).single,
      'series[0].movingAverage: applies to "line" series only, not to "bar"',
    );
  });

  test('an EMA takes one period on a line and cannot share it with an SMA', () {
    String line(Object? window, {Object? simple}) =>
        '{"series":[{"type":"line","data":[1,2,3],"movingAverage":${jsonEncode(simple)},'
        '"exponentialMovingAverage":${jsonEncode(window)}}]}';
    expect(read(line(null, simple: 2)).series.single.exponentialMovingAverage, isNull);
    expect(read(line(3.0)).series.single.exponentialMovingAverage, 3);
    for (final Object invalid in <Object>[0, -1, 4, 1.5, '2', true]) {
      expect(
        problems(line(invalid)).single,
        startsWith('series[0].exponentialMovingAverage: expected a whole number from 1 to 3'),
      );
    }
    expect(
      problems(line(2, simple: 3)).single,
      'series[0].exponentialMovingAverage: cannot be combined with "movingAverage" on one line',
    );
    expect(
      problems(line(2).replaceFirst('[1,2,3]', '[]')).single,
      'series[0].exponentialMovingAverage: needs at least one row of data',
    );
    expect(
      problems(line(2).replaceFirst('line', 'bar')).single,
      'series[0].exponentialMovingAverage: applies to "line" series only, not to "bar"',
    );
  });

  group('positions', () {
    test('plain values of bars lie on a category axis and are numbered from 1', () {
      final SpecChart chart = read(bars(const <String, Object?>{}));
      expect(chart.kind, SpecKind.cartesian);
      expect(chart.x.type, SpecAxisType.category);
      expect(chart.x.categories, <String>['1', '2', '3']);
      expect(chart.x.fixedBands, isFalse);
      expect(chart.series.first.xs, <double>[0, 1, 2]);
    });

    test('plain values of a line lie on a linear axis', () {
      final SpecChart chart = read(
        one(<String, Object?>{
          'type': 'line',
          'data': <Object?>[4, null, 6],
        }),
      );
      expect(chart.x.type, SpecAxisType.linear);
      expect(chart.x.categories, isNull);
      expect(chart.series.first.xs, <double>[0, 1, 2]);
      expect(chart.series.first.columns.first[1], isNaN);
    });

    test('categories name the positions and are all shown', () {
      final SpecChart chart = read(
        bars(<String, Object?>{
          'categories': <Object?>['a', 'b', 'c', 'd'],
        }),
      );
      expect(chart.x.type, SpecAxisType.category);
      expect(chart.x.categories, <String>['a', 'b', 'c', 'd']);
      expect(chart.x.fixedBands, isTrue);
    });

    test('names as x values become categories in the order they first appear', () {
      final SpecChart chart = read(<String, Object?>{
        'series': <Object?>[
          <String, Object?>{
            'type': 'line',
            'data': <Object?>[
              <Object?>['Tue', 2],
              <Object?>['Mon', 1],
            ],
          },
          <String, Object?>{
            'type': 'line',
            'data': <Object?>[
              <Object?>['Mon', 5],
              <Object?>['Wed', 7],
            ],
          },
        ],
      });
      expect(chart.x.type, SpecAxisType.category);
      expect(chart.x.categories, <String>['Tue', 'Mon', 'Wed']);
      expect(chart.series[0].xs, <double>[0, 1]);
      expect(chart.series[1].xs, <double>[1, 2]);
    });

    test('rows that name a category of the chart are put in its order', () {
      final SpecChart chart = read(<String, Object?>{
        'categories': <Object?>['Mon', 'Tue', 'Wed'],
        'series': <Object?>[
          <String, Object?>{
            'type': 'bar',
            'data': <Object?>[
              <Object?>['Wed', 3],
              <Object?>['Mon', 1],
              <Object?>[1, 2],
            ],
          },
        ],
      });
      expect(chart.series.first.xs, <double>[0, 1, 2]);
      expect(chart.series.first.columns.first, <double>[1, 2, 3]);
    });

    test('dates as x values make a time axis, sorted', () {
      final SpecChart chart = read(
        one(<String, Object?>{
          'type': 'line',
          'data': <Object?>[
            <Object?>['2026-03-02', 2],
            <Object?>['2026-03-01', 1],
            <Object?>['2026-03-03T12:00:00Z', 3],
          ],
        }),
      );
      expect(chart.x.type, SpecAxisType.time);
      expect(chart.series.first.xs, <double>[
        DateTime(2026, 3).millisecondsSinceEpoch.toDouble(),
        DateTime(2026, 3, 2).millisecondsSinceEpoch.toDouble(),
        DateTime.utc(2026, 3, 3, 12).millisecondsSinceEpoch.toDouble(),
      ]);
      expect(chart.series.first.columns.first, <double>[1, 2, 3]);
    });

    test('a time axis takes milliseconds too, and dates as its ends', () {
      final SpecChart chart = read(
        one(
          <String, Object?>{
            'type': 'line',
            'data': <Object?>[
              <Object?>[1000, 1],
              <Object?>[2000, 2],
            ],
          },
          <String, Object?>{
            'x': <String, Object?>{'type': 'time', 'min': '2026-01-01', 'max': 5000000000000},
          },
        ),
      );
      expect(chart.x.type, SpecAxisType.time);
      expect(chart.x.min, DateTime(2026).millisecondsSinceEpoch.toDouble());
      expect(chart.x.max, 5000000000000);
    });

    test('numbers as x values make a linear axis, or the one the description names', () {
      Map<String, Object?> spec(String? type) => one(
        <String, Object?>{
          'type': 'scatter',
          'data': <Object?>[
            <Object?>[10, 1],
            <Object?>[1, 2],
          ],
        },
        <String, Object?>{
          if (type != null) 'x': <String, Object?>{'type': type},
        },
      );
      expect(read(spec(null)).x.type, SpecAxisType.linear);
      expect(read(spec('log')).x.type, SpecAxisType.log);
      expect(read(spec(null)).series.first.xs, <double>[1, 10]);
    });

    test('sorting bubbles keeps the order at equal x and the size of each point', () {
      final SpecSeries bubbles = read(
        one(<String, Object?>{
          'type': 'scatter',
          'data': <List<int>>[
            for (int i = 0; i < 60; i++) <int>[i % 3, i, 100 - i],
          ],
        }),
      ).series.single;
      for (int i = 0; i < 60; i++) {
        final int x = i ~/ 20;
        final int row = x + 3 * (i % 20);
        expect(bubbles.xs[i], x);
        expect(bubbles.columns[0][i], row);
        expect(bubbles.columns[1][i], 100 - row);
      }
    });

    test('a range is read low before high, and a bubble with its size', () {
      final SpecChart chart = read(<String, Object?>{
        'series': <Object?>[
          <String, Object?>{
            'type': 'bar',
            'data': <Object?>[
              <Object?>[0, 3, 9],
            ],
          },
          <String, Object?>{
            'type': 'scatter',
            'data': <Object?>[
              <Object?>[0, 5, 40],
            ],
          },
        ],
      });
      expect(chart.series[0].isRange, isTrue);
      expect(chart.series[0].columns, <List<double>>[
        <double>[9],
        <double>[3],
      ]);
      expect(chart.series[1].isSized, isTrue);
      expect(chart.series[1].columns, <List<double>>[
        <double>[5],
        <double>[40],
      ]);
    });

    test('percent is a stacking mode and only applies to stackable series', () {
      final SpecChart spec = read(bars({'stacked': 'percent'}));
      expect(spec.stacked, isTrue);
      expect(spec.percent, isTrue);
      expect(spec.stacks, [
        [0],
      ]);
      expect(read(bars({'stacked': true})).percent, isFalse);
      expect(read(bars({'stacked': false})).stacked, isFalse);
      expect(problems('{"stacked":"percent","series":[{"type":"line","data":[1]}]}'), [
        'stacked: "percent" needs a bar, area or rose series',
      ]);
      expect(problems('{"stacked":"percent","series":[{"type":"area","data":[[1,2,3]]}]}'), [
        'series[0].data: a stacked series has one value for each position, not a range',
      ]);
      expect(
        problems(
          bars({
            'stacked': 'percent',
            'y': {'type': 'log'},
          }),
        ),
        ['y.type: a 100% stack needs a linear value axis'],
      );
    });

    test('a negative share points to the original input before sorting or alignment', () {
      expect(
        problems('''
        {"stacked":"percent","series":[
          {"type":"bar","data":[[8,-5],[2,1]]},
          {"type":"bar","data":[3,-2]},
          {"type":"line","data":[-7,1]}
        ]}
      '''),
        [
          'series[0].data[0][1]: a 100% stack cannot contain negative values',
          'series[1].data[1]: a 100% stack cannot contain negative values',
        ],
      );
    });

    test('stacked series get the same rows', () {
      final SpecChart chart = read(<String, Object?>{
        'stacked': true,
        'series': <Object?>[
          <String, Object?>{
            'type': 'area',
            'data': <Object?>[
              <Object?>[1, 10],
              <Object?>[3, 30],
            ],
          },
          <String, Object?>{
            'type': 'area',
            'data': <Object?>[
              <Object?>[2, 5],
              <Object?>[3, 6],
            ],
          },
        ],
      });
      expect(chart.series[0].xs, <double>[1, 2, 3]);
      expect(chart.series[1].xs, <double>[1, 2, 3]);
      expect(chart.series[0].columns.first[1], isNaN);
      expect(chart.series[1].columns.first[0], isNaN);
      expect(chart.series[1].columns.first.sublist(1), <double>[5, 6]);
    });

    test('a pie takes its names from its rows, and has none when it is given none', () {
      final SpecChart named = read(
        one(<String, Object?>{
          'type': 'pie',
          'data': <Object?>[
            <Object?>['Rent', 1200],
            <Object?>['Food', 640],
          ],
        }),
      );
      expect(named.kind, SpecKind.pie);
      expect(named.x.categories, <String>['Rent', 'Food']);
      expect(named.series.first.columns.first, <double>[1200, 640]);
      final SpecChart plain = read(
        one(<String, Object?>{
          'type': 'pie',
          'data': <Object?>[3, null, 1],
        }),
      );
      expect(plain.x.categories, isNull);
      expect(plain.series.first.columns.first, <double>[3, 0, 1]);
    });

    test('without categories a number on a category axis is a name like any other', () {
      final SpecChart years = read(<String, Object?>{
        'x': <String, Object?>{'type': 'category'},
        'series': <Object?>[
          <String, Object?>{
            'type': 'bar',
            'data': <Object?>[
              <Object?>[2020, 5],
              <Object?>[2021.0, 7],
              <Object?>[2021.5, 8],
            ],
          },
        ],
        'referenceLines': <Object?>[
          <String, Object?>{'x': 2021},
        ],
      });
      expect(years.x.type, SpecAxisType.category);
      expect(years.x.categories, <String>['2020', '2021', '2021.5']);
      expect(years.series.first.xs, <double>[0, 1, 2]);
      expect(years.lines.single.value, 1);
      // Among names too, and in a pie: no room is made for the slices before it.
      final SpecChart pie = read(
        one(<String, Object?>{
          'type': 'pie',
          'data': <Object?>[
            <Object?>['Rent', 1200],
            <Object?>[1e15, 520],
            <Object?>['Fun', 230],
          ],
        }),
      );
      expect(pie.x.categories, <String>['Rent', '1000000000000000', 'Fun']);
      expect(pie.series.first.columns.first, <double>[1200, 520, 230]);
    });

    test('a radar series has a value for each category, in their order', () {
      final SpecChart chart = read(<String, Object?>{
        'categories': <Object?>['Speed', 'Range', 'Price'],
        'series': <Object?>[
          <String, Object?>{
            'type': 'radar',
            'data': <Object?>[
              <Object?>['Price', 4],
              <Object?>['Speed', 8],
              <Object?>['Range', 6],
            ],
          },
        ],
      });
      expect(chart.kind, SpecKind.radial);
      expect(chart.series.first.columns.first, <double>[8, 6, 4]);
    });

    test('a calendar keeps its days by date; null leaves a day out', () {
      final SpecChart chart = read(
        one(<String, Object?>{
          'type': 'calendar',
          'weekStart': 'sunday',
          'data': <Object?>[
            <Object?>['2026-03-02', 4],
            <Object?>['2026-03-03T23:30:00', null],
          ],
        }),
      );
      final SpecSeries series = chart.series.first;
      expect(chart.kind, SpecKind.calendar);
      expect(series.sundayFirst, isTrue);
      expect(series.days[DateTime.utc(2026, 3, 2)], 4);
      expect(series.days[DateTime.utc(2026, 3, 3)], isNaN);
    });

    test('a heatmap is a list of numbers for each of its rows', () {
      final SpecChart chart = read(<String, Object?>{
        'categories': <Object?>['a', 'b', 'c'],
        'series': <Object?>[
          <String, Object?>{
            'type': 'heatmap',
            'rows': <Object?>['x', 'y'],
            'steps': 3,
            'data': <Object?>[
              <Object?>[1, 2, null],
              <Object?>[4, 5, 6],
            ],
          },
        ],
      });
      final SpecSeries series = chart.series.first;
      expect(chart.kind, SpecKind.heatmap);
      expect(chart.x.categories, <String>['a', 'b', 'c']);
      expect(series.rows, <String>['x', 'y']);
      expect(series.steps, 3);
      expect(series.columns[1], <double>[4, 5, 6]);
      expect(series.columns[0][2], isNaN);
    });

    test('a gauge with zones has a needle', () {
      final SpecSeries plain = read(one(<String, Object?>{'type': 'gauge', 'value': 72})).series[0];
      expect(plain.value, 72);
      expect(plain.needle, isFalse);
      final SpecSeries dial = read(
        one(<String, Object?>{
          'type': 'gauge',
          'value': 21,
          'zones': <Object?>[
            <String, Object?>{'from': 10, 'to': 18, 'color': '#4E79A7'},
          ],
        }),
      ).series[0];
      expect(dial.needle, isTrue);
      expect(dial.zones.single.to, 18);
    });

    test('a second value axis is there when a series is on it', () {
      expect(read(bars(const <String, Object?>{})).y2, isNull);
      final SpecChart chart = read(<String, Object?>{
        'series': <Object?>[
          <String, Object?>{
            'type': 'bar',
            'data': <Object?>[1],
          },
          <String, Object?>{
            'type': 'line',
            'data': <Object?>[2],
            'axis': 'y2',
          },
        ],
      });
      expect(chart.y2, isNotNull);
      expect(chart.series[1].onY2, isTrue);
    });
  });

  group('problems', () {
    test('what is not a description', () {
      expect(problems('{"series": [').single, startsWith('not valid JSON: '));
      expect(problems('[1, 2]'), <String>[
        'expected a JSON object with a "series" list, got a list',
      ]);
      expect(problems(null), <String>['expected a JSON object with a "series" list, got null']);
      expect(problems('{}'), <String>[
        'series: is required: a list with at least one series, such as '
            '[{"type": "bar", "data": [3, 5, 4]}]',
      ]);
      expect(problems('{"series": []}'), <String>[
        'series: needs a list with at least one series, such as '
            '[{"type": "bar", "data": [3, 5, 4]}]',
      ]);
      expect(problems('{"series": {}}'), <String>['series: expected a list, got an object']);
      expect(problems('{"series": [3]}'), <String>[
        'series[0]: expected an object with a "type", got the number 3',
      ]);
      expect(problems(bars(<String, Object?>{'version': 2})), <String>[
        'version: expected 1, the version of the format this plot_twist reads, got the number 2',
      ]);
    });

    test('a property with an unknown name', () {
      expect(problems(bars(<String, Object?>{'colour': '#fff'})), <String>[
        'colour: unknown property; did you mean "colors"?',
      ]);
      expect(problems(bars(<String, Object?>{'background': '#fff'})), <String>[
        'background: unknown property; the properties here are "version", "title", "description", '
            '"categories", "x", "y", "y2", "series", "stacked", "horizontal", "barWidth", '
            '"minBarWidth", "maxBarWidth", "maxLabelWidth", "maxLabelLines", "legend", "tooltip", "zoom", "grid", "animate", '
            '"colors", "referenceLines", "referenceBands"',
      ]);
      expect(problems(bars(<String, Object?>{'Title': 'x'})), <String>[
        'Title: unknown property; did you mean "title"?',
      ]);
      expect(problems(bars(<String, Object?>{'labels': <Object?>[]})), <String>[
        'labels: unknown property; did you mean "categories"?',
      ]);
      expect(
        problems(
          one(<String, Object?>{
            'type': 'bar',
            'data': <Object?>[1],
            'colour': '#fff',
            'label': 'A',
          }),
        ),
        <String>[
          'series[0].colour: unknown property; did you mean "color"?',
          'series[0].label: unknown property; did you mean "name"?',
        ],
      );
      expect(
        problems(
          bars(<String, Object?>{
            'y': <String, Object?>{'unit': '%'},
          }),
        ),
        <String>['y.unit: unknown property; did you mean "suffix"?'],
      );
    });

    test('a value of the wrong kind', () {
      expect(
        problems(
          bars(<String, Object?>{
            'title': 3,
            'stacked': 'yes',
            'legend': 'under',
            'categories': <Object?>['a', 2, 'c'],
            'colors': <Object?>['#123', 'red'],
          }),
        ),
        <String>[
          'categories[1]: expected a string, got the number 2',
          'stacked: expected true, false or "percent", got the string "yes"',
          'legend: expected one of "top", "bottom", "left", "right", "none", got the string '
              '"under"',
          'title: expected a string, got the number 3',
          'colors[1]: expected a colour as a hex string such as "#4E79A7", got the string "red"',
        ],
      );
    });

    test('a series without what it needs', () {
      expect(problems(one(<String, Object?>{'data': <Object?>[]})), <String>[
        'series[0].type: is required: one of "line", "area", "bar", "scatter", "candlestick", '
            '"heatmap", "calendar", "pie", "radar", "rose", "gauge", "treemap", "timeline", "histogram"',
      ]);
      expect(problems(one(<String, Object?>{'type': 'line'})), <String>[
        'series[0].data: is required: a list of numbers such as [12, 15, 9], or of [x, y] rows',
      ]);
      expect(problems(one(<String, Object?>{'type': 'candlestick'})), <String>[
        'series[0].data: is required: a list of [x, open, high, low, close] rows, such as '
            '[["2026-03-02", 10, 12, 9, 11]]',
      ]);
      expect(problems(one(<String, Object?>{'type': 'gauge'})), <String>[
        'series[0].value: is required: the number the gauge shows',
      ]);
      expect(
        problems(
          one(<String, Object?>{
            'type': 'gauge',
            'value': 3,
            'data': <Object?>[3],
          }),
        ),
        <String>[
          'series[0].data: applies to "line", "area", "bar", "scatter", "candlestick", "heatmap", '
              '"calendar", "pie", "radar", "rose", "treemap", "timeline", "histogram" series only, not to '
              '"gauge"',
        ],
      );
      expect(
        problems(
          one(<String, Object?>{
            'type': 'bar',
            'data': <Object?>[1],
            'hole': 0.5,
            'curve': 'smooth',
          }),
        ),
        <String>[
          'series[0].curve: applies to "line", "area" series only, not to "bar"',
          'series[0].hole: applies to "pie" series only, not to "bar"',
        ],
      );
    });

    test('data that cannot be read', () {
      List<String> of(String type, Object? data) =>
          problems(one(<String, Object?>{'type': type, 'data': data}));
      expect(of('line', <Object?>[1, '2', 3]), <String>[
        'series[0].data[1]: expected a number or null, got the string "2"',
      ]);
      expect(
        of('line', <Object?>[
          1,
          <Object?>[2, 3],
        ]),
        <String>[
          'series[0].data[1]: expected a number or null, got a list; write every value as a row '
              'or none',
        ],
      );
      expect(
        of('line', <Object?>[
          <Object?>[0, 1],
          5,
        ]),
        <String>[
          'series[0].data[1]: expected [x, y], got the number 5; write every value as a row or '
              'none',
        ],
      );
      expect(
        of('line', <Object?>[
          <Object?>[0, 1, 2],
        ]),
        <String>['series[0].data[0]: expected [x, y], got a row of 3 values'],
      );
      expect(
        of('bar', <Object?>[
          <Object?>[0, 1],
          <Object?>[1, 2, 3],
        ]),
        <String>['series[0].data[1]: has 3 values but the first row has 2'],
      );
      expect(
        of('scatter', <Object?>[
          <Object?>[true, 1],
        ]),
        <String>['series[0].data[0][0]: expected a number, a name or a date, got true'],
      );
      expect(
        of('scatter', <Object?>[
          <Object?>[1, 'high'],
        ]),
        <String>['series[0].data[0][1]: expected a number or null, got the string "high"'],
      );
      expect(of('candlestick', <Object?>[10, 11]), <String>[
        'series[0].data: expected a list of [x, open, high, low, close] rows, such as '
            '[["2026-03-02", 10, 12, 9, 11]]',
      ]);
      expect(of('heatmap', <Object?>[1, 2]), <String>[
        'series[0].data[0]: expected a list of numbers, got the number 1',
      ]);
      expect(
        of('heatmap', <Object?>[
          <Object?>[1, 2],
          <Object?>[3],
        ]),
        <String>['series[0].data[1]: has 1 values but the first row has 2'],
      );
      expect(
        of('calendar', <Object?>[
          <Object?>['next week', 2],
        ]),
        <String>[
          'series[0].data[0][0]: expected a date such as "2026-03-01", got the string "next week"',
        ],
      );
      expect(of('pie', <Object?>[3, -1]), <String>[
        'series[0].data[1]: a slice cannot be negative, got -1',
      ]);
    });

    test('positions that do not fit the axis', () {
      expect(
        problems(
          bars(<String, Object?>{
            'categories': <Object?>['a', 'b'],
          }),
        ),
        <String>['series[0].data: has 3 values but there are 2 categories'],
      );
      expect(
        problems(<String, Object?>{
          'categories': <Object?>['a', 'b', 'a'],
          'series': <Object?>[
            <String, Object?>{
              'type': 'bar',
              'data': <Object?>[
                <Object?>['c', 1],
              ],
            },
          ],
        }),
        <String>[
          'categories[2]: "a" is given twice',
          'series[0].data[0][0]: "c" is not one of the categories: "a", "b", "a"',
        ],
      );
      expect(
        problems(<String, Object?>{
          'categories': <Object?>['a', 'b'],
          'series': <Object?>[
            <String, Object?>{
              'type': 'bar',
              'data': <Object?>[
                <Object?>[2, 1],
              ],
            },
          ],
        }),
        <String>[
          'series[0].data[0][0]: expected the name of a category or its place from 0 to 1, got '
              'the number 2',
        ],
      );
      expect(
        problems(
          one(<String, Object?>{
            'type': 'bar',
            'data': <Object?>[
              <Object?>['a', 1],
              <Object?>['a', 2],
            ],
          }),
        ),
        <String>['series[0].data[1][0]: the string "a" is given twice in this series'],
      );
      expect(
        problems(
          one(
            <String, Object?>{
              'type': 'line',
              'data': <Object?>[
                <Object?>['a', 1],
              ],
            },
            <String, Object?>{
              'x': <String, Object?>{'type': 'linear'},
            },
          ),
        ),
        <String>[
          'series[0].data[0][0]: expected a number, got the string "a"; for names set x.type to '
              '"category", for dates to "time"',
        ],
      );
      expect(
        problems(
          one(
            <String, Object?>{
              'type': 'line',
              'data': <Object?>[
                <Object?>['soon', 1],
              ],
            },
            <String, Object?>{
              'x': <String, Object?>{'type': 'time'},
            },
          ),
        ),
        <String>[
          'series[0].data[0][0]: expected a date such as "2026-03-01" or '
              '"2026-03-01T14:30:00Z", or milliseconds since 1970, got the string "soon"',
        ],
      );
      expect(
        problems(
          bars(<String, Object?>{
            'categories': <Object?>['a', 'b', 'c'],
            'x': <String, Object?>{'type': 'time'},
          }),
        ),
        <String>['x.type: is "time" but the chart has categories; leave one of the two out'],
      );
      expect(
        problems(<String, Object?>{
          'categories': <Object?>['Speed', 'Range'],
          'series': <Object?>[
            <String, Object?>{
              'type': 'radar',
              'data': <Object?>[8],
            },
            <String, Object?>{
              'type': 'radar',
              'data': <Object?>[
                <Object?>['Speed', 8],
              ],
            },
          ],
        }),
        <String>[
          'series[0].data: has 1 value but there are 2 categories',
          'series[1].data: has no value for "Range"',
        ],
      );
    });

    test('series that cannot share a chart', () {
      expect(
        problems(<String, Object?>{
          'series': <Object?>[
            <String, Object?>{
              'type': 'bar',
              'data': <Object?>[1],
            },
            <String, Object?>{
              'type': 'pie',
              'data': <Object?>[1],
            },
          ],
        }),
        <String>[
          'series[1].type: a "pie" series cannot share a chart with a "bar" series; give it a '
              'chart of its own',
        ],
      );
      expect(
        problems(<String, Object?>{
          'series': <Object?>[
            <String, Object?>{
              'type': 'pie',
              'data': <Object?>[1],
            },
            <String, Object?>{
              'type': 'pie',
              'data': <Object?>[2],
            },
          ],
        }),
        <String>['series[1]: a pie chart has one series; give this one a chart of its own'],
      );
    });

    test('properties another kind of chart has', () {
      expect(
        problems(
          one(
            <String, Object?>{
              'type': 'pie',
              'data': <Object?>[1, 2],
            },
            <String, Object?>{
              'zoom': true,
              'stacked': true,
              'x': <String, Object?>{'title': 'Share'},
              'y': <String, Object?>{'min': 0, 'suffix': '%'},
            },
          ),
        ),
        <String>[
          'x: does not apply to a pie chart',
          'stacked: does not apply to a pie chart',
          'zoom: does not apply to a pie chart',
          'y.min: does not apply to a pie chart',
        ],
      );
      expect(
        problems(
          one(
            <String, Object?>{'type': 'gauge', 'value': 1},
            <String, Object?>{
              'categories': <Object?>['a'],
            },
          ),
        ),
        <String>['categories: does not apply to a gauge'],
      );
    });

    test('axes', () {
      expect(
        problems(
          bars(<String, Object?>{
            'x': <String, Object?>{'min': 0},
            'y': <String, Object?>{'type': 'time', 'min': 5, 'max': 5},
            'y2': <String, Object?>{'type': 'log', 'min': 0},
          }),
        ),
        <String>[
          'x.min: does not apply to a category axis',
          'y.type: a value axis is "linear" or "log", got "time"',
          'y.max: must be more than min, which is 5',
          'y2.min: expected a number 5e-324 or more, got the number 0',
        ],
      );
      expect(
        problems(
          bars(<String, Object?>{
            'x': <String, Object?>{'type': 'bands'},
          }),
        ),
        <String>[
          'x.type: expected one of "linear", "log", "time", "category", got the string "bands"',
        ],
      );
    });

    test('lying and stacked bars', () {
      expect(
        problems(<String, Object?>{
          'horizontal': true,
          'series': <Object?>[
            <String, Object?>{
              'type': 'bar',
              'data': <Object?>[1],
            },
            <String, Object?>{
              'type': 'line',
              'data': <Object?>[1],
              'axis': 'y2',
            },
          ],
        }),
        <String>[
          'horizontal: applies to a chart of bars only, and series[1] is a "line" series',
          'horizontal: a chart of horizontal bars has one value axis: leave "y2" out',
        ],
      );
      expect(
        problems(<String, Object?>{
          'stacked': true,
          'series': <Object?>[
            <String, Object?>{
              'type': 'bar',
              'data': <Object?>[
                <Object?>[0, 1, 2],
              ],
            },
          ],
        }),
        <String>['series[0].data: a stacked series has one value for each position, not a range'],
      );
    });

    test('reference lines', () {
      expect(
        problems(
          bars(<String, Object?>{
            'categories': <Object?>['a', 'b', 'c'],
            'referenceLines': <Object?>[
              <String, Object?>{'label': 'Goal'},
              <String, Object?>{'x': 1, 'y': 2},
              <String, Object?>{'x': 'd'},
              <String, Object?>{'y': 2, 'axis': 'y2'},
              <String, Object?>{'x': true},
              7,
            ],
          }),
        ),
        <String>[
          'referenceLines[0]: needs either "y", for a horizontal line, or "x", for a vertical one',
          'referenceLines[1]: needs either "y", for a horizontal line, or "x", for a vertical one',
          'referenceLines[2].x: "d" is not one of the categories: "a", "b", "c"',
          'referenceLines[3].axis: is "y2" but no series is on that axis',
          'referenceLines[4].x: expected a number, the name of a category or a date, got true',
          'referenceLines[5]: expected an object with a "y" or an "x", got the number 7',
        ],
      );
    });

    test('reference bands report the exact end, scale or style in error', () {
      final errors = ChartSpec.check(
        bars({
          'categories': ['A', 'B', 'C'],
          'referenceBands': [
            4,
            {'label': 'Missing'},
            {
              'x': ['A', 'C'],
              'y': [1, 2],
            },
            {'y': 3},
            {
              'y': [2],
            },
            {
              'y': [2, 1],
            },
            {
              'y': [2, 2],
            },
            {
              'y': [null, 'nine'],
            },
            {
              'x': ['C', 'A'],
            },
            {
              'x': ['A', 'D'],
            },
            {
              'x': ['B', 'C'],
              'axis': 'y2',
            },
            {
              'y': [1, 2],
              'axis': 'y2',
            },
            {
              'x': [true, double.infinity],
            },
            {
              'y': [1, 2],
              'borderColor': 'red',
              'borderWidth': -1,
              'dash': 1,
              'includeInRange': 1,
            },
          ],
        }),
      );
      expect(errors.map((e) => e.path), [
        'referenceBands[0]',
        'referenceBands[1]',
        'referenceBands[2]',
        'referenceBands[3].y',
        'referenceBands[4].y',
        'referenceBands[5].y[1]',
        'referenceBands[6].y[1]',
        'referenceBands[7].y[0]',
        'referenceBands[7].y[1]',
        'referenceBands[8].x[1]',
        'referenceBands[9].x[1]',
        'referenceBands[10].axis',
        'referenceBands[11].axis',
        'referenceBands[12].x[0]',
        'referenceBands[12].x[1]',
        'referenceBands[13].borderColor',
        'referenceBands[13].borderWidth',
        'referenceBands[13].dash',
        'referenceBands[13].includeInRange',
      ]);
      expect(problems('{"series":[{"type":"pie","data":[1]}], "referenceBands":[]}'), [
        'referenceBands: does not apply to a pie chart',
      ]);
    });

    test('band ends must exist on their own scale', () {
      expect(
        ChartSpec.check({
          'series': [
            {
              'type': 'line',
              'data': [
                [1, 1],
                [2, 2],
              ],
              'axis': 'y2',
            },
          ],
          'x': {'type': 'log'},
          'y2': {'type': 'log'},
          'referenceBands': [
            {
              'y': [-1, 1],
            },
            {
              'y': [0, 3],
              'axis': 'y2',
            },
            {
              'x': [-100, 2],
            },
          ],
        }).map((e) => e.path),
        ['referenceBands[1].y[0]', 'referenceBands[2].x[0]'],
      );
      expect(
        ChartSpec.check({
          'series': [
            {
              'type': 'line',
              'data': [
                ['2026-03-01', 10],
                ['2026-03-03', 12],
              ],
            },
          ],
          'referenceBands': [
            {
              'x': ['2026-03-02', 'tomorrow'],
            },
          ],
        }).single.path,
        'referenceBands[0].x[1]',
      );
    });

    test('gauges', () {
      expect(
        problems(
          one(<String, Object?>{
            'type': 'gauge',
            'value': 5,
            'needle': false,
            'zones': <Object?>[
              <String, Object?>{'from': 0, 'to': 5, 'color': '#0f0'},
              <String, Object?>{'from': 5, 'to': 5, 'color': '#f00'},
              <String, Object?>{'from': 5},
            ],
          }),
        ),
        <String>[
          'series[0].zones[1].to: must be more than from, which is 5',
          'series[0].zones[2].to: is required',
          'series[0].zones[2].color: is required',
          'series[0].needle: a gauge with zones has a needle; leave "needle" or "zones" out',
        ],
      );
      expect(
        problems(<String, Object?>{
          'series': <Object?>[
            <String, Object?>{'type': 'gauge', 'value': 5, 'needle': true},
            <String, Object?>{'type': 'gauge', 'value': 6},
          ],
        }),
        <String>[
          'series[0].needle: applies to a chart with one gauge; several gauges are drawn as rings',
        ],
      );
      // One end alone leaves the other where it is: at 0, or at 100.
      Map<String, Object?> gauge(Map<String, Object?> y) =>
          one(<String, Object?>{'type': 'gauge', 'value': 5}, <String, Object?>{'y': y});
      expect(problems(gauge(<String, Object?>{'max': 10})), isEmpty);
      expect(problems(gauge(<String, Object?>{'min': -40})), isEmpty);
      expect(problems(gauge(<String, Object?>{'max': -10})), <String>[
        'y.max: must be more than the min of a gauge, which is 0 where y.min is left out',
      ]);
      expect(problems(gauge(<String, Object?>{'min': 100})), <String>[
        'y.min: must be less than the max of a gauge, which is 100 where y.max is left out',
      ]);
      expect(problems(gauge(<String, Object?>{'min': 100, 'max': 200})), isEmpty);
    });

    test('numbers out of their range', () {
      expect(
        problems(
          one(<String, Object?>{
            'type': 'pie',
            'data': <Object?>[1],
            'hole': 2,
          }),
        ),
        <String>['series[0].hole: expected a number from 0 to 0.9, got the number 2'],
      );
      expect(
        problems(
          one(<String, Object?>{
            'type': 'heatmap',
            'data': <Object?>[
              <Object?>[1],
            ],
            'steps': 1.5,
            'min': 3,
            'max': 2,
          }),
        ),
        <String>[
          'series[0].max: must be more than min, which is 3',
          'series[0].steps: expected a whole number from 2 to 12, got the number 1.5',
        ],
      );
    });

    test('numbers and dates a chart cannot place', () {
      const String tooLarge = 'which is too large for a chart (1e21 is the limit)';
      expect(
        problems(
          one(<String, Object?>{
            'type': 'line',
            'data': <Object?>[1, 1e21, -1e21, 1e22],
          }),
        ),
        <String>['series[0].data[3]: expected a number or null, got the number 1e+22, $tooLarge'],
      );
      expect(
        problems(
          bars(<String, Object?>{
            'y': <String, Object?>{'max': -1e300},
          }),
        ),
        <String>['y.max: expected a number, got the number -1e+300, $tooLarge'],
      );
      expect(
        problems(
          one(<String, Object?>{
            'type': 'line',
            'data': <Object?>[
              <Object?>[1e22, 1],
              <Object?>[2, 3],
            ],
          }),
        ),
        <String>[
          'series[0].data[0][0]: expected a number, a name or a date, got the number 1e+22, '
              '$tooLarge',
        ],
      );
      expect(
        problems(
          one(
            <String, Object?>{
              'type': 'line',
              'data': <Object?>[1, 2],
            },
            <String, Object?>{
              'referenceLines': <Object?>[
                <String, Object?>{'x': 1e30},
              ],
            },
          ),
        ),
        <String>[
          'referenceLines[0].x: expected a number, the name of a category or a date, got the '
              'number 1e+30, $tooLarge',
        ],
      );
      // Dates are those of the years 1 to 9999, written as text or as milliseconds.
      const String years = 'expected a date in the years 1 to 9999';
      expect(
        problems(
          one(<String, Object?>{
            'type': 'line',
            'data': <Object?>[
              <Object?>['2026-03-01', 1],
              <Object?>[1e16, 2],
            ],
          }),
        ),
        <String>['series[0].data[1][0]: $years, got the number 10000000000000000.0'],
      );
      expect(
        problems(
          one(<String, Object?>{
            'type': 'line',
            'data': <Object?>[
              <Object?>['2026-03-01', 1],
              <Object?>['+010001-01-01', 3],
            ],
          }),
        ),
        <String>['series[0].data[1][0]: $years, got the string "+010001-01-01"'],
      );
      expect(
        problems(
          one(
            <String, Object?>{
              'type': 'line',
              'data': <Object?>[
                <Object?>['2026-03-01', 1],
              ],
            },
            <String, Object?>{
              'x': <String, Object?>{'min': '-000001-06-01', 'max': 1e18},
            },
          ),
        ),
        <String>[
          'x.min: $years, got the string "-000001-06-01"',
          'x.max: $years, got the number 1000000000000000000.0',
        ],
      );
      // A calendar reads its days from them: none of these throws.
      expect(
        problems(
          one(<String, Object?>{
            'type': 'calendar',
            'data': <Object?>[
              <Object?>[1e21, 1],
            ],
          }),
        ),
        <String>['series[0].data[0][0]: $years, got the number 1e+21'],
      );
      expect(
        problems(
          one(<String, Object?>{
            'type': 'calendar',
            'data': <Object?>[
              <Object?>['0001-01-01', 1],
              <Object?>['9999-12-31', 1],
            ],
          }),
        ),
        isEmpty,
      );
    });
  });

  group('treemaps', () {
    // A treemap of [data], given as JSON, with [more] properties of the chart.
    String treemap(String data, [String more = '']) =>
        '{$more"series": [{"type": "treemap", "data": $data}]}';

    test('rows name their tiles and put them into groups, outermost first', () {
      final SpecChart chart = read(specSamples['treemap']);
      final SpecSeries tiles = chart.series.single;
      expect(chart.kind, SpecKind.treemap);
      expect(tiles.names, hasLength(11));
      expect(tiles.names!.first, 'Germany');
      expect(tiles.columns.single.first, 84);
      expect(tiles.groups!.first, <String>['Europe']);
      expect(tiles.groups![7], <String>['Americas', 'South']);
      expect(chart.y.suffix, 'm');
    });

    test('a tile may be in no group; zero, a negative value and null are tiles without room', () {
      final SpecSeries tiles = read(
        treemap('[["a", 3, "G"], ["b", 0], ["c", -2, null], ["d", null, []], [2020, 1, ["G", 7]]]'),
      ).series.single;
      expect(tiles.names, <String>['a', 'b', 'c', 'd', '2020']);
      expect(tiles.columns.single.take(3), <double>[3, 0, -2]);
      expect(tiles.columns.single[3], isNaN);
      expect(tiles.groups, <List<String>>[
        <String>['G'],
        <String>[],
        <String>[],
        <String>[],
        <String>['G', '7'],
      ]);
      // Without a group anywhere there are no groups.
      expect(read(treemap('[["a", 3], ["b", 1, null]]')).series.single.groups, isNull);
    });

    test('plain values take the names of the categories, or have none', () {
      final SpecSeries named = read(
        treemap('[3, 1, 2]', '"categories": ["a", "b", "c"], '),
      ).series.single;
      expect(named.names, <String>['a', 'b', 'c']);
      expect(named.columns.single, <double>[3, 1, 2]);
      final SpecSeries plain = read(treemap('[3, null, 2]')).series.single;
      expect(plain.names, isNull);
      expect(plain.groups, isNull);
      expect(plain.columns.single[1], isNaN);
      expect(read(treemap('[]')).series.single.columns.single, isEmpty);
    });

    test('data that cannot be read', () {
      expect(problems(treemap('[["a", 1], ["b", "2"]]')), <String>[
        'series[0].data[1][1]: expected a number or null, got the string "2"',
      ]);
      expect(problems(treemap('[["a", 1, "G", 4]]')), <String>[
        'series[0].data[0]: expected [name, value] or [name, value, group], got a row of 4 values',
      ]);
      expect(problems(treemap('[["a"]]')), <String>[
        'series[0].data[0]: expected [name, value] or [name, value, group], got a row of 1 value',
      ]);
      expect(problems(treemap('[["a", 1], 2]')), <String>[
        'series[0].data[1]: expected [name, value] or [name, value, group], got the number 2; '
            'write every value as a row or none',
      ]);
      expect(problems(treemap('[1, ["a", 2]]')), <String>[
        'series[0].data[1]: expected a number or null, got a list; write every value as a row '
            'or none',
      ]);
      expect(problems(treemap('[["", 1]]')), <String>[
        'series[0].data[0][0]: expected a name, got the string ""',
      ]);
      expect(problems(treemap('[[null, 1]]')), <String>[
        'series[0].data[0][0]: expected a name, got null',
      ]);
      expect(problems(treemap('[["a", 1, true]]')), <String>[
        'series[0].data[0][2]: expected the name of a group, or a list of names from the '
            'outermost group in, got true',
      ]);
      expect(problems(treemap('[["a", 1, ["Europe", {}]]]')), <String>[
        'series[0].data[0][2][1]: expected the name of a group, got an object',
      ]);
      expect(problems(treemap('[["a", 1e22]]')).single, contains('1e21 is the limit'));
      expect(problems('{"series": [{"type": "treemap"}]}'), <String>[
        'series[0].data: is required: a list of [name, value] or [name, value, group] rows, '
            'such as [["France", 68, "Europe"]], or of numbers, one for each of the categories',
      ]);
    });

    test('categories name plain values only, one for each', () {
      expect(problems(treemap('[["a", 1]]', '"categories": ["a"], ')), <String>[
        'categories: name the tiles of a treemap whose data is plain numbers; the rows of '
            'series[0].data name their own',
      ]);
      expect(problems(treemap('[1, 2]', '"categories": ["a", "b", "c"], ')), <String>[
        'series[0].data: has 2 values but there are 3 categories',
      ]);
    });

    test('is the only series of its chart', () {
      expect(
        problems(
          '{"series": [{"type": "treemap", "data": [1]}, {"type": "treemap", "data": [2]}]}',
        ),
        <String>['series[1]: a treemap has one series; give this one a chart of its own'],
      );
      expect(
        problems('{"series": [{"type": "treemap", "data": [1]}, {"type": "bar", "data": [2]}]}'),
        <String>[
          'series[1].type: a "bar" series cannot share a chart with a "treemap" series; give it '
              'a chart of its own',
        ],
      );
    });

    test('properties of other charts', () {
      expect(
        problems(
          '{"zoom": true, "grid": false, "x": {"title": "a"}, "y": {"min": 0, "prefix": "\$"}, '
          '"series": [{"type": "treemap", "data": [1], "labels": true, "axis": "y2", '
          '"steps": 3, "min": 0, "max": 9, "colors": ["#fff", "#000"], "color": "#123"}]}',
        ),
        <String>[
          'series[0].axis: applies to "line", "area", "bar", "scatter", "candlestick", "histogram" series '
              'only, not to "treemap"',
          'series[0].labels: applies to "line", "area", "bar", "scatter", "heatmap", "pie", '
              '"radar", "rose", "histogram" series only, not to "treemap"',
          'x: does not apply to a treemap',
          'zoom: does not apply to a treemap',
          'grid: does not apply to a treemap',
          'y.min: does not apply to a treemap',
        ],
      );
      final SpecSeries tiles = read(
        '{"series": [{"type": "treemap", "data": [1], "steps": 3, "min": 0, "max": 9}]}',
      ).series.single;
      expect((tiles.steps, tiles.min, tiles.max), (3, 0, 9));
    });
  });

  group('timelines', () {
    // A timeline of [data], given as JSON, with [more] properties of the chart.
    String timeline(String data, [String more = '']) =>
        '{$more"series": [{"type": "timeline", "data": $data}]}';

    test('bars lie on lanes in the order they first appear, in every series', () {
      final SpecChart chart = read(
        '{"series": ['
        '{"type": "timeline", "name": "A", "data": [["Build", "2026-03-09", "2026-03-20", "B1"], '
        '["Design", "2026-03-02", "2026-03-09"], ["Build", "2026-03-21", "2026-03-27", "B2"]]}, '
        '{"type": "timeline", "name": "B", "data": [["Test", "2026-03-25", "2026-04-01"], '
        '[2027, "2026-04-02", "2026-04-02", null]]}]}',
      );
      expect(chart.kind, SpecKind.timeline);
      expect(chart.x.type, SpecAxisType.time);
      expect(chart.y.categories, <String>['Build', 'Design', 'Test', '2027']);
      expect(chart.y.fixedBands, isTrue);
      final SpecSeries a = chart.series[0];
      double day(int month, int d) => DateTime(2026, month, d).millisecondsSinceEpoch.toDouble();
      // In the order of the lanes, and as written within a lane.
      expect(a.xs, <double>[0, 0, 1]);
      expect(a.columns[1], <double>[day(3, 9), day(3, 21), day(3, 2)], reason: 'the starts');
      expect(a.columns[0], <double>[day(3, 20), day(3, 27), day(3, 9)], reason: 'the ends');
      expect(a.texts, <String?>['B1', 'B2', null]);
      final SpecSeries b = chart.series[1];
      expect(b.xs, <double>[2, 3]);
      // A bar may end where it starts. Without a text anywhere there are no texts.
      expect(b.columns[0][1], b.columns[1][1]);
      expect(b.texts, isNull);
    });

    test('categories give the lanes and their order, also lanes without a bar', () {
      final SpecChart chart = read(
        timeline('[["b", 1, 2], ["a", 0, 1]]', '"categories": ["a", "b", "c"], '),
      );
      expect(chart.y.categories, <String>['a', 'b', 'c']);
      expect(chart.series.single.xs, <double>[0, 1]);
      expect(problems(timeline('[["d", 1, 2]]', '"categories": ["a", "b"], ')), <String>[
        'series[0].data[0][0]: "d" is not one of the categories: "a", "b"',
      ]);
    });

    test('numbers make a linear axis; x.type may make them milliseconds of a time axis', () {
      final SpecChart numbers = read(
        timeline('[["a", 0, 4], ["b", 2.5, 9]]', '"x": {"suffix": " km", "min": 0}, '),
      );
      expect(numbers.x.type, SpecAxisType.linear);
      expect(numbers.x.suffix, ' km');
      expect(numbers.x.min, 0);
      expect(numbers.series.single.columns, <List<double>>[
        <double>[4, 9],
        <double>[0, 2.5],
      ]);
      final SpecChart moments = read(
        timeline('[["a", 0, 86400000]]', '"x": {"type": "time", "max": "1970-01-03"}, '),
      );
      expect(moments.x.type, SpecAxisType.time);
      expect(moments.x.max, DateTime(1970, 1, 3).millisecondsSinceEpoch);
      expect(moments.series.single.columns[0], <double>[86400000]);
      // Among dates a number is milliseconds too.
      expect(read(timeline('[["a", 0, "2026-03-01"]]')).x.type, SpecAxisType.time);
      expect(read(timeline('[]')).y.categories, isEmpty);
    });

    test('data that cannot be read', () {
      expect(problems(timeline('[1, 2]')), <String>[
        'series[0].data: expected a list of [lane, start, end] or [lane, start, end, label] '
            'rows, such as [["Design", "2026-03-02", "2026-03-06"]]',
      ]);
      expect(
        problems('{"series": [{"type": "timeline"}]}').single,
        startsWith('series[0].data: is required: a list of [lane, start, end]'),
      );
      expect(problems(timeline('[["a", 1, 2], 3]')), <String>[
        'series[0].data[1]: expected [lane, start, end] or [lane, start, end, label], got the '
            'number 3',
      ]);
      expect(problems(timeline('[["a", 1]]')), <String>[
        'series[0].data[0]: expected [lane, start, end] or [lane, start, end, label], got a row '
            'of 2 values',
      ]);
      expect(problems(timeline('[[true, 1, 2]]')), <String>[
        'series[0].data[0][0]: expected the name of a lane, got true',
      ]);
      expect(problems(timeline('[["a", null, 2]]')), <String>[
        'series[0].data[0][1]: expected a date such as "2026-03-01", or a number, got null',
      ]);
      expect(problems(timeline('[["a", 1, ""]]')), <String>[
        'series[0].data[0][2]: expected a date such as "2026-03-01", or a number, got the '
            'string ""',
      ]);
      expect(problems(timeline('[["a", 1, 2, 3]]')), <String>[
        'series[0].data[0][3]: expected a string or null, got the number 3',
      ]);
      expect(problems(timeline('[["a", "2026-03-01", "soon"]]')), <String>[
        'series[0].data[0][2]: expected a date such as "2026-03-01" or "2026-03-01T14:30:00Z", '
            'or milliseconds since 1970, got the string "soon"',
      ]);
      expect(problems(timeline('[["a", "2026-03-01", "+010001-01-01"]]')), <String>[
        'series[0].data[0][2]: expected a date in the years 1 to 9999, got the string '
            '"+010001-01-01"',
      ]);
      expect(problems(timeline('[["a", 1, 2e21]]')).single, contains('1e21 is the limit'));
    });

    test('a bar that ends before it starts', () {
      expect(problems(timeline('[["a", "2026-03-09", "2026-03-02"]]')), <String>[
        'series[0].data[0][2]: must not be before the start, which is "2026-03-09"',
      ]);
      expect(problems(timeline('[["a", 1, 2], ["b", 7.5, 3]]')), <String>[
        'series[0].data[1][2]: must not be before the start, which is 7.5',
      ]);
      // A number among dates is milliseconds since 1970: long before the start.
      expect(problems(timeline('[["a", "2026-03-09", 5]]')), <String>[
        'series[0].data[0][2]: must not be before the start, which is "2026-03-09"',
      ]);
    });

    test('the axis along a timeline', () {
      expect(problems(timeline('[["a", 1, 2]]', '"x": {"type": "log"}, ')), <String>[
        'x.type: a timeline runs along a "time" or a "linear" axis, got "log"',
      ]);
      expect(
        problems(timeline('[["a", "2026-03-01", "2026-03-02"]]', '"x": {"type": "linear"}, ')),
        <String>[
          'series[0].data[0][1]: expected a number, got the string "2026-03-01"; for dates set '
              'x.type to "time"',
        ],
      );
      expect(problems(timeline('[["a", 1, 2]]', '"x": {"min": 3, "max": 3}, ')), <String>[
        'x.max: must be more than min, which is 3',
      ]);
    });

    test('share a chart with timelines only, and have no properties of other charts', () {
      expect(
        problems('{"series": [{"type": "timeline", "data": []}, {"type": "bar", "data": [2]}]}'),
        <String>[
          'series[1].type: a "bar" series cannot share a chart with a "timeline" series; give '
              'it a chart of its own',
        ],
      );
      expect(
        problems(
          '{"stacked": true, "horizontal": true, "y2": {}, "referenceLines": [{"y": 1}], '
          '"y": {"title": "Task", "show": false, "min": 1, "suffix": "x"}, '
          '"series": [{"type": "timeline", "data": [], "labels": true, "curve": "step"}]}',
        ),
        <String>[
          'series[0].labels: applies to "line", "area", "bar", "scatter", "heatmap", "pie", '
              '"radar", "rose", "histogram" series only, not to "timeline"',
          'series[0].curve: applies to "line", "area" series only, not to "timeline"',
          'y2: does not apply to a timeline',
          'stacked: does not apply to a timeline',
          'horizontal: does not apply to a timeline',
          'referenceLines: does not apply to a timeline',
          'y.min: does not apply to a timeline',
          'y.suffix: does not apply to a timeline',
        ],
      );
      final SpecChart chart = read(
        timeline('[["a", 1, 2]]', '"zoom": true, "grid": false, "y": {"title": "Task"}, '),
      );
      expect((chart.zoom, chart.grid, chart.y.title), (true, false, 'Task'));
    });
  });

  group('schema', () {
    final Map<String, Object?> schema = ChartSpec.schema;

    test('is an object schema that can be sent as JSON and cannot be changed', () {
      expect(schema['type'], 'object');
      expect(schema['required'], <String>['series']);
      expect(schema['additionalProperties'], isFalse);
      expect(jsonDecode(jsonEncode(schema)), schema);
      expect(() => schema['type'] = 'array', throwsUnsupportedError);
      expect(
        () => (schema['properties']! as Map<String, Object?>).remove('series'),
        throwsUnsupportedError,
      );
      expect(ChartSpec.schema, same(schema));
    });

    test('uses eight keywords and closes every object', () {
      const Set<String> keywords = <String>{
        'type',
        'description',
        'enum',
        'properties',
        'required',
        'items',
        'anyOf',
        'additionalProperties',
      };
      for (final (String path, Map<String, Object?> part) in schemas(schema)) {
        expect(keywords.containsAll(part.keys), isTrue, reason: '$path has ${part.keys}');
        if (part['type'] == 'object') {
          expect(part['additionalProperties'], isFalse, reason: path);
        }
      }
    });

    test('describes every property', () {
      final Map<String, Object?> root = schema['properties']! as Map<String, Object?>;
      void describes(Map<String, Object?> properties, String where) {
        for (final MapEntry<String, Object?> entry in properties.entries) {
          final Object? description = (entry.value! as Map<String, Object?>)['description'];
          expect(description, isA<String>(), reason: '$where.${entry.key}');
          expect((description! as String).length, greaterThan(20), reason: '$where.${entry.key}');
        }
      }

      describes(root, 'chart');
      describes(specAxisProperties, 'axis');
      describes(specSeriesProperties, 'series');
      describes(specLineProperties, 'referenceLines');
      describes(specBandProperties, 'referenceBands');
      describes(specZoneProperties, 'zones');
    });

    test('accepts every sample, and the samples use every property', () {
      final Set<String> used = <String>{};
      void collect(Object? value, String where) {
        if (value is Map<String, Object?>) {
          for (final MapEntry<String, Object?> entry in value.entries) {
            used.add('$where.${entry.key}');
            final String inner = switch (entry.key) {
              'x' || 'y' || 'y2' => 'axis',
              'series' => 'series',
              'referenceLines' => 'line',
              'referenceBands' => 'band',
              'zones' => 'zone',
              _ => '',
            };
            if (inner.isNotEmpty) collect(entry.value, inner);
          }
        } else if (value is List<Object?>) {
          for (final Object? item in value) {
            collect(item, where);
          }
        }
      }

      for (final MapEntry<String, String> sample in specSamples.entries) {
        final Object? json = jsonDecode(sample.value);
        expect(mismatch(json, schema), isNull, reason: sample.key);
        collect(json, 'chart');
      }
      final Set<String> declared = <String>{
        for (final String name in specRootProperties.keys) 'chart.$name',
        for (final String name in specAxisProperties.keys) 'axis.$name',
        for (final String name in specSeriesProperties.keys) 'series.$name',
        for (final String name in specLineProperties.keys) 'line.$name',
        for (final String name in specBandProperties.keys) 'band.$name',
        for (final String name in specZoneProperties.keys) 'zone.$name',
      };
      expect(declared.difference(used), isEmpty, reason: 'properties no sample uses');
      expect(used.difference(declared), isEmpty);
    });

    test('strictSchema requires every property and takes null for one that may be left out', () {
      final Map<String, Object?> strict = ChartSpec.strictSchema;
      expect(strict['type'], 'object', reason: 'the root is an object, not a choice');
      expect(strict['description'], schema['description']);
      expect(jsonDecode(jsonEncode(strict)), strict);
      expect(() => strict['type'] = 'array', throwsUnsupportedError);
      expect(ChartSpec.strictSchema, same(strict));

      const Set<String> keywords = <String>{
        'type',
        'description',
        'enum',
        'properties',
        'required',
        'items',
        'anyOf',
        'additionalProperties',
      };
      int objects = 0;
      int deepest = 0;
      for (final (String path, Map<String, Object?> part) in schemas(strict)) {
        expect(keywords.containsAll(part.keys), isTrue, reason: '$path has ${part.keys}');
        if (part.containsKey('anyOf')) {
          // A choice stands alone, with at most its description.
          expect(part.keys.toSet().difference(<String>{'anyOf', 'description'}), isEmpty);
        }
        if (part['type'] != 'object') continue;
        objects++;
        // An object is one level below the object its property is in.
        deepest = math.max(deepest, '.'.allMatches(path).length + 1);
        final Map<String, Object?> properties = part['properties']! as Map<String, Object?>;
        expect(part['required'], properties.keys.toList(), reason: path);
        expect(part['additionalProperties'], isFalse, reason: path);
      }
      expect(objects, 8, reason: 'the chart, three axes, a series, a zone, a line and a band');
      expect(deepest, 3, reason: 'a zone of a series of the chart');

      // What was optional takes null, and keeps its description.
      final Map<String, Object?> root = strict['properties']! as Map<String, Object?>;
      expect((root['series']! as Map<String, Object?>)['type'], 'array');
      final Map<String, Object?> title = root['title']! as Map<String, Object?>;
      expect(title, <String, Object?>{
        'anyOf': <Object?>[
          <String, Object?>{'type': 'string'},
          <String, Object?>{'type': 'null'},
        ],
        'description': 'A title written above the chart.',
      });
      final Map<String, Object?> x = root['x']! as Map<String, Object?>;
      final Map<String, Object?> axis =
          (x['anyOf']! as List<Object?>).first! as Map<String, Object?>;
      // A choice that was one already gets null as one more option.
      expect(
        ((axis['properties']! as Map<String, Object?>)['min']! as Map<String, Object?>)['anyOf'],
        <Object?>[
          <String, Object?>{'type': 'number'},
          <String, Object?>{'type': 'string'},
          <String, Object?>{'type': 'null'},
        ],
      );
      // The type of a series stays required as it is.
      final Map<String, Object?> series =
          (root['series']! as Map<String, Object?>)['items']! as Map<String, Object?>;
      expect(
        ((series['properties']! as Map<String, Object?>)['type']! as Map<String, Object?>)['enum'],
        specSeriesTypes,
      );
    });

    test('an answer to strictSchema, with null for all it leaves out, reads as the short one', () {
      final Map<String, Object?> strict = ChartSpec.strictSchema;
      for (final MapEntry<String, String> sample in specSamples.entries) {
        final Object? short = jsonDecode(sample.value);
        expect(mismatch(short, strict), isNotNull, reason: sample.key);
        final Object? long = spelledOut(short, strict);
        expect(mismatch(long, strict), isNull, reason: sample.key);
        expect(ChartSpec.check(long), isEmpty, reason: sample.key);
        // And the other way: without its nulls it matches the plain schema.
        expect(mismatch(long, schema), isNotNull, reason: sample.key);
      }
      final Map<String, Object?> bars =
          spelledOut(jsonDecode(specSamples['bars']!), strict)! as Map<String, Object?>;
      expect(bars.keys, specRootProperties.keys);
      expect(bars['y2'], isNull);
      expect((bars['y']! as Map<String, Object?>).keys, specAxisProperties.keys);
      expect(
        ((bars['series']! as List<Object?>).first! as Map<String, Object?>).keys,
        specSeriesProperties.keys,
      );
    });

    test('names the series types the parser reads', () {
      final Map<String, Object?> series =
          (schema['properties']! as Map<String, Object?>)['series']! as Map<String, Object?>;
      final Map<String, Object?> item = series['items']! as Map<String, Object?>;
      final Map<String, Object?> type =
          (item['properties']! as Map<String, Object?>)['type']! as Map<String, Object?>;
      expect(type['enum'], SpecSeriesType.values.map((SpecSeriesType t) => t.name).toList());
      for (final String name in (type['enum']! as List<Object?>).cast<String>()) {
        expect(
          problems('{"series": [{"type": "$name"}]}').single,
          startsWith('series[0].${name == 'gauge' ? 'value' : 'data'}: is required'),
        );
      }
    });
  });
}
