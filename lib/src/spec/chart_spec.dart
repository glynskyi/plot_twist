import 'dart:convert';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:ktx/collections.dart';

import '../data/chart_data.dart' show HistogramData;
import '../series/bar_series.dart' show BarWidth;
import '../series/candlestick_series.dart' show CandleStyle;
import '../series/line_series.dart' show LineCurve;
import 'spec_model.dart';
import 'spec_schema.dart';

/// One thing that is wrong with a chart description.
///
/// [path] says where, as a path through the JSON such as
/// `series[1].data[3]`, and [message] what was expected there. Printed, an
/// error is `path: message`: a line a person can read and a language model
/// can act on.
@immutable
class ChartSpecError {
  /// Creates an error at [path].
  const ChartSpecError(this.path, this.message);

  /// Where the problem is: `series[1].data[3]`, or an empty string for the
  /// description as a whole.
  final String path;

  /// What is wrong and what was expected.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is ChartSpecError && other.path == path && other.message == message;

  @override
  int get hashCode => Object.hash(path, message);

  @override
  String toString() => path.isEmpty ? message : '$path: $message';
}

/// Thrown by [ChartSpec.parse] for a description that cannot be drawn.
class ChartSpecException implements FormatException {
  /// Creates an exception for [errors] found in [source].
  ChartSpecException(List<ChartSpecError> errors, [this.source])
    : errors = List<ChartSpecError>.unmodifiable(errors);

  /// Everything that is wrong with the description, in the order it was
  /// found. Never empty.
  final List<ChartSpecError> errors;

  /// The description that was read.
  @override
  final Object? source;

  /// The errors, one on each line.
  @override
  String get message => errors.join('\n');

  @override
  int? get offset => null;

  @override
  String toString() => 'ChartSpecException: $message';
}

/// A chart described as data: the JSON a language model, a server or a
/// file can write, checked and ready to be drawn by a `JsonChart`.
///
/// ```dart
/// const String json = '''
/// {
///   "title": "Revenue",
///   "categories": ["Q1", "Q2", "Q3", "Q4"],
///   "series": [{"type": "bar", "name": "2026", "data": [12, 15, 14, 19]}]
/// }''';
///
/// final List<ChartSpecError> errors = ChartSpec.check(json);
/// // Empty: `JsonChart(json)` draws it. Otherwise each error says where the
/// // problem is and what was expected, such as
/// // `series[0].type: expected one of "line", "area", …, got the string "bars"`.
/// ```
///
/// The format is one object. Its `series` say what is drawn (`line`, `area`,
/// `bar`, `scatter`, `candlestick`, `heatmap`, `calendar`, `pie`, `radar`,
/// `rose`, `gauge`, `treemap` or `timeline`), and everything else has a
/// default. [schema] is its JSON Schema, with a description of every
/// property: hand it to a model as the schema of a tool or of a structured
/// answer.
///
/// A description is checked as a whole, not up to its first problem: [check]
/// returns what it found in every part it could read, so the whole list can
/// go back to the model that wrote the description.
@immutable
class ChartSpec {
  const ChartSpec._(this._chart);

  final SpecChart _chart;

  /// The version of the format this package reads and [schema] describes. A
  /// description may say so with `"version": 1`.
  static const int version = 1;

  /// The JSON Schema of the format, as an unmodifiable map.
  ///
  /// It uses only `type`, `description`, `enum`, `properties`, `required`,
  /// `items`, `anyOf` and `additionalProperties`, and only `series` is
  /// required: it is written to be the schema of the arguments of a tool.
  /// `jsonEncode(ChartSpec.schema)` is the text to send. For a mode that
  /// wants every property required, see [strictSchema].
  ///
  /// The schema describes the shape. The rules that span several properties
  /// (a pie is the only series of its chart, a series has a value for each
  /// category) are checked by [check], whose messages say what to change.
  static final Map<String, Object?> schema = buildSpecSchema();

  /// The same format for a mode that holds a model to the schema exactly,
  /// as an unmodifiable map.
  ///
  /// Such modes commonly ask that every property of an object is listed as
  /// required. Here each one is, and a property that [schema] lets a model
  /// leave out takes `null` instead, which reads as left out. An answer
  /// written to this schema names every property, so it is longer than one
  /// written to [schema].
  static final Map<String, Object?> strictSchema = buildStrictSpecSchema();

  /// Reads a description, or throws a [ChartSpecException] that lists what
  /// is wrong with it.
  ///
  /// [source] is a JSON string or the object it decodes to, a
  /// `Map<String, Object?>`. A string may be wrapped in a Markdown code
  /// fence, as the answers of language models often are. A property that is
  /// `null` counts as left out.
  static ChartSpec parse(Object? source) {
    if (source is ChartSpec) return source;
    final _Parser parser = _Parser();
    final SpecChart? chart = parser.read(source);
    if (chart == null || parser.errors.isNotEmpty) {
      throw ChartSpecException(parser.errors, source);
    }
    return ChartSpec._(chart);
  }

  /// Reads a description, or returns null when something is wrong with it.
  /// See [parse] for what [source] may be, and [check] for the reasons.
  static ChartSpec? tryParse(Object? source) {
    if (source is ChartSpec) return source;
    final _Parser parser = _Parser();
    final SpecChart? chart = parser.read(source);
    return chart == null || parser.errors.isNotEmpty ? null : ChartSpec._(chart);
  }

  /// Everything that is wrong with a description; empty when a `JsonChart`
  /// can draw it. See [parse] for what [source] may be.
  ///
  /// ```dart
  /// final List<ChartSpecError> errors = ChartSpec.check(answer);
  /// if (errors.isNotEmpty) {
  ///   // Back to the model: 'Fix these problems:\n${errors.join('\n')}'
  /// }
  /// ```
  static List<ChartSpecError> check(Object? source) {
    if (source is ChartSpec) return const <ChartSpecError>[];
    final _Parser parser = _Parser();
    final SpecChart? chart = parser.read(source);
    assert(chart != null || parser.errors.isNotEmpty);
    return List<ChartSpecError>.unmodifiable(parser.errors);
  }

  /// The title of the chart, if the description has one.
  String? get title => _chart.title;

  /// What the chart shows, for assistive technologies, if the description
  /// says so.
  String? get description => _chart.description;
}

/// What [spec] says. Not exported: `JsonChart` builds its widgets from it.
SpecChart specChartOf(ChartSpec spec) => spec._chart;

// ---------------------------------------------------------------- reading

String _quoted(Iterable<String> values) => values.map((String v) => '"$v"').join(', ');

String _clip(String text) => text.length <= 32 ? text : '${text.substring(0, 29)}...';

// The largest number a description may hold, on either side of zero. Past it
// a chart can no longer tell two positions apart: 1e21 is where a double is
// no longer written out in full.
const double _largest = 1e21;

/// Whether [value] is a number a chart can place.
bool _placed(Object? value) => value is num && value.isFinite && value.abs() <= _largest;

// The dates a chart can place are those of the years 1 to 9999. A date
// without a zone is local time, so the ends are a day wider: the first of
// January of the year 1 is such a date in every zone.
final double _firstDate = DateTime.utc(0, 12, 31).millisecondsSinceEpoch.toDouble();
final double _afterDates = DateTime.utc(10000, 1, 2).millisecondsSinceEpoch.toDouble();

/// The moment [value] stands for, in milliseconds since 1970: a date as a
/// string, or that number itself. Null if a string is no date.
double? _moment(Object value) => value is String
    ? DateTime.tryParse(value)?.millisecondsSinceEpoch.toDouble()
    : (value as num).toDouble();

/// What is expected where [value] was found instead of a date a chart can
/// place, or null if it is one. [date] is what to say for no date at all.
String? _noDate(Object value, String date) {
  final double? at = _moment(value);
  if (at == null) return date;
  return at >= _firstDate && at < _afterDates ? null : 'a date in the years 1 to 9999';
}

String _describe(Object? value) => switch (value) {
  null => 'null',
  final String text => 'the string "${_clip(text)}"',
  final num number when number.isFinite && number.abs() > _largest =>
    'the number $number, which is too large for a chart (1e21 is the limit)',
  final num number => 'the number $number',
  final bool flag => '$flag',
  List<Object?>() => 'a list',
  Map<Object?, Object?>() => 'an object',
  _ => 'a ${value.runtimeType}',
};

final RegExp _hex = RegExp(r'^#([0-9a-fA-F]{3,4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');

/// A CSS hex colour: `#RGB`, `#RGBA`, `#RRGGBB` or `#RRGGBBAA`.
Color? _parseColor(String text) {
  final RegExpMatch? match = _hex.firstMatch(text.trim());
  if (match == null) return null;
  String digits = match.group(1)!;
  if (digits.length <= 4) {
    digits = digits.split('').map((String d) => '$d$d').join();
  }
  final int rgb = int.parse(digits.substring(0, 6), radix: 16);
  final int alpha = digits.length == 8 ? int.parse(digits.substring(6), radix: 16) : 0xFF;
  return Color(alpha << 24 | rgb);
}

// Names a model or a person may write for a property that has another name.
const Map<String, String> _synonyms = <String, String>{
  'label': 'name',
  'title': 'name',
  'values': 'data',
  'points': 'data',
  'xAxis': 'x',
  'yAxis': 'y',
  'y1': 'y',
  'kind': 'type',
  'chartType': 'type',
  'innerRadius': 'hole',
  'donut': 'hole',
  'smooth': 'curve',
  'stack': 'stacked',
  'unit': 'suffix',
  'labels': 'categories',
  'dataLabels': 'labels',
  'lines': 'referenceLines',
  'annotations': 'referenceLines',
  'bands': 'referenceBands',
  'plotBands': 'referenceBands',
  'palette': 'colors',
  'pan': 'zoom',
  'orientation': 'horizontal',
  'subtitle': 'description',
};

int _distance(String a, String b) {
  List<int> previous = List<int>.generate(b.length + 1, (int i) => i);
  for (int i = 0; i < a.length; i++) {
    final List<int> current = <int>[i + 1];
    for (int j = 0; j < b.length; j++) {
      final int cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      int best = previous[j] + cost;
      if (previous[j + 1] + 1 < best) best = previous[j + 1] + 1;
      if (current[j] + 1 < best) best = current[j] + 1;
      current.add(best);
    }
    previous = current;
  }
  return previous.last;
}

String? _closest(String key, Iterable<String> known) {
  // What the name usually means comes before what it looks like: "label" on a
  // series is its "name", not its "labels".
  final String? synonym = _synonyms[key];
  if (synonym != null && known.contains(synonym)) return synonym;
  final String lower = key.toLowerCase();
  String? best;
  int bestDistance = 3;
  for (final String name in known) {
    final int d = _distance(lower, name.toLowerCase());
    if (d < bestDistance && d * 2 <= name.length) {
      best = name;
      bestDistance = d;
    }
  }
  return best;
}

String _join(String path, String key) => path.isEmpty ? key : '$path.$key';

// One JSON object, read property by property. Every problem goes to the
// parser with the path of the property.
class _Obj {
  _Obj(this.parser, this.map, this.path, this.properties) {
    for (final Object? key in map.keys) {
      if (key is! String) {
        parser.fail(path, 'the name of a property must be a string, got ${_describe(key)}');
      } else if (!properties.containsKey(key)) {
        final String? close = _closest(key, properties.keys);
        parser.fail(
          at(key),
          close != null
              ? 'unknown property; did you mean "$close"?'
              : 'unknown property; the properties here are ${_quoted(properties.keys)}',
        );
      }
    }
  }

  final _Parser parser;
  final Map<Object?, Object?> map;
  final String path;
  final SpecProperties properties;

  String at(String key) => _join(path, key);

  Object? raw(String key) {
    assert(properties.containsKey(key), '$key is not in the schema');
    return map[key];
  }

  /// Whether [key] has a value. A null counts as left out.
  bool has(String key) => raw(key) != null;

  /// The names of the properties that have a value and are in the schema.
  Iterable<String> get present => properties.keys.where(has);

  void expected(String key, String what) =>
      parser.fail(at(key), 'expected $what, got ${_describe(map[key])}');

  String? string(String key) {
    final Object? value = raw(key);
    if (value == null || value is String) return value as String?;
    expected(key, 'a string');
    return null;
  }

  double? number(String key, {double? min, double? max}) {
    final Object? value = raw(key);
    if (value == null) return null;
    if (value is! num || !_placed(value)) {
      expected(key, 'a number');
      return null;
    }
    if ((min != null && value < min) || (max != null && value > max)) {
      final String range = min != null && max != null
          ? 'from ${_plain(min)} to ${_plain(max)}'
          : (min != null ? '${_plain(min)} or more' : '${_plain(max!)} or less');
      expected(key, 'a number $range');
      return null;
    }
    return value.toDouble();
  }

  int? integer(String key, {required int min, required int max}) {
    final Object? value = raw(key);
    if (value == null) return null;
    if (value is! num || value != value.roundToDouble() || value < min || value > max) {
      expected(key, 'a whole number from $min to $max');
      return null;
    }
    return value.toInt();
  }

  bool? boolean(String key) {
    final Object? value = raw(key);
    if (value == null || value is bool) return value as bool?;
    expected(key, 'true or false');
    return null;
  }

  T? choice<T>(String key, Map<String, T> values) {
    final Object? value = raw(key);
    if (value == null) return null;
    final T? result = value is String ? values[value] : null;
    if (result == null) expected(key, 'one of ${_quoted(values.keys)}');
    return result;
  }

  List<Object?>? list(String key) {
    final Object? value = raw(key);
    if (value == null || value is List<Object?>) return value as List<Object?>?;
    expected(key, 'a list');
    return null;
  }

  Map<Object?, Object?>? object(String key) {
    final Object? value = raw(key);
    if (value == null || value is Map<Object?, Object?>) return value as Map<Object?, Object?>?;
    expected(key, 'an object');
    return null;
  }

  List<String>? strings(String key) {
    final List<Object?>? values = list(key);
    if (values == null) return null;
    final List<String> result = <String>[];
    for (final (int i, Object? value) in values.indexed) {
      if (value is String) {
        result.add(value);
      } else {
        parser.fail('${at(key)}[$i]', 'expected a string, got ${_describe(value)}');
      }
    }
    return result.length == values.length ? result : null;
  }

  Color? color(String key) => _color(raw(key), at(key));

  Color? _color(Object? value, String path) {
    if (value == null) return null;
    final Color? color = value is String ? _parseColor(value) : null;
    if (color == null) {
      parser.fail(
        path,
        'expected a colour as a hex string such as "#4E79A7", got ${_describe(value)}',
      );
    }
    return color;
  }

  List<Color>? colors(String key) {
    final List<Object?>? values = list(key);
    if (values == null) return null;
    if (values.isEmpty) {
      parser.fail(at(key), 'needs at least one colour');
      return null;
    }
    final List<Color> result = <Color>[
      // A null is not a colour either.
      for (final (int i, Object? value) in values.indexed)
        ?_color(value ?? false, '${at(key)}[$i]'),
    ];
    return result.length == values.length ? result : null;
  }
}

// Sort indices once for all columns. The stable sort keeps rows at the
// same position in the order they were written.
List<int> _rowOrder(List<num> positions) =>
    positions.asMap().keys.sortedWith((int a, int b) => positions[a].compareTo(positions[b]));

String _plain(double value) => value == value.roundToDouble() ? '${value.round()}' : '$value';

/// The name [value] stands for: a string that is not empty, or a number,
/// which is a name as it is for categories. Null for anything else.
String? _name(Object? value) => switch (value) {
  final String text when text.isNotEmpty => text,
  final num number when _placed(number) => _plain(number.toDouble()),
  _ => null,
};

// A series as it was written: its positions are still numbers, names or
// dates, which only the chart as a whole can turn into x values.
class _Raw {
  _Raw(this.index, this.type, this.obj);

  final int index;
  final SpecSeriesType type;
  final _Obj obj;

  String get path => obj.path;

  /// The position of each row as written, or null when the data is a plain
  /// list of values, one for each position.
  List<Object>? rawXs;
  List<List<double>> columns = <List<double>>[];
  List<double> xs = <double>[];
  Map<DateTime, double> days = <DateTime, double>{};
  bool failed = false;

  // A treemap: the names of its tiles, when its rows name them, and the
  // groups of each tile, when one is in a group.
  List<String>? names;
  List<List<String>>? groups;

  // A timeline: the lane, the start and the end of each row as written, and
  // its texts, when one has a text.
  List<String> lanes = <String>[];
  List<Object> starts = <Object>[];
  List<Object> ends = <Object>[];
  List<String?>? texts;

  bool get onY2 => obj.map['axis'] == 'y2';

  bool get isRange =>
      (type == SpecSeriesType.bar || type == SpecSeriesType.area) && columns.length == 2;
}

const Map<String, SpecSeriesType> _types = <String, SpecSeriesType>{
  'line': SpecSeriesType.line,
  'area': SpecSeriesType.area,
  'bar': SpecSeriesType.bar,
  'scatter': SpecSeriesType.scatter,
  'candlestick': SpecSeriesType.candlestick,
  'heatmap': SpecSeriesType.heatmap,
  'calendar': SpecSeriesType.calendar,
  'pie': SpecSeriesType.pie,
  'radar': SpecSeriesType.radar,
  'rose': SpecSeriesType.rose,
  'gauge': SpecSeriesType.gauge,
  'treemap': SpecSeriesType.treemap,
  'timeline': SpecSeriesType.timeline,
  'histogram': SpecSeriesType.histogram,
};

const Set<SpecSeriesType> _cartesian = <SpecSeriesType>{
  SpecSeriesType.line,
  SpecSeriesType.area,
  SpecSeriesType.bar,
  SpecSeriesType.scatter,
  SpecSeriesType.candlestick,
  SpecSeriesType.histogram,
};

const Set<SpecSeriesType> _lines = <SpecSeriesType>{SpecSeriesType.line, SpecSeriesType.area};

// The series whose colours stand for values.
const Set<SpecSeriesType> _shaded = <SpecSeriesType>{
  SpecSeriesType.heatmap,
  SpecSeriesType.calendar,
  SpecSeriesType.treemap,
};

// The series types a property applies to. One that is not listed applies to
// every type.
final Map<String, Set<SpecSeriesType>> _appliesTo = <String, Set<SpecSeriesType>>{
  'data': SpecSeriesType.values.toSet()..remove(SpecSeriesType.gauge),
  'value': <SpecSeriesType>{SpecSeriesType.gauge},
  'color': SpecSeriesType.values.toSet()
    ..remove(SpecSeriesType.pie)
    ..remove(SpecSeriesType.candlestick),
  'axis': _cartesian,
  // The tiles of a treemap always have their names and values, and a bar of
  // a timeline the text of its row.
  'labels': SpecSeriesType.values.toSet()
    ..remove(SpecSeriesType.candlestick)
    ..remove(SpecSeriesType.calendar)
    ..remove(SpecSeriesType.gauge)
    ..remove(SpecSeriesType.treemap)
    ..remove(SpecSeriesType.timeline),
  'curve': _lines,
  'width': _lines,
  'dash': _lines,
  'points': _lines,
  'movingAverage': <SpecSeriesType>{SpecSeriesType.line},
  'exponentialMovingAverage': <SpecSeriesType>{SpecSeriesType.line},
  'bins': <SpecSeriesType>{SpecSeriesType.histogram},
  'binWidth': <SpecSeriesType>{SpecSeriesType.histogram},
  'style': <SpecSeriesType>{SpecSeriesType.candlestick},
  'upColor': <SpecSeriesType>{SpecSeriesType.candlestick},
  'downColor': <SpecSeriesType>{SpecSeriesType.candlestick},
  'rows': <SpecSeriesType>{SpecSeriesType.heatmap},
  'steps': _shaded,
  'min': _shaded,
  'max': _shaded,
  'colors': _shaded,
  'weekStart': <SpecSeriesType>{SpecSeriesType.calendar},
  'hole': <SpecSeriesType>{SpecSeriesType.pie},
  'fill': <SpecSeriesType>{SpecSeriesType.radar},
  'zones': <SpecSeriesType>{SpecSeriesType.gauge},
  'needle': <SpecSeriesType>{SpecSeriesType.gauge},
};

// The properties of the description that only some kinds of chart have.
const Map<String, Set<SpecKind>> _rootAppliesTo = <String, Set<SpecKind>>{
  'categories': <SpecKind>{
    SpecKind.cartesian,
    SpecKind.heatmap,
    SpecKind.pie,
    SpecKind.radial,
    SpecKind.treemap,
    SpecKind.timeline,
  },
  'x': <SpecKind>{SpecKind.cartesian, SpecKind.heatmap, SpecKind.timeline},
  'y': <SpecKind>{
    SpecKind.cartesian,
    SpecKind.heatmap,
    SpecKind.pie,
    SpecKind.radial,
    SpecKind.gauge,
    SpecKind.treemap,
    SpecKind.timeline,
  },
  'y2': <SpecKind>{SpecKind.cartesian},
  'stacked': <SpecKind>{SpecKind.cartesian, SpecKind.radial},
  'horizontal': <SpecKind>{SpecKind.cartesian},
  'barWidth': <SpecKind>{SpecKind.cartesian, SpecKind.timeline},
  'minBarWidth': <SpecKind>{SpecKind.cartesian, SpecKind.timeline},
  'maxBarWidth': <SpecKind>{SpecKind.cartesian, SpecKind.timeline},
  'maxLabelWidth': <SpecKind>{SpecKind.radial},
  'maxLabelLines': <SpecKind>{SpecKind.radial},
  'zoom': <SpecKind>{SpecKind.cartesian, SpecKind.timeline},
  'grid': <SpecKind>{SpecKind.cartesian, SpecKind.radial, SpecKind.timeline},
  'referenceLines': <SpecKind>{SpecKind.cartesian},
  'referenceBands': <SpecKind>{SpecKind.cartesian},
};

// The properties of an axis each kind of chart reads. A chart with axes
// reads them all.
const Set<String> _titleAndShow = <String>{'title', 'show'};
const Set<String> _affixes = <String>{'prefix', 'suffix'};
const Set<String> _endsAndAffixes = <String>{'min', 'max', 'prefix', 'suffix'};

// What a row of each type holds, for the messages.
const Map<SpecSeriesType, String> _rowShapes = <SpecSeriesType, String>{
  SpecSeriesType.line: '[x, y]',
  SpecSeriesType.area: '[x, y] or [x, low, high]',
  SpecSeriesType.bar: '[x, y] or [x, low, high]',
  SpecSeriesType.scatter: '[x, y] or [x, y, size]',
  SpecSeriesType.candlestick: '[x, open, high, low, close]',
  SpecSeriesType.calendar: '[date, value]',
  SpecSeriesType.pie: '[name, value]',
  SpecSeriesType.radar: '[name, value]',
  SpecSeriesType.rose: '[name, value]',
  SpecSeriesType.treemap: '[name, value] or [name, value, group]',
  SpecSeriesType.timeline: '[lane, start, end] or [lane, start, end, label]',
};

String _dataHint(SpecSeriesType type) => switch (type) {
  SpecSeriesType.histogram => 'a list of numeric observations such as [12, 12, 20, 35]',
  SpecSeriesType.candlestick =>
    'a list of [x, open, high, low, close] rows, such as [["2026-03-02", 10, 12, 9, 11]]',
  SpecSeriesType.calendar => 'a list of [date, value] rows, such as [["2026-03-02", 4]]',
  SpecSeriesType.heatmap =>
    'a list with one list of numbers for each row of cells, such as [[1, 2, 3], [4, 5, 6]]',
  SpecSeriesType.pie || SpecSeriesType.radar || SpecSeriesType.rose =>
    'a list of numbers, one for each of the categories, or of [name, value] rows',
  SpecSeriesType.treemap =>
    'a list of [name, value] or [name, value, group] rows, such as [["France", 68, "Europe"]], '
        'or of numbers, one for each of the categories',
  SpecSeriesType.timeline =>
    'a list of [lane, start, end] or [lane, start, end, label] rows, such as '
        '[["Design", "2026-03-02", "2026-03-06"]]',
  _ => 'a list of numbers such as [12, 15, 9], or of ${_rowShapes[type]} rows',
};

class _Parser {
  final List<ChartSpecError> errors = <ChartSpecError>[];

  void fail(String path, String message) => errors.add(ChartSpecError(path, message));

  SpecChart? read(Object? source) {
    Object? json = source;
    if (json is String) {
      String text = json.trim();
      if (text.startsWith('```')) {
        final int firstLine = text.indexOf('\n');
        final int close = text.lastIndexOf('```');
        if (firstLine > 0 && close > firstLine) text = text.substring(firstLine + 1, close);
      }
      try {
        json = jsonDecode(text);
      } on FormatException catch (error) {
        final int? offset = error.offset;
        fail(
          '',
          'not valid JSON: ${error.message}${offset == null ? '' : ' at character $offset'}',
        );
        return null;
      }
    }
    if (json is! Map<Object?, Object?>) {
      fail('', 'expected a JSON object with a "series" list, got ${_describe(json)}');
      return null;
    }
    final SpecChart? chart = _chart(json);
    return errors.isEmpty ? chart : null;
  }

  // ------------------------------------------------------------- series

  _Raw? _series(Object? json, int index) {
    final String path = 'series[$index]';
    if (json is! Map<Object?, Object?>) {
      fail(path, 'expected an object with a "type", got ${_describe(json)}');
      return null;
    }
    final _Obj obj = _Obj(this, json, path, specSeriesProperties);
    if (!obj.has('type')) {
      fail(obj.at('type'), 'is required: one of ${_quoted(_types.keys)}');
      return null;
    }
    final SpecSeriesType? type = obj.choice('type', _types);
    if (type == null) return null;
    final _Raw raw = _Raw(index, type, obj);
    for (final String key in obj.present) {
      final Set<SpecSeriesType>? types = _appliesTo[key];
      if (types != null && !types.contains(type)) {
        fail(
          obj.at(key),
          'applies to ${_quoted(types.map((SpecSeriesType t) => t.name))} series only, '
          'not to "${type.name}"',
        );
        raw.failed = true;
      }
    }
    if (type == SpecSeriesType.gauge) {
      if (!obj.has('value')) {
        fail(obj.at('value'), 'is required: the number the gauge shows');
        raw.failed = true;
      }
      return raw;
    }
    final List<Object?>? data = obj.list('data');
    if (data == null) {
      if (!obj.has('data')) fail(obj.at('data'), 'is required: ${_dataHint(type)}');
      raw.failed = true;
      return raw;
    }
    final int before = errors.length;
    switch (type) {
      case SpecSeriesType.heatmap:
        _matrix(raw, data);
      case SpecSeriesType.treemap:
        _tiles(raw, data);
      case SpecSeriesType.timeline:
        _spans(raw, data);
      default:
        _rows(raw, data);
    }
    if (errors.length > before) raw.failed = true;
    return raw;
  }

  // The data of a heatmap: one list of numbers for each row of cells.
  void _matrix(_Raw raw, List<Object?> data) {
    final String path = raw.obj.at('data');
    if (data.isEmpty) {
      fail(path, 'needs ${_dataHint(raw.type)}');
      return;
    }
    int? width;
    for (final (int r, Object? line) in data.indexed) {
      if (line is! List<Object?>) {
        fail('$path[$r]', 'expected a list of numbers, got ${_describe(line)}');
        return;
      }
      if (width != null && line.length != width) {
        fail('$path[$r]', 'has ${line.length} values but the first row has $width');
        return;
      }
      width = line.length;
      final List<double> values = <double>[];
      for (final (int c, Object? value) in line.indexed) {
        if (value != null && !_placed(value)) {
          fail('$path[$r][$c]', 'expected a number or null, got ${_describe(value)}');
          return;
        }
        values.add(value == null ? double.nan : (value as num).toDouble());
      }
      raw.columns.add(values);
    }
    if (width == 0) fail('$path[0]', 'needs at least one value');
    raw.xs = List<double>.generate(width ?? 0, (int i) => i.toDouble());
  }

  // The data of a treemap: plain values, named by the categories of the
  // chart, or rows that name their tiles and may put them into groups.
  void _tiles(_Raw raw, List<Object?> data) {
    final String path = raw.obj.at('data');
    final String shape = _rowShapes[raw.type]!;
    final Object? first = data.nonNulls.firstOrNull;

    final List<double> values = <double>[];
    raw
      ..columns = <List<double>>[values]
      ..xs = <double>[];
    if (first is! List<Object?>) {
      for (final (int i, Object? value) in data.indexed) {
        if (value != null && !_placed(value)) {
          fail(
            '$path[$i]',
            'expected a number or null, got ${_describe(value)}'
                '${value is List<Object?> ? '; write every value as a row or none' : ''}',
          );
          return;
        }
        values.add(value == null ? double.nan : (value as num).toDouble());
      }
      raw.xs = List<double>.generate(values.length, (int i) => i.toDouble());
      return;
    }
    final List<String> names = <String>[];
    final List<List<String>> groups = <List<String>>[];
    for (final (int i, Object? row) in data.indexed) {
      if (row is! List<Object?>) {
        fail(
          '$path[$i]',
          'expected $shape, got ${_describe(row)}; write every value as a row or none',
        );
        return;
      }
      if (row.length != 2 && row.length != 3) {
        fail(
          '$path[$i]',
          'expected $shape, got a row of ${row.length} ${row.length == 1 ? 'value' : 'values'}',
        );
        return;
      }
      final String? name = _name(row[0]);
      if (name == null) {
        fail('$path[$i][0]', 'expected a name, got ${_describe(row[0])}');
        return;
      }
      final Object? value = row[1];
      if (value != null && !_placed(value)) {
        fail('$path[$i][1]', 'expected a number or null, got ${_describe(value)}');
        return;
      }
      final Object? group = row.length == 3 ? row[2] : null;
      final List<String> within = <String>[];
      if (group is List<Object?>) {
        for (final (int j, Object? part) in group.indexed) {
          final String? outer = _name(part);
          if (outer == null) {
            fail('$path[$i][2][$j]', 'expected the name of a group, got ${_describe(part)}');
            return;
          }
          within.add(outer);
        }
      } else if (group != null) {
        final String? outer = _name(group);
        if (outer == null) {
          fail(
            '$path[$i][2]',
            'expected the name of a group, or a list of names from the outermost group in, '
                'got ${_describe(group)}',
          );
          return;
        }
        within.add(outer);
      }
      names.add(name);
      values.add(value == null ? double.nan : (value as num).toDouble());
      groups.add(within);
    }
    raw
      ..xs = List<double>.generate(values.length, (int i) => i.toDouble())
      ..names = names
      ..groups = groups.any((List<String> g) => g.isNotEmpty) ? groups : null;
  }

  // The data of a timeline: rows of a lane, a start and an end, and maybe a
  // text. Whether the ends are dates or numbers, and where each lane is, is
  // for the chart as a whole to say.
  void _spans(_Raw raw, List<Object?> data) {
    final String path = raw.obj.at('data');
    final String shape = _rowShapes[raw.type]!;
    raw.columns = <List<double>>[<double>[], <double>[]];
    final Object? first = data.nonNulls.firstOrNull;
    if (first is! List<Object?>) {
      if (data.isNotEmpty) fail(path, 'expected ${_dataHint(raw.type)}');
      return;
    }
    final List<String?> texts = <String?>[];
    for (final (int i, Object? row) in data.indexed) {
      if (row is! List<Object?>) {
        fail('$path[$i]', 'expected $shape, got ${_describe(row)}');
        return;
      }
      if (row.length != 3 && row.length != 4) {
        fail(
          '$path[$i]',
          'expected $shape, got a row of ${row.length} ${row.length == 1 ? 'value' : 'values'}',
        );
        return;
      }
      final String? lane = _name(row[0]);
      if (lane == null) {
        fail('$path[$i][0]', 'expected the name of a lane, got ${_describe(row[0])}');
        return;
      }
      for (int c = 1; c <= 2; c++) {
        final Object? end = row[c];
        if (end is String ? end.isEmpty : !_placed(end)) {
          fail(
            '$path[$i][$c]',
            'expected a date such as "2026-03-01", or a number, got ${_describe(end)}',
          );
          return;
        }
      }
      final Object? text = row.length == 4 ? row[3] : null;
      if (text != null && text is! String) {
        fail('$path[$i][3]', 'expected a string or null, got ${_describe(text)}');
        return;
      }
      raw.lanes.add(lane);
      raw.starts.add(row[1]!);
      raw.ends.add(row[2]!);
      texts.add(text == null || (text as String).isEmpty ? null : text);
    }
    raw.texts = texts.any((String? t) => t != null) ? texts : null;
  }

  // The data of every other type: a plain list of values, or rows that
  // start with a position.
  void _rows(_Raw raw, List<Object?> data) {
    final String path = raw.obj.at('data');
    final SpecSeriesType type = raw.type;
    final Object? first = data.nonNulls.firstOrNull;
    if (type == SpecSeriesType.histogram && first is List<Object?>) {
      fail(path, 'expected ${_dataHint(type)}');
      return;
    }
    final bool needsRows = type == SpecSeriesType.candlestick || type == SpecSeriesType.calendar;
    if (first is! List<Object?>) {
      if (needsRows && data.isNotEmpty) {
        fail(path, 'expected ${_dataHint(type)}');
        return;
      }
      final List<double> values = <double>[];
      for (final (int i, Object? value) in data.indexed) {
        if (value != null && !_placed(value)) {
          fail(
            '$path[$i]',
            'expected a number or null, got ${_describe(value)}'
                '${value is List<Object?> ? '; write every value as a row or none' : ''}',
          );
          return;
        }
        values.add(value == null ? double.nan : (value as num).toDouble());
      }
      // A candlestick series without rows still has its four columns.
      raw.columns = type == SpecSeriesType.candlestick
          ? List<List<double>>.generate(4, (_) => <double>[])
          : <List<double>>[values];
      raw.xs = List<double>.generate(values.length, (int i) => i.toDouble());
      return;
    }
    final String shape = _rowShapes[type]!;
    final int length = first.length;
    final bool fits = switch (type) {
      SpecSeriesType.candlestick => length == 5,
      SpecSeriesType.area ||
      SpecSeriesType.bar ||
      SpecSeriesType.scatter => length == 2 || length == 3,
      _ => length == 2,
    };
    if (!fits) {
      fail(
        '$path[${data.indexOf(first)}]',
        'expected $shape, got a row of $length ${length == 1 ? 'value' : 'values'}',
      );
      return;
    }
    final List<Object> rawXs = <Object>[];
    final List<List<double>> columns = List<List<double>>.generate(length - 1, (_) => <double>[]);
    for (final (int i, Object? row) in data.indexed) {
      if (row is! List<Object?>) {
        fail(
          '$path[$i]',
          'expected $shape, got ${_describe(row)}; write every value as a row or none',
        );
        return;
      }
      if (row.length != length) {
        fail('$path[$i]', 'has ${row.length} values but the first row has $length');
        return;
      }
      final Object? x = row.first;
      if (x is String ? x.isEmpty : !_placed(x)) {
        fail(
          '$path[$i][0]',
          'expected ${type == SpecSeriesType.calendar ? 'a date such as "2026-03-01"' : 'a number, a name or a date'}, '
              'got ${_describe(x)}',
        );
        return;
      }
      rawXs.add(x!);
      for (int c = 1; c < length; c++) {
        final Object? value = row[c];
        if (value != null && !_placed(value)) {
          fail('$path[$i][$c]', 'expected a number or null, got ${_describe(value)}');
          return;
        }
        columns[c - 1].add(value == null ? double.nan : (value as num).toDouble());
      }
    }
    raw.rawXs = rawXs;
    // A range is written [x, low, high]; the series read the high first.
    raw.columns = (type == SpecSeriesType.bar || type == SpecSeriesType.area) && columns.length == 2
        ? <List<double>>[columns[1], columns[0]]
        : columns;
  }

  // -------------------------------------------------------------- chart

  SpecChart? _chart(Map<Object?, Object?> json) {
    final _Obj root = _Obj(this, json, '', specRootProperties);
    final Object? version = root.raw('version');
    if (version != null && version != ChartSpec.version) {
      fail(
        'version',
        'expected ${ChartSpec.version}, the version of the format this plot_twist reads, '
            'got ${_describe(version)}',
      );
    }
    final List<Object?>? list = root.list('series');
    if (list == null || list.isEmpty) {
      if (list != null || !root.has('series')) {
        fail(
          'series',
          '${list == null ? 'is required: ' : 'needs '}a list with at least one series, '
              'such as [{"type": "bar", "data": [3, 5, 4]}]',
        );
      }
      return null;
    }
    final List<_Raw> raws = <_Raw>[];
    bool complete = true;
    for (final (int i, Object? item) in list.indexed) {
      final _Raw? raw = _series(item, i);
      if (raw == null) {
        complete = false;
      } else {
        raws.add(raw);
      }
    }
    if (raws.isEmpty) return null;

    // The first series says what kind of chart this is.
    final SpecKind kind = raws.first.type.kind;
    for (final _Raw raw in raws.skip(1)) {
      if (raw.type.kind == kind) continue;
      fail(
        raw.obj.at('type'),
        'a "${raw.type.name}" series cannot share a chart with a "${raws.first.type.name}" '
        'series; give it a chart of its own',
      );
      complete = false;
    }
    if (!complete) return null;
    const Set<SpecKind> single = <SpecKind>{
      SpecKind.pie,
      SpecKind.heatmap,
      SpecKind.calendar,
      SpecKind.treemap,
    };
    if (single.contains(kind) && raws.length > 1) {
      fail('series[1]', '${kind.phrase} has one series; give this one a chart of its own');
    }
    for (final String key in root.present) {
      final Set<SpecKind>? kinds = _rootAppliesTo[key];
      if (kinds != null && !kinds.contains(kind)) {
        fail(key, 'does not apply to ${kind.phrase}');
      }
    }

    final List<String>? given = root.strings('categories');
    if (given != null) {
      if (given.isEmpty) fail('categories', 'needs at least one name');
      final Set<String> seen = <String>{};
      for (final (int i, String name) in given.indexed) {
        if (!seen.add(name)) fail('categories[$i]', '"${_clip(name)}" is given twice');
      }
    }

    final _Obj? xObj = _axisObject(root, 'x', kind);
    final _Obj? yObj = _axisObject(root, 'y', kind);
    final _Obj? y2Obj = _axisObject(root, 'y2', kind);

    final bool horizontal = root.boolean('horizontal') ?? false;
    final Object? stacking = root.raw('stacked');
    final bool percent = stacking == 'percent';
    final bool stacked = percent || stacking == true;
    if (stacking != null && stacking is! bool && !percent) {
      root.expected('stacked', 'true, false or "percent"');
    }
    if (percent && (kind == SpecKind.cartesian || kind == SpecKind.radial)) {
      _checkPercent(raws);
    }
    if (horizontal && kind == SpecKind.cartesian) {
      for (final _Raw raw in raws) {
        if (raw.type != SpecSeriesType.bar) {
          fail(
            'horizontal',
            'applies to a chart of bars only, and ${raw.path} is a "${raw.type.name}" series',
          );
          break;
        }
      }
      if (y2Obj != null || raws.any((_Raw raw) => raw.onY2)) {
        fail('horizontal', 'a chart of horizontal bars has one value axis: leave "y2" out');
      }
    }

    // Positions: names, dates and numbers become x values.
    final _Positions positions = _Positions(this, kind, given);
    if (kind == SpecKind.cartesian || kind == SpecKind.radial || kind == SpecKind.pie) {
      positions.decide(xObj, raws);
      if (raws.any((_Raw raw) => raw.type == SpecSeriesType.histogram)) {
        if (positions.type != SpecAxisType.linear) {
          fail(given == null ? 'x.type' : 'categories', 'a histogram needs a linear x axis');
        }
        if (stacking == true && !raws.any((_Raw raw) => raw.type.stackable)) {
          fail('stacked', 'a histogram counts individual samples and cannot be stacked');
        }
      }
      for (final _Raw raw in raws) {
        if (!raw.failed) positions.resolve(raw);
      }
      positions.finish(raws);
    } else if (kind == SpecKind.heatmap) {
      _heatmap(raws.first, given);
    } else if (kind == SpecKind.calendar) {
      _calendar(raws.first);
    } else if (kind == SpecKind.treemap) {
      _treemap(raws.first, given);
    }
    final List<List<int>> stacks = stacked ? _alignStacks(raws, percent) : const <List<int>>[];

    final bool heatmap = kind == SpecKind.heatmap;
    final SpecAxis x;
    final SpecAxis y;
    if (kind == SpecKind.timeline) {
      final (SpecAxisType along, List<String> lanes) = _timeline(xObj, raws, given);
      x = _axis(xObj, along, kind, isValue: false);
      // The lanes, from the top down. Only the title and whether the axis is
      // shown are read; the rest was reported.
      y = SpecAxis(
        type: SpecAxisType.category,
        title: yObj?.string('title'),
        show: yObj?.boolean('show') ?? true,
        categories: lanes,
        fixedBands: true,
      );
    } else {
      x = _axis(xObj, heatmap ? SpecAxisType.category : positions.type, kind, isValue: false)
          .copyWith(
            // The slices of a pie that was given no names have none.
            categories: heatmap
                ? given
                : (kind == SpecKind.pie && !positions.named ? null : positions.names),
            fixedBands: given != null,
          );
      y = _axis(yObj, null, kind, isValue: true);
    }
    final SpecAxis? y2 = y2Obj != null || raws.any((_Raw raw) => raw.onY2)
        ? _axis(y2Obj, null, kind, isValue: true)
        : null;
    if (percent) {
      for (final (String key, SpecAxis? axis) in [('y', y), ('y2', y2)]) {
        if (axis?.type == SpecAxisType.log &&
            raws.any((_Raw s) => s.type.stackable && s.onY2 == (key == 'y2'))) {
          fail('$key.type', 'a 100% stack needs a linear value axis');
        }
      }
    }

    final List<SpecLine> lines = kind == SpecKind.cartesian
        ? _lines(root, positions, hasY2: y2 != null)
        : const <SpecLine>[];
    final List<SpecBand> bands = kind == SpecKind.cartesian
        ? _bands(root, positions, y, y2)
        : const <SpecBand>[];
    final SpecLegend? legend = root.choice('legend', const <String, SpecLegend>{
      'top': SpecLegend.top,
      'bottom': SpecLegend.bottom,
      'left': SpecLegend.left,
      'right': SpecLegend.right,
      'none': SpecLegend.none,
    });
    final List<SpecSeries> series = <SpecSeries>[for (final _Raw raw in raws) _finish(raw)];
    if (kind == SpecKind.gauge && series.length > 1) {
      for (final (int i, SpecSeries s) in series.indexed) {
        if (s.zones.isNotEmpty || s.needle) {
          fail(
            'series[$i].${s.zones.isNotEmpty ? 'zones' : 'needle'}',
            'applies to a chart with one gauge; several gauges are drawn as rings',
          );
        }
      }
    }
    // A gauge runs from 0 to 100 where the description does not say: one end
    // alone has to leave room before the other.
    if (kind == SpecKind.gauge) {
      if (y.min == null && y.max != null && y.max! <= 0) {
        fail('y.max', 'must be more than the min of a gauge, which is 0 where y.min is left out');
      } else if (y.max == null && y.min != null && y.min! >= 100) {
        fail('y.min', 'must be less than the max of a gauge, which is 100 where y.max is left out');
      }
    }
    final double? maxLabelWidth = root.number('maxLabelWidth');
    if (maxLabelWidth != null && maxLabelWidth <= 0) {
      fail('maxLabelWidth', 'must be greater than zero');
    }
    return SpecChart(
      kind: kind,
      series: series,
      title: root.string('title'),
      description: root.string('description'),
      x: x,
      y: y,
      y2: y2,
      lines: lines,
      bands: bands,
      legend: legend,
      tooltip: root.boolean('tooltip') ?? true,
      zoom: root.boolean('zoom') ?? false,
      grid: root.boolean('grid') ?? true,
      horizontal: horizontal,
      barWidth: _barWidth(root, kind, raws),
      maxLabelWidth: maxLabelWidth,
      maxLabelLines: root.integer('maxLabelLines', min: 1, max: 20),
      stacked: stacked,
      percent: percent,
      stacks: stacks,
      animate: root.boolean('animate') ?? true,
      colors: root.colors('colors'),
    );
  }

  BarWidth? _barWidth(_Obj root, SpecKind kind, List<_Raw> raws) {
    if (kind != SpecKind.cartesian && kind != SpecKind.timeline) return null;
    double? pixels(String key) {
      if (!root.has(key)) return null;
      if (kind != SpecKind.timeline && !raws.any((_Raw s) => s.type == SpecSeriesType.bar)) {
        fail(key, 'needs a bar or timeline series');
        return null;
      }
      final double? value = root.number(key);
      if (value != null && value <= 0) {
        fail(key, 'must be greater than zero');
        return null;
      }
      return value;
    }

    final double? fixed = pixels('barWidth');
    final double? min = pixels('minBarWidth');
    final double? max = pixels('maxBarWidth');
    if (fixed != null) {
      if (min != null || max != null) {
        fail('barWidth', 'use a fixed width or the limits "minBarWidth" and "maxBarWidth"');
        return null;
      }
      return BarWidth.fixed(fixed);
    }
    if (min == null && max == null) return null;
    if (min != null && max != null && min > max) {
      fail('maxBarWidth', 'must be at least minBarWidth, which is ${_plain(min)}');
      return null;
    }
    return BarWidth(min: min ?? 0, max: max ?? double.infinity);
  }

  _Obj? _axisObject(_Obj root, String key, SpecKind kind) {
    final Map<Object?, Object?>? map = root.object(key);
    // An axis this kind of chart does not have was reported as a whole.
    if (map == null || !_rootAppliesTo[key]!.contains(kind)) return null;
    final _Obj obj = _Obj(this, map, key, specAxisProperties);
    final Set<String>? read = switch (kind) {
      SpecKind.cartesian => null,
      SpecKind.heatmap => _titleAndShow,
      SpecKind.pie || SpecKind.treemap => _affixes,
      SpecKind.radial || SpecKind.gauge => _endsAndAffixes,
      SpecKind.calendar => const <String>{},
      // Along a timeline everything an axis has; across it, its lanes.
      SpecKind.timeline => key == 'x' ? null : _titleAndShow,
    };
    if (read != null) {
      for (final String name in obj.present) {
        if (!read.contains(name)) fail(obj.at(name), 'does not apply to ${kind.phrase}');
      }
    }
    return obj;
  }

  SpecAxis _axis(_Obj? obj, SpecAxisType? resolved, SpecKind kind, {required bool isValue}) {
    if (obj == null) return SpecAxis(type: resolved ?? SpecAxisType.linear);
    SpecAxisType type = resolved ?? SpecAxisType.linear;
    if (isValue) {
      final SpecAxisType? written = obj.choice('type', const <String, SpecAxisType>{
        'linear': SpecAxisType.linear,
        'log': SpecAxisType.log,
        'time': SpecAxisType.time,
        'category': SpecAxisType.category,
      });
      if (written == SpecAxisType.time || written == SpecAxisType.category) {
        fail(obj.at('type'), 'a value axis is "linear" or "log", got "${written!.name}"');
      } else if (written != null) {
        type = written;
      }
    }
    double? end(String key) {
      final Object? value = obj.raw(key);
      if (value == null) return null;
      if (type == SpecAxisType.category) {
        fail(obj.at(key), 'does not apply to a category axis');
        return null;
      }
      if (type == SpecAxisType.time) {
        if (value is! String && obj.number(key) == null) return null;
        final String? wanted = _noDate(value, 'a date such as "2026-03-01"');
        if (wanted != null) obj.expected(key, wanted);
        return wanted == null ? _moment(value) : null;
      }
      if (type == SpecAxisType.log) return obj.number(key, min: double.minPositive);
      return obj.number(key);
    }

    final double? min = end('min');
    final double? max = end('max');
    if (min != null && max != null && max <= min) {
      fail(obj.at('max'), 'must be more than min, which is ${obj.raw('min')}');
    }
    return SpecAxis(
      type: type,
      title: obj.string('title'),
      min: min,
      max: max != null && min != null && max <= min ? null : max,
      prefix: obj.string('prefix') ?? '',
      suffix: obj.string('suffix') ?? '',
      reversed: obj.boolean('reversed') ?? false,
      show: obj.boolean('show') ?? true,
    );
  }

  void _heatmap(_Raw raw, List<String>? categories) {
    if (raw.failed) return;
    final List<String>? rows = raw.obj.strings('rows');
    if (rows != null && rows.length != raw.columns.length) {
      fail(raw.obj.at('rows'), 'has ${rows.length} names but data has ${raw.columns.length} rows');
    }
    if (categories != null && categories.length != raw.xs.length) {
      fail(
        raw.obj.at('data'),
        'has ${raw.xs.length} values in each row but there are ${categories.length} categories',
      );
    }
  }

  void _treemap(_Raw raw, List<String>? categories) {
    if (raw.failed || categories == null) return;
    final String path = raw.obj.at('data');
    if (raw.names != null) {
      fail(
        'categories',
        'name the tiles of a treemap whose data is plain numbers; the rows of $path name '
            'their own',
      );
      return;
    }
    final int count = raw.columns.first.length;
    if (count != categories.length) {
      fail(
        path,
        'has $count ${count == 1 ? 'value' : 'values'} but there are ${categories.length} '
        'categories',
      );
      return;
    }
    raw.names = categories;
  }

  // Puts the bars of the timelines on their lanes and along x, whose kind
  // follows from the data unless x.type says it. Returns that kind and the
  // lanes, from the top down.
  (SpecAxisType, List<String>) _timeline(_Obj? xObj, List<_Raw> raws, List<String>? given) {
    final SpecAxisType? written = xObj?.choice('type', _Positions._axisTypes);
    if (written == SpecAxisType.log || written == SpecAxisType.category) {
      fail(
        xObj!.at('type'),
        'a timeline runs along a "time" or a "linear" axis, got "${written!.name}"',
      );
    }
    final bool dates = raws.any(
      (_Raw raw) => <Object>[...raw.starts, ...raw.ends].any((Object end) => end is String),
    );
    final SpecAxisType along = written == SpecAxisType.time || written == SpecAxisType.linear
        ? written!
        : (dates ? SpecAxisType.time : SpecAxisType.linear);

    final List<String> lanes = given == null ? <String>[] : List<String>.of(given);
    final Map<String, int> places = <String, int>{};
    for (final (int i, String lane) in lanes.indexed) {
      places.putIfAbsent(lane, () => i);
    }
    double? place(Object end, String path) {
      if (along == SpecAxisType.time) {
        final String? wanted = _noDate(
          end,
          'a date such as "2026-03-01" or "2026-03-01T14:30:00Z", or milliseconds since 1970',
        );
        if (wanted != null) fail(path, 'expected $wanted, got ${_describe(end)}');
        return wanted == null ? _moment(end) : null;
      }
      if (end is String) {
        fail(path, 'expected a number, got ${_describe(end)}; for dates set x.type to "time"');
        return null;
      }
      return (end as num).toDouble();
    }

    for (final _Raw raw in raws) {
      if (raw.failed) continue;
      final String path = raw.obj.at('data');
      final List<int> rows = <int>[];
      final List<double> ends = <double>[];
      final List<double> starts = <double>[];
      for (int i = 0; i < raw.lanes.length; i++) {
        final String lane = raw.lanes[i];
        int? at = places[lane];
        if (at == null && given != null) {
          fail(
            '$path[$i][0]',
            '"${_clip(lane)}" is not one of the categories'
                '${given.length <= 12 ? ': ${_quoted(given)}' : ''}',
          );
          raw.failed = true;
          break;
        }
        at ??= places[lane] = lanes.length;
        if (at == lanes.length) lanes.add(lane);
        // The first problem of a series is enough to put it right.
        final double? start = place(raw.starts[i], '$path[$i][1]');
        final double? end = start == null ? null : place(raw.ends[i], '$path[$i][2]');
        if (start == null || end == null) {
          raw.failed = true;
          break;
        }
        if (end < start) {
          final Object written = raw.starts[i];
          final String shown = written is String
              ? '"${_clip(written)}"'
              : _plain((written as num).toDouble());
          fail('$path[$i][2]', 'must not be before the start, which is $shown');
          raw.failed = true;
          break;
        }
        rows.add(at);
        starts.add(start);
        ends.add(end);
      }
      if (raw.failed) continue;
      // The rows in the order of their lanes, and in the order they were
      // written within a lane: the later on top.
      final List<int> order = _rowOrder(rows);
      raw
        ..xs = <double>[for (final int i in order) rows[i].toDouble()]
        ..columns = <List<double>>[ends.slice(order), starts.slice(order)]
        ..texts = raw.texts?.slice(order);
    }
    return (along, lanes);
  }

  void _calendar(_Raw raw) {
    if (raw.failed) return;
    final List<Object> dates = raw.rawXs ?? const <Object>[];
    for (final (int i, Object date) in dates.indexed) {
      final String? wanted = _noDate(date, 'a date such as "2026-03-01"');
      if (wanted != null) {
        fail('${raw.obj.at('data')}[$i][0]', 'expected $wanted, got ${_describe(date)}');
        return;
      }
      final DateTime day = date is String
          ? DateTime.parse(date)
          : DateTime.fromMillisecondsSinceEpoch((date as num).round(), isUtc: true);
      // A null stays in the map: it leaves the cell of that day out.
      raw.days[DateTime.utc(day.year, day.month, day.day)] = raw.columns.first[i];
    }
  }

  // Validate before sorting rows, so the path points into the input.
  void _checkPercent(List<_Raw> raws) {
    if (!raws.any((_Raw raw) => raw.type.stackable)) {
      fail('stacked', '"percent" needs a bar, area or rose series');
      return;
    }
    for (final _Raw raw in raws) {
      if (raw.failed || !raw.type.stackable || raw.isRange) continue;
      for (final (int i, double value) in raw.columns.first.indexed) {
        if (value < 0) {
          final String path = '${raw.obj.at('data')}[$i]';
          fail(
            raw.rawXs == null ? path : '$path[1]',
            'a 100% stack cannot contain negative values',
          );
        }
      }
    }
  }

  // Stacked series stand on each other row by row, so the series of a stack
  // get the same rows: a position one of them lacks becomes a gap.
  List<List<int>> _alignStacks(List<_Raw> raws, bool percent) {
    final List<_Raw> layers = <_Raw>[];
    for (final _Raw raw in raws) {
      if (raw.failed || !raw.type.stackable) continue;
      if (raw.isRange) {
        fail(raw.obj.at('data'), 'a stacked series has one value for each position, not a range');
        continue;
      }
      layers.add(raw);
    }
    final List<List<int>> stacks = <List<int>>[];
    final Iterable<List<_Raw>> groups = layers.groupBy((_Raw s) => (s.type, s.onY2)).values;
    for (final List<_Raw> stack in groups) {
      if (stack.length < 2 && !percent) continue;
      stacks.add(<int>[for (final _Raw raw in stack) raw.index]);
      final List<double> all = <double>{for (final _Raw raw in stack) ...raw.xs}.toList()..sort();
      for (final _Raw raw in stack) {
        if (listEquals(raw.xs, all)) continue;
        final Map<double, double> byX = <double, double>{
          for (final (int i, double x) in raw.xs.indexed) x: raw.columns.first[i],
        };
        raw
          ..xs = all
          ..columns = <List<double>>[
            <double>[for (final double x in all) byX[x] ?? double.nan],
          ];
      }
    }
    return stacks;
  }

  bool _onY2(_Obj obj, {required bool hasY2, required String kind}) {
    final bool onY2 = obj.choice('axis', const <String, bool>{'y': false, 'y2': true}) ?? false;
    if (onY2 && obj.has('x')) {
      fail(obj.at('axis'), 'applies to a horizontal $kind, one with a "y"');
    } else if (onY2 && !hasY2) {
      fail(obj.at('axis'), 'is "y2" but no series is on that axis');
    }
    return onY2;
  }

  List<SpecLine> _lines(_Obj root, _Positions positions, {required bool hasY2}) {
    final List<Object?>? list = root.list('referenceLines');
    if (list == null) return const <SpecLine>[];
    final List<SpecLine> lines = <SpecLine>[];
    for (final (int i, Object? item) in list.indexed) {
      final String path = 'referenceLines[$i]';
      if (item is! Map<Object?, Object?>) {
        fail(path, 'expected an object with a "y" or an "x", got ${_describe(item)}');
        continue;
      }
      final _Obj obj = _Obj(this, item, path, specLineProperties);
      final bool vertical = obj.has('x');
      if (vertical == obj.has('y')) {
        fail(path, 'needs either "y", for a horizontal line, or "x", for a vertical one');
        continue;
      }
      final Object? x = obj.raw('x');
      double? value;
      if (!vertical) {
        value = obj.number('y');
      } else if (x is String || _placed(x)) {
        value = positions.position(x!, obj.at('x'), mayAdd: false);
      } else {
        obj.expected('x', 'a number, the name of a category or a date');
      }
      final bool onY2 = _onY2(obj, hasY2: hasY2, kind: 'line');
      final SpecLine line = SpecLine(
        vertical: vertical,
        value: value ?? 0,
        label: obj.string('label'),
        color: obj.color('color'),
        dash: obj.boolean('dash') ?? true,
        onY2: onY2,
      );
      if (value != null) lines.add(line);
    }
    return lines;
  }

  List<SpecBand> _bands(_Obj root, _Positions positions, SpecAxis y, SpecAxis? y2) {
    final List<SpecBand> bands = <SpecBand>[];
    for (final (int i, Object? item)
        in (root.list('referenceBands') ?? const <Object?>[]).indexed) {
      final String path = 'referenceBands[$i]';
      if (item is! Map<Object?, Object?>) {
        fail(path, 'expected an object with a "y" or an "x", got ${_describe(item)}');
        continue;
      }
      final _Obj obj = _Obj(this, item, path, specBandProperties);
      final bool vertical = obj.has('x');
      if (vertical == obj.has('y')) {
        fail(path, 'needs either "y" or "x" with two ends, such as "y": [18, 24]');
        continue;
      }
      final bool onY2 = _onY2(obj, hasY2: y2 != null, kind: 'band');
      final SpecAxisType type = vertical ? positions.type : (onY2 ? y2 ?? y : y).type;
      final String key = vertical ? 'x' : 'y';
      final List<Object?>? pair = obj.list(key);
      if (pair == null) continue;
      if (pair.length != 2) {
        fail(obj.at(key), 'needs exactly two ends, got ${pair.length}');
        continue;
      }
      double? edge(int index) {
        final Object? raw = pair[index];
        final String at = '${obj.at(key)}[$index]';
        if (!_placed(raw) && !(vertical && raw is String)) {
          final String what = vertical ? 'a number, a category or a date' : 'a number';
          fail(at, 'expected $what, got ${_describe(raw)}');
          return null;
        }
        final double? value = vertical
            ? positions.position(raw!, at, mayAdd: false)
            : (raw as num).toDouble();
        if (type == SpecAxisType.log && value != null && value <= 0) {
          fail(at, 'a log scale needs a positive value');
          return null;
        }
        return value;
      }

      final double? from = edge(0);
      final double? to = edge(1);
      // Category endpoints name whole cells, including a single category.
      final bool categories = type == SpecAxisType.category;
      if (from != null && to != null && (from > to || (!categories && from == to))) {
        fail(
          '${obj.at(key)}[1]',
          categories
              ? 'must be the same category as the first or a later one'
              : 'must be greater than the first end',
        );
      }
      bands.add(
        SpecBand(
          vertical: vertical,
          from: (from ?? 0) - (categories ? 0.5 : 0),
          to: (to ?? 0) + (categories ? 0.5 : 0),
          onY2: onY2,
          label: obj.string('label'),
          color: obj.color('color'),
          borderColor: obj.color('borderColor'),
          borderWidth: obj.number('borderWidth', min: 0, max: 24),
          dash: obj.boolean('dash') ?? false,
          includeInRange: obj.boolean('includeInRange') ?? !vertical,
        ),
      );
    }
    return bands;
  }

  SpecSeries _finish(_Raw raw) {
    final _Obj obj = raw.obj;
    final SpecSeriesType type = raw.type;
    final List<SpecZone> zones = <SpecZone>[];
    for (final (int i, Object? item) in (obj.list('zones') ?? const <Object?>[]).indexed) {
      final String path = '${obj.at('zones')}[$i]';
      if (item is! Map<Object?, Object?>) {
        fail(path, 'expected an object with "from", "to" and "color", got ${_describe(item)}');
        continue;
      }
      final _Obj zone = _Obj(this, item, path, specZoneProperties);
      for (final String key in specZoneProperties.keys) {
        if (!zone.has(key)) fail(zone.at(key), 'is required');
      }
      final double? from = zone.number('from');
      final double? to = zone.number('to');
      final Color? color = zone.color('color');
      if (from == null || to == null || color == null) continue;
      if (to <= from) {
        fail(zone.at('to'), 'must be more than from, which is ${_plain(from)}');
        continue;
      }
      zones.add(SpecZone(from, to, color));
    }
    final double? min = obj.number('min');
    final double? max = obj.number('max');
    if (min != null && max != null && max <= min) {
      fail(obj.at('max'), 'must be more than min, which is ${_plain(min)}');
    }
    final bool? needle = obj.boolean('needle');
    if (needle == false && zones.isNotEmpty) {
      fail(obj.at('needle'), 'a gauge with zones has a needle; leave "needle" or "zones" out');
    }
    if (type == SpecSeriesType.pie) {
      for (final (int i, double value) in (raw.columns.firstOrNull ?? const <double>[]).indexed) {
        if (value < 0) {
          fail('${obj.at('data')}[$i]', 'a slice cannot be negative, got ${_plain(value)}');
          break;
        }
      }
    }
    int? period(String key) {
      if (type != SpecSeriesType.line || raw.failed || !obj.has(key)) return null;
      if (raw.xs.isEmpty) {
        fail(obj.at(key), 'needs at least one row of data');
        return null;
      }
      return obj.integer(key, min: 1, max: raw.xs.length);
    }

    final int? movingAverage = period('movingAverage');
    final int? exponentialMovingAverage = period('exponentialMovingAverage');
    if (movingAverage != null && exponentialMovingAverage != null) {
      fail(
        obj.at('exponentialMovingAverage'),
        'cannot be combined with "movingAverage" on one line',
      );
    }
    final int? bins = obj.integer('bins', min: 1, max: HistogramData.maxBins);
    final double? binWidth = obj.number('binWidth');
    if (binWidth != null) {
      if (binWidth <= 0) fail(obj.at('binWidth'), 'must be greater than zero');
      if (bins != null) fail(obj.at('binWidth'), 'choose either "bins" or "binWidth"');
    }
    return SpecSeries(
      type: type,
      name: obj.string('name'),
      color: obj.color('color'),
      onY2: obj.choice('axis', const <String, bool>{'y': false, 'y2': true}) ?? false,
      labels: obj.boolean('labels') ?? false,
      xs: raw.xs,
      columns: raw.columns,
      curve:
          obj.choice('curve', const <String, LineCurve>{
            'linear': LineCurve.linear,
            'smooth': LineCurve.smooth,
            'step': LineCurve.step,
          }) ??
          LineCurve.linear,
      width: obj.number('width', min: 0, max: 24) ?? 2,
      dash: obj.boolean('dash') ?? false,
      points: obj.boolean('points') ?? false,
      movingAverage: movingAverage,
      exponentialMovingAverage: exponentialMovingAverage,
      bins: bins,
      binWidth: binWidth,
      style:
          obj.choice('style', const <String, CandleStyle>{
            'filled': CandleStyle.filled,
            'hollow': CandleStyle.hollow,
            'ohlc': CandleStyle.ohlc,
          }) ??
          CandleStyle.filled,
      upColor: obj.color('upColor'),
      downColor: obj.color('downColor'),
      rows: obj.strings('rows'),
      steps: obj.integer('steps', min: 2, max: 12),
      min: min,
      max: max,
      colors: obj.colors('colors'),
      days: raw.days,
      sundayFirst:
          obj.choice('weekStart', const <String, bool>{'monday': false, 'sunday': true}) ?? false,
      hole: obj.number('hole', min: 0, max: 0.9) ?? 0,
      fill: obj.boolean('fill') ?? true,
      value: obj.number('value') ?? 0,
      zones: zones,
      needle: needle ?? zones.isNotEmpty,
      names: raw.names,
      groups: raw.groups,
      texts: raw.texts,
    );
  }
}

// Turns the positions of the series, written as numbers, names or dates,
// into x values, and decides what kind of axis they lie along.
class _Positions {
  _Positions(this.parser, this.kind, this.given)
    : names = given == null ? null : List<String>.of(given);

  final _Parser parser;
  final SpecKind kind;

  /// The `categories` of the description.
  final List<String>? given;

  /// The names of the bands of a category axis: [given], or the names the
  /// series use, in the order they first appear.
  List<String>? names;
  final Map<String, int> _indexes = <String, int>{};

  /// Whether the positions have names: [given], or names the series use.
  bool get named => given != null || _indexes.isNotEmpty;

  SpecAxisType type = SpecAxisType.linear;

  static const Map<String, SpecAxisType> _axisTypes = <String, SpecAxisType>{
    'linear': SpecAxisType.linear,
    'log': SpecAxisType.log,
    'time': SpecAxisType.time,
    'category': SpecAxisType.category,
  };

  void decide(_Obj? xObj, List<_Raw> raws) {
    final List<String>? given = this.given;
    if (given != null) {
      for (final (int i, String name) in given.indexed) {
        _indexes.putIfAbsent(name, () => i);
      }
    }
    bool anyString = false;
    bool allDates = true;
    for (final _Raw raw in raws) {
      for (final Object x in raw.rawXs ?? const <Object>[]) {
        if (x is! String) continue;
        anyString = true;
        if (DateTime.tryParse(x) == null) allDates = false;
      }
    }
    final SpecAxisType? written = kind == SpecKind.cartesian
        ? xObj?.choice('type', _axisTypes)
        : null;
    if (kind != SpecKind.cartesian) {
      type = SpecAxisType.category;
    } else if (written != null) {
      type = written;
      if (given != null && written != SpecAxisType.category) {
        parser.fail(
          xObj!.at('type'),
          'is "${written.name}" but the chart has categories; leave one of the two out',
        );
      }
    } else if (given != null) {
      type = SpecAxisType.category;
    } else if (anyString) {
      type = allDates ? SpecAxisType.time : SpecAxisType.category;
    } else if (raws.every(
          (_Raw raw) => raw.rawXs == null && raw.type != SpecSeriesType.histogram,
        ) &&
        raws.any((_Raw raw) => raw.type == SpecSeriesType.bar)) {
      type = SpecAxisType.category;
    }
    if (type == SpecAxisType.category) names ??= <String>[];
  }

  /// The x value of a position written as [x], or null after reporting why
  /// it has none. With [mayAdd], a name no series used before becomes the
  /// next category of a chart that was given none.
  double? position(Object x, String path, {bool mayAdd = true}) {
    switch (type) {
      case SpecAxisType.category:
        if (x is String) {
          final int? known = _indexes[x];
          if (known != null) return known.toDouble();
          // A reference can also use the numbers assigned by finish().
          // Avoid building an index of every unnamed bar just for this.
          if (!mayAdd && given == null) {
            final int? n = int.tryParse(x);
            if (n != null && n > 0 && n <= names!.length && names![n - 1] == x) {
              return n - 1.0;
            }
          }
          if (given != null || !mayAdd) {
            parser.fail(
              path,
              '"${_clip(x)}" is not one of the categories'
              '${names!.length <= 12 ? ': ${_quoted(names!)}' : ''}',
            );
            return null;
          }
          names!.add(x);
          return (_indexes[x] = names!.length - 1).toDouble();
        }
        final num value = x as num;
        // Without a list of categories a number is a name like any other: the year 2020.
        // A place has a list to count in.
        if (given == null) return position(_plain(value.toDouble()), path, mayAdd: mayAdd);
        final int count = given!.length;
        if (value != value.roundToDouble() || value < 0 || value >= count) {
          parser.fail(
            path,
            'expected the name of a category or its place from 0 to ${count - 1}, '
            'got ${_describe(x)}',
          );
          return null;
        }
        return value.toDouble();
      case SpecAxisType.time:
        final String? wanted = _noDate(
          x,
          'a date such as "2026-03-01" or "2026-03-01T14:30:00Z", or milliseconds since 1970',
        );
        if (wanted != null) parser.fail(path, 'expected $wanted, got ${_describe(x)}');
        return wanted == null ? _moment(x) : null;
      case SpecAxisType.linear:
      case SpecAxisType.log:
        if (x is String) {
          parser.fail(
            path,
            'expected a number, got ${_describe(x)}; for names set x.type to "category", '
            'for dates to "time"',
          );
          return null;
        }
        return (x as num).toDouble();
    }
  }

  void resolve(_Raw raw) {
    final String path = raw.obj.at('data');
    final List<Object>? rawXs = raw.rawXs;
    final List<String>? given = this.given;
    if (rawXs == null) {
      // One value for each position, in order.
      final int count = raw.xs.length;
      final bool polar = kind != SpecKind.cartesian;
      if (given != null && (polar ? count != given.length : count > given.length)) {
        parser.fail(
          path,
          'has $count ${count == 1 ? 'value' : 'values'} but there are ${given.length} '
          'categories',
        );
        raw.failed = true;
      }
      return;
    }
    final List<double> xs = <double>[];
    bool sorted = true;
    for (final (int i, Object x) in rawXs.indexed) {
      final double? value = position(x, '$path[$i][0]');
      if (value == null) {
        raw.failed = true;
        return;
      }
      if (xs.isNotEmpty && value < xs.last) sorted = false;
      xs.add(value);
    }
    if (type == SpecAxisType.category) {
      final Set<double> seen = <double>{};
      for (final (int i, double x) in xs.indexed) {
        if (seen.add(x)) continue;
        parser.fail('$path[$i][0]', '${_describe(rawXs[i])} is given twice in this series');
        raw.failed = true;
        return;
      }
    }
    // Keep the original value columns when rows already run in x order.
    if (sorted) {
      raw.xs = xs;
      return;
    }
    final List<int> order = _rowOrder(xs);
    raw
      ..xs = xs.slice(order)
      ..columns = <List<double>>[
        for (final List<double> column in raw.columns) column.slice(order),
      ];
  }

  /// After every series is resolved: a chart on a circle gets a value for
  /// each of its categories, and positions that were only counted get names.
  void finish(List<_Raw> raws) {
    if (type != SpecAxisType.category) return;
    final List<String> names = this.names!;
    int longest = names.length;
    for (final _Raw raw in raws) {
      if (raw.failed) continue;
      for (final double x in raw.xs) {
        if (x + 1 > longest) longest = x.floor() + 1;
      }
    }
    // Positions without a name are numbered from 1.
    for (int i = names.length; i < longest; i++) {
      names.add('${i + 1}');
    }
    if (kind == SpecKind.cartesian) return;
    for (final _Raw raw in raws) {
      if (raw.failed) continue;
      final List<double> values = List<double>.filled(names.length, double.nan);
      for (final (int i, double x) in raw.xs.indexed) {
        if (x == x.roundToDouble() && x >= 0 && x < values.length) {
          values[x.round()] = raw.columns.first[i];
        }
      }
      final int gap = values.indexWhere((double v) => v.isNaN);
      if (gap >= 0 && raw.type != SpecSeriesType.pie) {
        parser.fail(raw.obj.at('data'), 'has no value for "${_clip(names[gap])}"');
        raw.failed = true;
        continue;
      }
      raw
        ..xs = List<double>.generate(values.length, (int i) => i.toDouble())
        ..columns = <List<double>>[
          // A slice without a value takes no room.
          <double>[for (final double v in values) v.isNaN ? 0 : v],
        ];
    }
  }
}
