import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';
import 'package:plot_twist/src/spec/spec_schema.dart';

import 'test_utils.dart';

// doc/charts_from_json.md, run. Every description on the page is drawn, the
// messages it quotes are the messages `ChartSpec.check` gives, its Dart is
// compiled here, and what it says about the format is tried.

final String page = File('doc/charts_from_json.md').readAsStringSync();

/// The fenced blocks of [text]: their language and what is in them.
List<(String, String)> blocksOf(String text) => <(String, String)>[
  for (final RegExpMatch block in RegExp(r'```(\w+)\n(.*?)```', dotAll: true).allMatches(text))
    (block[1]!, block[2]!),
];

List<String> problems(Object? source) =>
    ChartSpec.check(source).map((ChartSpecError e) => '$e').toList();

/// A chat that shows the last chart a model described.
class Chat extends StatefulWidget {
  const Chat({super.key});

  @override
  State<Chat> createState() => ChatState();
}

class ChatState extends State<Chat> {
  Object? chart;
  final List<String> replies = <String>[];

  void reply(String text) => replies.add(text);

  /// What the model called `show_chart` with.
  void show(Object answer) {
    final List<ChartSpecError> errors = ChartSpec.check(answer);
    if (errors.isEmpty) {
      setState(() => chart = answer);
    } else {
      // The lines go back to the model as the result of its tool call.
      reply('This chart cannot be drawn:\n${errors.join('\n')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final Object? answer = chart;
    if (answer == null) return const SizedBox();
    return
    // `answer` is the text above, or the map it decodes to.
    SizedBox(height: 280, child: JsonChart(answer));
  }
}

Future<void> pumpChart(WidgetTester tester, Object? source) async {
  await tester.pumpWidget(host(JsonChart(source)));
  await tester.pump(const Duration(seconds: 1));
  expect(tester.takeException(), isNull);
}

void main() {
  final List<(String, String)> blocks = blocksOf(page);

  testWidgets('every description on the page is drawn; the one with mistakes gets its lines', (
    WidgetTester tester,
  ) async {
    int drawn = 0;
    int wrong = 0;
    for (final (int i, (String language, String text)) in blocks.indexed) {
      if (language != 'json') continue;
      final bool hasLines = i + 1 < blocks.length && blocks[i + 1].$1 == 'text';
      if (hasLines) {
        expect(problems(text).join('\n'), blocks[i + 1].$2.trim());
        wrong++;
        continue;
      }
      expect(problems(text), isEmpty, reason: text);
      await pumpChart(tester, text);
      expect(find.byType(Chart), findsOneWidget, reason: text);
      drawn++;
    }
    expect((drawn, wrong), (19, 1));
    // The README's descriptions too.
    final List<(String, String)> readme = blocksOf(File('README.md').readAsStringSync());
    final Iterable<String> descriptions = readme
        .where(((String, String) block) => block.$1 == 'json')
        .map(((String, String) block) => block.$2);
    expect(descriptions, hasLength(1));
    expect(problems(descriptions.single), isEmpty);
    expect(descriptions.single, blocks.first.$2, reason: 'the same first example');
  });

  test('the tables name every property and every type of the format', () {
    for (final String name in specRootProperties.keys) {
      expect(page, contains('\n| `$name` |'), reason: 'a row for $name');
    }
    for (final String type in specSeriesTypes) {
      expect(page, contains('\n| `$type` |'), reason: 'a row for $type');
    }
    for (final Iterable<String> names in <Iterable<String>>[
      specAxisProperties.keys,
      specSeriesProperties.keys,
      specLineProperties.keys,
      specBandProperties.keys,
    ]) {
      for (final String name in names) {
        expect(page, contains('`$name`'), reason: name);
      }
    }
    for (final String name in specZoneProperties.keys) {
      expect(page, contains('"$name"'), reason: name);
    }
  });

  testWidgets('the steps for a language model', (WidgetTester tester) async {
    // The key that takes the schema has another name at each service.
    final Map<String, Object?> tool = <String, Object?>{
      'name': 'show_chart',
      'description': 'Shows a chart to the user.',
      'parameters': ChartSpec.schema,
    };
    expect(jsonDecode(jsonEncode(tool)), tool);

    final GlobalKey<ChatState> chat = GlobalKey<ChatState>();
    await tester.pumpWidget(host(Center(child: Chat(key: chat))));
    final String mistaken = blocks
        .firstWhere(((String, String) b) => b.$2.contains('categorys'))
        .$2;
    chat.currentState!.show(mistaken);
    await tester.pump();
    expect(find.byType(Chart), findsNothing);
    expect(
      chat.currentState!.replies.single,
      startsWith('This chart cannot be drawn:\ncategorys: '),
    );
    expect(chat.currentState!.replies.single.split('\n'), hasLength(4));

    chat.currentState!.show(blocks.first.$2);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(BarSeries), findsNWidgets(2));
    expect(tester.getSize(find.byType(JsonChart)).height, 280);
    expect(chat.currentState!.replies, hasLength(1));

    // While an answer is being written it is no JSON yet.
    const String answer = '{"series": [{"type": "bar", "da';
    expect(problems(answer).single, startsWith('not valid JSON'));
    await tester.pumpWidget(
      host(
        JsonChart(
          answer,
          errorBuilder: (BuildContext context, List<ChartSpecError> errors) =>
              const SizedBox.shrink(),
        ),
      ),
    );
    expect(find.byType(Text), findsNothing);
    expect(find.byType(Chart), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('the Dart on the page is the Dart here', () {
    String normalise(String s) =>
        s.replaceAll(RegExp(r'\s+'), '').replaceAll(RegExp(r',(?=[)\]}])|,$'), '');
    final String tested = normalise(File('test/json_doc_test.dart').readAsStringSync());
    final List<String> dart = <String>[
      for (final (String language, String text) in blocks)
        if (language == 'dart') text,
    ];
    expect(dart, hasLength(5));
    // The catalog item needs GenUI, which the package does not depend on. It
    // was compiled and run in a project of its own.
    expect(dart.where((String block) => block.contains('CatalogItem(')), hasLength(1));
    final List<String> untested = <String>[
      for (final String block in dart)
        if (!block.contains('CatalogItem('))
          for (final String line in block.split('\n'))
            if (!tested.contains(normalise(line))) line,
    ];
    expect(untested, isEmpty);
  });

  group('what the page says', () {
    test('about names, wrapping and null', () {
      expect(problems('{"series": [{"type": "line", "data": [1, 2], "smooth": true}]}'), <String>[
        'series[0].smooth: unknown property; did you mean "curve"?',
      ]);
      expect(problems('```json\n{"series": [{"type": "line", "data": [1, 2]}]}\n```'), isEmpty);
      expect(
        problems(
          '{"title": null, "y2": null, "series": [{"type": "line", "data": [1], "dash": null}]}',
        ),
        isEmpty,
      );
      expect(problems('{"series": [{"type": "bar", "data": [1], "hole": 0.5}]}'), <String>[
        'series[0].hole: applies to "pie" series only, not to "bar"',
      ]);
    });

    test('about the two schemas', () {
      int optional(Map<String, Object?> schema) {
        int count = 0;
        void visit(Object? part) {
          if (part is List<Object?>) part.forEach(visit);
          if (part is! Map<String, Object?>) return;
          final Object? properties = part['properties'];
          if (properties is Map<String, Object?>) {
            count += properties.length - ((part['required'] as List<Object?>?)?.length ?? 0);
          }
          part.values.forEach(visit);
        }

        visit(schema);
        return count;
      }

      int choices(Object? part) => switch (part) {
        final List<Object?> list => list.fold(0, (int sum, Object? item) => sum + choices(item)),
        final Map<String, Object?> map =>
          (map.containsKey('anyOf') && map.containsKey('description') ? 1 : 0) +
              map.values.fold(0, (int sum, Object? item) => sum + choices(item)),
        _ => 0,
      };

      final int count = optional(ChartSpec.schema);
      expect(optional(ChartSpec.strictSchema), 0);
      // Each of them is a property with a choice of types in the strict schema.
      expect(choices(ChartSpec.strictSchema), count);
      expect(page, contains('`schema` has $count optional properties'));
    });

    test('about versions and exceptions', () {
      expect(problems('{"version": 1, "series": [{"type": "line", "data": [1]}]}'), isEmpty);
      expect(problems('{"version": 2, "series": [{"type": "line", "data": [1]}]}'), <String>[
        'version: expected 1, the version of the format this plot_twist reads, got the number 2',
      ]);
      expect(ChartSpec.tryParse('{}'), isNull);
      expect(
        () => ChartSpec.parse('{}'),
        throwsA(
          isA<FormatException>().having(
            (FormatException e) => (e as ChartSpecException).errors,
            'errors',
            hasLength(1),
          ),
        ),
      );
    });

    test('about colours', () {
      String chart(String color) =>
          '{"series": [{"type": "line", "data": [1], "color": "$color"}]}';
      for (final String color in <String>['#4E7', '#4E79A7', '#4E7A', '#4E79A788']) {
        expect(problems(chart(color)), isEmpty, reason: color);
      }
      expect(problems(chart('red')).single, startsWith('series[0].color: expected a colour'));
    });

    testWidgets('about positions along x', (WidgetTester tester) async {
      Chart chart() => tester.widget<Chart>(find.byType(Chart));
      ChartData line() => tester.widget<LineSeries>(find.byType(LineSeries)).data;

      // With categories a row names its category or gives its place from 0;
      // rows may come in any order.
      await pumpChart(
        tester,
        '{"categories": ["Q1", "Q2", "Q3"], '
        '"series": [{"type": "line", "data": [["Q3", 7], [0, 9], ["Q2", 15]]}]}',
      );
      expect((chart().x as BandScale).labels, <String>['Q1', 'Q2', 'Q3']);
      expect(
        <(double, double)>[for (int i = 0; i < 3; i++) (line().x(i), line().value(i))],
        <(double, double)>[(0, 9), (1, 15), (2, 7)],
      );
      expect(
        problems('{"categories": ["a"], "series": [{"type": "line", "data": [["b", 1]]}]}'),
        <String>['series[0].data[0][0]: "b" is not one of the categories: "a"'],
      );

      // Names make categories in the order they first appear.
      await pumpChart(
        tester,
        '{"series": [{"type": "line", "data": [["b", 1], ["a", 2]]}, '
        '{"type": "line", "data": [["c", 1], ["a", 2]]}]}',
      );
      expect((chart().x as BandScale).labels, <String>['b', 'a', 'c']);

      // Dates make a time axis, on which a number is milliseconds since 1970.
      await pumpChart(
        tester,
        '{"series": [{"type": "line", "data": [["2026-03-01", 1], ["2026-03-02T12:00:00Z", 2]]}]}',
      );
      expect(chart().x, isA<TimeScale>());
      expect(line().x(0), DateTime(2026, 3).millisecondsSinceEpoch, reason: 'local time');
      expect(line().x(1), DateTime.utc(2026, 3, 2, 12).millisecondsSinceEpoch);
      await pumpChart(
        tester,
        '{"x": {"type": "time"}, "series": [{"type": "line", "data": [[86400000, 1], [172800000, 2]]}]}',
      );
      expect(line().x(0), 86400000);

      // Plain numbers in a chart with a bar are categories numbered from 1.
      await pumpChart(tester, '{"series": [{"type": "bar", "data": [3, 1, 2]}]}');
      expect((chart().x as BandScale).labels, <String>['1', '2', '3']);

      // Anything else is a linear axis. A null leaves a gap.
      await pumpChart(tester, '{"series": [{"type": "line", "data": [3, null, 2]}]}');
      expect(chart().x, isA<LinearScale>());
      expect(line().length, 3);
      expect(line().value(1), isNaN);

      // The values of a series are all rows or all numbers.
      expect(
        problems('{"series": [{"type": "line", "data": [3, [1, 2]]}]}').single,
        endsWith('write every value as a row or none'),
      );
    });

    testWidgets('about axes, gauges and calendars', (WidgetTester tester) async {
      // An axis under bars starts at zero; under a line it fits the data.
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(JsonChart('{"series": [{"type": "bar", "data": [50, 60]}]}', controller: controller)),
      );
      expect(controller.view!.y.min, 0);
      await tester.pumpWidget(
        host(JsonChart('{"series": [{"type": "line", "data": [50, 60]}]}', controller: controller)),
      );
      expect(controller.view!.y.min, greaterThan(40));
      expect(
        problems(
          '{"categories": ["a"], "x": {"min": 0}, "series": [{"type": "bar", "data": [1]}]}',
        ),
        <String>['x.min: does not apply to a category axis'],
      );
      expect(
        problems('{"y": {"type": "time"}, "series": [{"type": "bar", "data": [1]}]}').single,
        startsWith('y.type: a value axis is "linear" or "log"'),
      );

      // A gauge with zones has a needle.
      const String zones = '"zones": [{"from": 0, "to": 50, "color": "#4E79A7"}]';
      await pumpChart(tester, '{"series": [{"type": "gauge", "value": 20, $zones}]}');
      expect(find.byType(ChartNeedle), findsOneWidget);
      expect(
        problems('{"series": [{"type": "gauge", "value": 20, "needle": false, $zones}]}').single,
        startsWith('series[0].needle: a gauge with zones has a needle'),
      );
      // A single gauge has no tooltip.
      expect(find.byType(ChartTooltip), findsNothing);
      await pumpChart(
        tester,
        '{"series": [{"type": "gauge", "name": "a", "value": 20}, '
        '{"type": "gauge", "name": "b", "value": 40}]}',
      );
      expect(find.byType(ChartTooltip), findsOneWidget);

      // Rose series stand on each other when the chart is stacked.
      await pumpChart(
        tester,
        '{"stacked": true, "categories": ["a", "b", "c"], "series": ['
        '{"type": "rose", "name": "x", "data": [1, 2, 3]}, '
        '{"type": "rose", "name": "y", "data": [4, 5, 6]}]}',
      );
      final List<RoseSeries> roses = tester
          .widgetList<RoseSeries>(find.byType(RoseSeries))
          .toList();
      expect(roses[1].data.value(0), 5, reason: '4 on top of 1');

      // A legend comes with the steps of a heatmap.
      const String cells = '"data": [[1, 2], [3, 4]]';
      await pumpChart(tester, '{"series": [{"type": "heatmap", $cells}]}');
      expect(find.byType(ChartLegend), findsNothing);
      await pumpChart(tester, '{"series": [{"type": "heatmap", "steps": 3, $cells}]}');
      expect(find.byType(ChartLegend), findsOneWidget);
    });

    testWidgets('about treemaps and timelines', (WidgetTester tester) async {
      // The tiles of groups take the colours of the chart, and the legend lists the groups.
      const String grouped = '"data": [["a", 3, "G"], ["b", 2, ["H", "I"]], ["c", 1]]';
      await pumpChart(tester, '{"series": [{"type": "treemap", $grouped}]}');
      TreemapSeries tiles() => tester.widget<TreemapSeries>(find.byType(TreemapSeries));
      expect(tiles().groups, <List<String>>[
        <String>['G'],
        <String>['H', 'I'],
        <String>[],
      ]);
      expect(tiles().colorColumn, isNull);
      expect(find.byType(ChartLegend), findsOneWidget);
      // With steps the tiles are shaded by their values.
      await pumpChart(tester, '{"series": [{"type": "treemap", "steps": 3, $grouped}]}');
      expect(tiles().colorColumn, 0);
      // Plain numbers take their names from the categories.
      await pumpChart(
        tester,
        '{"categories": ["a", "b"], "series": [{"type": "treemap", "data": [2, 1]}]}',
      );
      expect(tiles().labels, <String>['a', 'b']);
      expect(tiles().format, isNull, reason: 'no prefix or suffix');
      expect(
        problems('{"series": [{"type": "treemap", "labels": true, "data": [1]}]}').single,
        startsWith('series[0].labels: applies to '),
      );

      // Lanes come from the categories, or from the rows in the order they first appear in all
      // the series; a number is a name.
      Chart chart() => tester.widget<Chart>(find.byType(Chart));
      await pumpChart(
        tester,
        '{"series": [{"type": "timeline", "data": [["b", 1, 2], [2026, 2, 3]]}, '
        '{"type": "timeline", "data": [["a", 0, 1], ["b", 3, 4]]}]}',
      );
      expect((chart().y as BandScale).labels, <String>['b', '2026', 'a']);
      expect(chart().x, isA<LinearScale>());
      // Among dates a number is milliseconds since 1970.
      await pumpChart(
        tester,
        '{"series": [{"type": "timeline", "data": [["a", 0, "2026-03-01"]]}]}',
      );
      expect(chart().x, isA<TimeScale>());
      expect(
        problems('{"series": [{"type": "timeline", "data": [["a", "2026-03-02", "2026-03-01"]]}]}'),
        <String>['series[0].data[0][2]: must not be before the start, which is "2026-03-02"'],
      );
      expect(
        problems('{"y": {"suffix": "%"}, "series": [{"type": "timeline", "data": []}]}'),
        <String>['y.suffix: does not apply to a timeline'],
      );
      expect(
        problems('{"series": [{"type": "timeline", "data": [1, 2]}]}').single,
        contains('rows'),
      );
    });
  });
}
