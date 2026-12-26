import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Axis;

import 'chart_locale.dart';

/// One mark on a scale: a data [value] and its default text [label].
@immutable
class ChartTick {
  /// Creates a tick.
  const ChartTick(this.value, this.label, {this.level = 0});

  /// The data value the tick sits at.
  final double value;

  /// Default text for the tick. Axis label builders may ignore it.
  final String label;

  /// Significance of the tick. `0` is a regular tick; higher levels mark
  /// boundaries such as a new day on a time scale.
  final int level;

  @override
  bool operator ==(Object other) =>
      other is ChartTick && other.value == value && other.label == label && other.level == level;

  @override
  int get hashCode => Object.hash(value, label, level);

  @override
  String toString() => 'ChartTick($value, "$label")';
}

/// A list of ticks with value equality, so layout builders rebuild only when
/// the set of ticks actually changes.
@immutable
class ChartTickSet {
  /// Wraps [ticks].
  const ChartTickSet(this.ticks);

  /// An empty set.
  static const ChartTickSet empty = ChartTickSet(<ChartTick>[]);

  /// The ticks, in ascending value order.
  final List<ChartTick> ticks;

  @override
  bool operator ==(Object other) => other is ChartTickSet && listEquals(other.ticks, ticks);

  @override
  int get hashCode => Object.hashAll(ticks);
}

/// What a tick provider needs to know to place ticks.
@immutable
class ChartTickContext {
  /// Creates a tick context.
  const ChartTickContext({
    required this.min,
    required this.max,
    required this.extent,
    required this.direction,
    this.locale = const ChartLocaleData(),
  });

  /// Lower bound of the visible window, in data units.
  final double min;

  /// Upper bound of the visible window, in data units.
  final double max;

  /// Length of the axis in logical pixels.
  final double extent;

  /// Whether the scale runs horizontally or vertically on screen.
  final Axis direction;

  /// How the chart writes numbers and dates: what a `ChartLocale` above it
  /// says, or the default. Ticks without a format of their own write their
  /// labels with it.
  final ChartLocaleData locale;

  /// The default label of a tick at [value]: written by [locale], with the
  /// decimals that tell ticks a [step] apart. All labels of an axis that
  /// reaches 10,000 have their thousands apart.
  String formatNumber(double value, {double? step}) =>
      locale.formatNumber(value, step: step, among: math.max(min.abs(), max.abs()));

  /// A sensible number of ticks for [spacing] logical pixels between ticks.
  int targetCount(double? spacing) {
    if (!(extent > 0)) return 2;
    return math.max(2, (extent / _spacing(spacing)).floor());
  }

  double _spacing(double? own) => own ?? (direction == Axis.horizontal ? 84.0 : 44.0);
}

/// Formats a tick value for display.
typedef ChartValueFormatter = String Function(double value);

/// Decides where ticks go and what their default labels say.
///
/// Subclass this to provide a custom tick strategy; the built-in ones are
/// [LinearTicks], [LogTicks], [TimeTicks], [BandTicks] and [FixedTicks].
abstract class ChartTicks {
  /// Const constructor for subclasses.
  const ChartTicks();

  /// "Nice" 1-2-5 ticks for a linear scale.
  const factory ChartTicks.linear({double? spacing, ChartValueFormatter? format, int minorCount}) =
      LinearTicks;

  /// Ticks at exactly the given values.
  const factory ChartTicks.fixed(List<double> values, {ChartValueFormatter? format}) = FixedTicks;

  /// Ticks at whole numbers, for a band (category) scale: one for every band
  /// that is [spacing] logical pixels or more from the last.
  const factory ChartTicks.band({
    List<String>? labels,
    double? spacing,
    ChartValueFormatter? format,
    bool minor,
  }) = BandTicks;

  /// Returns the ticks to show for [context], in ascending order.
  List<ChartTick> generate(ChartTickContext context);

  /// Returns the values of the minor ticks for [context], in ascending
  /// order: marks without a label between the [major] ticks, which are what
  /// [generate] returned for the same context. The default is none.
  ///
  /// An axis draws a short mark at each and a grid can draw a fainter line.
  List<double> generateMinor(ChartTickContext context, List<ChartTick> major) => const <double>[];

  // Minor ticks closer together than this many logical pixels are left out:
  // they would run into one band.
  static const double _minorSpacing = 3;

  /// Returns a "nice" step (1, 2, 2.5 or 5 times a power of ten) close to [raw].
  static double niceStep(double raw) {
    if (!(raw > 0) || !raw.isFinite) return 1;
    final int power = (math.log(raw) / math.ln10).floor();
    // A power of an int is an int, which ends at 9 × 10¹⁸.
    final double exponent = math.pow(power > 18 ? 10.0 : 10, power).toDouble();
    final double fraction = raw / exponent;
    final double nice;
    if (fraction <= 1.0) {
      nice = 1;
    } else if (fraction <= 2.0) {
      nice = 2;
    } else if (fraction <= 2.5) {
      nice = 2.5;
    } else if (fraction <= 5.0) {
      nice = 5;
    } else {
      nice = 10;
    }
    return nice * exponent;
  }

  /// Formats [value] with just enough decimals to distinguish steps of [step].
  ///
  /// This is the default writing, with a decimal point and, from 10,000 on,
  /// commas between the thousands. A label that should follow the
  /// `ChartLocale` of the app is written by
  /// `ChartLocaleData.formatNumber`, or in a tick provider by
  /// [ChartTickContext.formatNumber].
  static String formatNumber(double value, {double? step}) =>
      const ChartLocaleData().formatNumber(value, step: step);
}

/// "Nice" ticks for a linear scale: multiples of 1, 2, 2.5 or 5 × 10ⁿ.
class LinearTicks extends ChartTicks {
  /// Creates linear ticks roughly [spacing] logical pixels apart.
  const LinearTicks({this.spacing, this.format, this.minorCount = 0});

  /// Target distance between ticks, in logical pixels.
  final double? spacing;

  /// Custom label formatter.
  final ChartValueFormatter? format;

  /// How many minor ticks divide the step between two ticks. `4` puts a
  /// minor tick at every fifth of a step. They are left out while they would
  /// be less than 3 logical pixels apart.
  final int minorCount;

  @override
  List<double> generateMinor(ChartTickContext context, List<ChartTick> major) {
    final double span = context.max - context.min;
    if (minorCount <= 0 || !(span > 0) || !span.isFinite) return const <double>[];
    final int parts = minorCount + 1;
    final double step = ChartTicks.niceStep(span / context.targetCount(spacing));
    final double minor = step / parts;
    if (minor * context.extent / span < ChartTicks._minorSpacing) return const <double>[];
    final List<double> values = <double>[];
    // Counted from the tick at or below the window, to avoid accumulating
    // floating point error.
    final double base = (context.min / step).floorToDouble() * step;
    for (int i = 1; i < 100000; i++) {
      final double value = base + i * minor;
      if (value > context.max + minor * 1e-9) break;
      if (i % parts == 0 || value < context.min - minor * 1e-9) continue;
      values.add((value / minor).roundToDouble() * minor);
    }
    return values;
  }

  @override
  List<ChartTick> generate(ChartTickContext context) {
    final double span = context.max - context.min;
    if (!(span > 0) || !span.isFinite) return const <ChartTick>[];
    final double step = ChartTicks.niceStep(span / context.targetCount(spacing));
    final double first = (context.min / step).ceilToDouble() * step;
    final List<ChartTick> ticks = <ChartTick>[];
    // Index-based to avoid accumulating floating point error.
    for (int i = 0; i < 1000; i++) {
      final double value = first + i * step;
      if (value > context.max + step * 1e-9) break;
      final double clean = (value / step).roundToDouble() * step;
      ticks.add(ChartTick(clean, format?.call(clean) ?? context.formatNumber(clean, step: step)));
    }
    return ticks;
  }

  @override
  bool operator ==(Object other) =>
      other is LinearTicks &&
      other.spacing == spacing &&
      other.format == format &&
      other.minorCount == minorCount;

  @override
  int get hashCode => Object.hash(spacing, format, minorCount);
}

/// Ticks at fixed values.
class FixedTicks extends ChartTicks {
  /// Creates ticks at [values].
  const FixedTicks(this.values, {this.format});

  /// The tick values.
  final List<double> values;

  /// Custom label formatter.
  final ChartValueFormatter? format;

  @override
  List<ChartTick> generate(ChartTickContext context) => <ChartTick>[
    for (final double v in values)
      if (v >= context.min && v <= context.max)
        ChartTick(v, format?.call(v) ?? context.formatNumber(v)),
  ];

  @override
  bool operator ==(Object other) =>
      other is FixedTicks && listEquals(other.values, values) && other.format == format;

  @override
  int get hashCode => Object.hash(Object.hashAll(values), format);
}

/// Ticks at powers of the base for a logarithmic scale.
class LogTicks extends ChartTicks {
  /// Creates logarithmic ticks.
  const LogTicks({this.base = 10, this.spacing, this.format, this.minor = false});

  /// The logarithm base.
  final double base;

  /// Target distance between ticks, in logical pixels.
  final double? spacing;

  /// Custom label formatter.
  final ChartValueFormatter? format;

  /// Whether there are minor ticks at the multiples of every power that have
  /// no label: 2, 3, 4 and so on up to 9 for base 10. Where the powers
  /// themselves are too many to label, the ones without a label are the
  /// minor ticks.
  final bool minor;

  @override
  List<double> generateMinor(ChartTickContext context, List<ChartTick> major) {
    if (!minor || !_shows(context)) return const <double>[];
    if (!(base > 0) || base == 1) return const <double>[];
    final double logBase = math.log(base);
    final int lo = (math.log(context.min) / logBase).floor();
    final int hi = (math.log(context.max) / logBase).ceil();
    // The space of one power. Its multiples crowd together towards the next
    // power, where the last two are a ninth of that apart for base 10.
    final double decade = context.extent * logBase / math.log(context.max / context.min);
    final bool multiples =
        base == base.roundToDouble() &&
        base > 2 &&
        decade * math.log(base / (base - 1)) / logBase >= ChartTicks._minorSpacing;
    if (!multiples && decade < ChartTicks._minorSpacing) return const <double>[];
    bool labelled(double v) => major.any((ChartTick t) => (t.value - v).abs() <= v * 1e-9);
    final List<double> values = <double>[];
    for (int e = lo; e <= hi; e++) {
      for (double m = 1; m < (multiples ? base : 2); m++) {
        final double v = _value(m, e);
        if (_contains(context, v) && !labelled(v)) values.add(v);
      }
    }
    return values;
  }

  @override
  List<ChartTick> generate(ChartTickContext context) {
    if (!_shows(context)) return const <ChartTick>[];
    // There are no powers of such a base to put ticks at.
    if (!(base > 0) || base == 1) return const <ChartTick>[];
    final int target = context.targetCount(spacing);
    final double logBase = math.log(base);
    final int lo = (math.log(context.min) / logBase).floor();
    final int hi = (math.log(context.max) / logBase).ceil();
    if (hi - lo > target) {
      // Many decades: label every n-th power, aligned to multiples of n.
      final int skip = ((hi - lo) / target).ceil();
      return <ChartTick>[
        for (int e = (lo / skip).ceil() * skip; e <= hi; e += skip)
          if (_contains(context, _value(1, e))) _tick(context, _value(1, e), 1),
      ];
    }
    // The finest set of mantissas that still fits: 1, then 1-2-5, then 1…9.
    final List<List<double>> sets = <List<double>>[
      const <double>[1],
      if (base == 10) const <double>[1, 2, 5],
      if (base == base.roundToDouble() && base > 2)
        <double>[for (int m = 1; m < base; m++) m.toDouble()],
    ];
    List<ChartTick> best = const <ChartTick>[];
    for (final List<double> mantissas in sets) {
      final List<ChartTick> ticks = <ChartTick>[
        for (int e = lo; e <= hi; e++)
          for (final double m in mantissas)
            if (_contains(context, _value(m, e))) _tick(context, _value(m, e), m == 1 ? 1 : 0),
      ];
      if (ticks.length > target) break;
      best = ticks;
    }
    // A window narrower than the decade structure: plain linear steps read better.
    if (best.length * 2 < target) {
      return LinearTicks(spacing: spacing, format: format).generate(context);
    }
    return best;
  }

  // Whether the window has two ends on the scale. A few hundred decades wide,
  // it reaches further than a double can: to zero or to infinity.
  static bool _shows(ChartTickContext context) =>
      context.min > 0 && context.max > context.min && context.max.isFinite;

  // m × baseᵉ; divides for negative exponents so 0.003 is the double nearest 0.003.
  double _value(double m, int e) =>
      e >= 0 ? m * math.pow(base, e).toDouble() : m / math.pow(base, -e).toDouble();

  static bool _contains(ChartTickContext context, double v) =>
      v >= context.min * (1 - 1e-12) && v <= context.max * (1 + 1e-12);

  ChartTick _tick(ChartTickContext context, double v, int level) =>
      ChartTick(v, format?.call(v) ?? context.formatNumber(v, step: v), level: level);

  @override
  bool operator ==(Object other) =>
      other is LogTicks &&
      other.base == base &&
      other.spacing == spacing &&
      other.format == format &&
      other.minor == minor;

  @override
  int get hashCode => Object.hash(base, spacing, format, minor);
}

/// Ticks at whole numbers, for band (category) scales.
class BandTicks extends ChartTicks {
  /// Creates band ticks. [labels] are looked up by index.
  const BandTicks({this.labels, this.spacing, this.format, this.minor = false});

  /// Category names, indexed by band value.
  final List<String>? labels;

  /// Minimum distance between labelled bands, in logical pixels.
  final double? spacing;

  /// Custom label formatter, used when [labels] has no entry.
  final ChartValueFormatter? format;

  /// Whether there are minor ticks at the borders between two bands, halfway
  /// between their values. They are left out while they would be less than 3
  /// logical pixels apart.
  final bool minor;

  @override
  List<double> generateMinor(ChartTickContext context, List<ChartTick> major) {
    final double span = context.max - context.min;
    if (!minor || !(span > 0) || !span.isFinite) return const <double>[];
    if (context.extent / span < ChartTicks._minorSpacing) return const <double>[];
    return <double>[
      for (double v = (context.min - 0.5).ceilToDouble() + 0.5; v <= context.max; v++) v,
    ];
  }

  @override
  List<ChartTick> generate(ChartTickContext context) {
    if (!context.min.isFinite || !context.max.isFinite) return const <ChartTick>[];
    // Further out than this a double skips whole numbers, and counting the
    // bands would not fit an int.
    const double far = 9007199254740991;
    final int lo = context.min.clamp(-far, far).ceil();
    final int hi = context.max.clamp(-far, far).floor();
    if (hi < lo) return const <ChartTick>[];
    final int count = hi - lo + 1;
    final int target = context.targetCount(spacing ?? 56);
    final int step = math.max(1, (count / target).ceil());
    final int first = (lo / step).ceil() * step;
    final List<ChartTick> ticks = <ChartTick>[];
    for (int i = first; i <= hi; i += step) {
      final List<String>? names = labels;
      final String label = names != null && i >= 0 && i < names.length
          ? names[i]
          : (format?.call(i.toDouble()) ?? context.locale.number(i.toDouble(), 0));
      ticks.add(ChartTick(i.toDouble(), label));
    }
    return ticks;
  }

  @override
  bool operator ==(Object other) =>
      other is BandTicks &&
      listEquals(other.labels, labels) &&
      other.spacing == spacing &&
      other.format == format &&
      other.minor == minor;

  @override
  int get hashCode =>
      Object.hash(labels == null ? null : Object.hashAll(labels!), spacing, format, minor);
}

// A step between time ticks: its unit, how many of them, and its length in
// milliseconds, on average for months and years.
typedef _TimeStep = (ChartTimeUnit, int, double);

/// The calendar unit a [TimeTicks] step is expressed in.
enum ChartTimeUnit {
  /// Milliseconds.
  millisecond,

  /// Seconds.
  second,

  /// Minutes.
  minute,

  /// Hours.
  hour,

  /// Days.
  day,

  /// Months.
  month,

  /// Years.
  year,
}

/// Formats a tick on a time scale.
typedef ChartTimeFormatter = String Function(DateTime time, ChartTimeUnit unit, bool isBoundary);

/// Calendar-aware ticks for a time scale whose values are milliseconds since
/// the Unix epoch.
class TimeTicks extends ChartTicks {
  /// Creates time ticks.
  const TimeTicks({this.spacing, this.utc = false, this.format});

  /// Target distance between ticks, in logical pixels.
  final double? spacing;

  /// Whether ticks align to UTC instead of local time.
  final bool utc;

  /// Custom label formatter.
  final ChartTimeFormatter? format;

  // (unit, count, approximate length in ms)
  static const List<_TimeStep> _steps = <_TimeStep>[
    (ChartTimeUnit.millisecond, 1, 1),
    (ChartTimeUnit.millisecond, 5, 5),
    (ChartTimeUnit.millisecond, 10, 10),
    (ChartTimeUnit.millisecond, 50, 50),
    (ChartTimeUnit.millisecond, 100, 100),
    (ChartTimeUnit.millisecond, 500, 500),
    (ChartTimeUnit.second, 1, 1e3),
    (ChartTimeUnit.second, 5, 5e3),
    (ChartTimeUnit.second, 15, 15e3),
    (ChartTimeUnit.second, 30, 30e3),
    (ChartTimeUnit.minute, 1, 60e3),
    (ChartTimeUnit.minute, 5, 300e3),
    (ChartTimeUnit.minute, 15, 900e3),
    (ChartTimeUnit.minute, 30, 1800e3),
    (ChartTimeUnit.hour, 1, 3600e3),
    (ChartTimeUnit.hour, 3, 10800e3),
    (ChartTimeUnit.hour, 6, 21600e3),
    (ChartTimeUnit.hour, 12, 43200e3),
    (ChartTimeUnit.day, 1, 86400e3),
    (ChartTimeUnit.day, 2, 172800e3),
    (ChartTimeUnit.day, 7, 604800e3),
    (ChartTimeUnit.day, 14, 1209600e3),
    (ChartTimeUnit.month, 1, 2629800e3),
    (ChartTimeUnit.month, 3, 7889400e3),
    (ChartTimeUnit.month, 6, 15778800e3),
    (ChartTimeUnit.year, 1, _year),
    (ChartTimeUnit.year, 2, 2 * _year),
    (ChartTimeUnit.year, 5, 5 * _year),
    (ChartTimeUnit.year, 10, 10 * _year),
    (ChartTimeUnit.year, 25, 25 * _year),
    (ChartTimeUnit.year, 100, 100 * _year),
    (ChartTimeUnit.year, 250, 250 * _year),
    (ChartTimeUnit.year, 500, 500 * _year),
    (ChartTimeUnit.year, 1000, 1000 * _year),
    (ChartTimeUnit.year, 2500, 2500 * _year),
    (ChartTimeUnit.year, 5000, 5000 * _year),
    (ChartTimeUnit.year, 10000, 10000 * _year),
    (ChartTimeUnit.year, 25000, 25000 * _year),
    (ChartTimeUnit.year, 50000, 50000 * _year),
    (ChartTimeUnit.year, 100000, 100000 * _year),
  ];

  // Steps for the wide gaps between those, taken only where the longer one
  // would leave an axis with a single label.
  static const List<_TimeStep> _between = <_TimeStep>[
    (ChartTimeUnit.year, 50, 50 * _year),
    (ChartTimeUnit.month, 2, 5259600e3),
    (ChartTimeUnit.day, 4, 345600e3),
    (ChartTimeUnit.hour, 2, 7200e3),
    (ChartTimeUnit.minute, 10, 600e3),
    (ChartTimeUnit.minute, 2, 120e3),
    (ChartTimeUnit.second, 10, 10e3),
    (ChartTimeUnit.second, 2, 2e3),
    (ChartTimeUnit.millisecond, 200, 200),
    (ChartTimeUnit.millisecond, 20, 20),
    (ChartTimeUnit.millisecond, 2, 2),
  ];

  static const double _year = 31557600e3;

  // As far as ticks go: a little less far than a DateTime does, so that the
  // start of a step and the time zone still fit.
  static const double _farthest = 8.6e15;
  static const int _lastYear = 274000;

  // How many average steps the longest two in a row take: July and August
  // are 62 days, and the day the clocks go back has 25 hours. That night a
  // step of some hours is longer still, which is left at that.
  static const double _two = 2.05;

  // The step of an axis that shows [span] ms: the first with room for its
  // labels. Where that one is so long that a window can hold a single tick,
  // which says nothing about the scale, it is the longest that puts at least
  // two in every window, as long as they still have two thirds of the room.
  // It goes by the width of the window only, so panning never changes it.
  _TimeStep _stepFor(ChartTickContext context, double span) {
    final double raw = span / context.targetCount(spacing);
    _TimeStep step = _steps.last;
    for (final _TimeStep candidate in _steps) {
      if (candidate.$3 >= raw) {
        step = candidate;
        break;
      }
    }
    if (step.$3 * _two <= span) return step;
    final double shortest = span / context.extent * context._spacing(spacing) * 2 / 3;
    _TimeStep? better;
    for (final _TimeStep candidate in _steps.followedBy(_between)) {
      if (candidate.$3 * _two > span || candidate.$3 < shortest) continue;
      if (better == null || candidate.$3 > better.$3) better = candidate;
    }
    return better ?? step;
  }

  DateTime _at(double ms) => DateTime.fromMillisecondsSinceEpoch(ms.round(), isUtc: utc);

  DateTime _make(int y, [int mo = 1, int d = 1, int h = 0, int mi = 0, int s = 0, int ms = 0]) =>
      utc ? DateTime.utc(y, mo, d, h, mi, s, ms) : DateTime(y, mo, d, h, mi, s, ms);

  DateTime _floor(DateTime t, ChartTimeUnit unit, int n) {
    switch (unit) {
      case ChartTimeUnit.year:
        return _make(t.year - t.year % n);
      case ChartTimeUnit.month:
        return _make(t.year, t.month - (t.month - 1) % n);
      case ChartTimeUnit.day:
        if (n == 1) return _make(t.year, t.month, t.day);
        // Steps of several days count from a fixed day, so ticks do not shift
        // while panning. Day 0 (1 January 1970) was a Thursday; steps of whole
        // weeks count from the Monday after it.
        final int index = DateTime.utc(t.year, t.month, t.day).millisecondsSinceEpoch ~/ 86400000;
        final int sinceTick = (index + (n % 7 == 0 ? 3 : 0)) % n;
        // Calendar days, not 24-hour spans: a day is longer or shorter when
        // the clocks change.
        return _make(t.year, t.month, t.day - sinceTick);
      case ChartTimeUnit.hour:
        return _make(t.year, t.month, t.day, t.hour - t.hour % n);
      case ChartTimeUnit.minute:
        return _make(t.year, t.month, t.day, t.hour, t.minute - t.minute % n);
      case ChartTimeUnit.second:
        return _make(t.year, t.month, t.day, t.hour, t.minute, t.second - t.second % n);
      case ChartTimeUnit.millisecond:
        return _make(
          t.year,
          t.month,
          t.day,
          t.hour,
          t.minute,
          t.second, //
          t.millisecond - t.millisecond % n,
        );
    }
  }

  // The first tick at or after the start of the step that [t] is in.
  DateTime? _firstTick(DateTime t, ChartTimeUnit unit, int n) =>
      unit == ChartTimeUnit.year ? _yearTick((t.year / n).ceil() * n) : _floor(t, unit, n);

  // The tick after [t], or null where the dates end.
  DateTime? _nextTick(DateTime t, ChartTimeUnit unit, int n) {
    if (unit == ChartTimeUnit.year) return _yearTick(t.year + n);
    return t.millisecondsSinceEpoch > _farthest ? null : _advance(t, unit, n);
  }

  DateTime? _yearTick(int year) => year > _lastYear ? null : _make(year);

  DateTime _advance(DateTime t, ChartTimeUnit unit, int n) {
    switch (unit) {
      case ChartTimeUnit.year:
        return _make(t.year + n);
      case ChartTimeUnit.month:
        return _make(t.year, t.month + n);
      case ChartTimeUnit.day:
        return _make(t.year, t.month, t.day + n);
      case ChartTimeUnit.hour:
        if (n == 1 || utc) return t.add(Duration(hours: n));
        // In local time the day of a clock change is an hour longer or
        // shorter. Go a step and a half ahead and back to the grid, so the
        // ticks stay at 0, 3, 6 … o'clock.
        return _floor(t.add(Duration(minutes: n * 90)), unit, n);
      case ChartTimeUnit.minute:
        return t.add(Duration(minutes: n));
      case ChartTimeUnit.second:
        return t.add(Duration(seconds: n));
      case ChartTimeUnit.millisecond:
        return t.add(Duration(milliseconds: n));
    }
  }

  // The pattern of `ChartLocaleData` a tick at a step of [unit] is written
  // in.
  static String _pattern(ChartTimeUnit unit, bool isBoundary) => switch (unit) {
    ChartTimeUnit.year => ChartLocaleData.year,
    ChartTimeUnit.month => isBoundary ? ChartLocaleData.year : ChartLocaleData.month,
    ChartTimeUnit.day => isBoundary ? ChartLocaleData.monthYear : ChartLocaleData.monthDay,
    ChartTimeUnit.hour ||
    ChartTimeUnit.minute => isBoundary ? ChartLocaleData.monthDay : ChartLocaleData.time,
    ChartTimeUnit.second => ChartLocaleData.timeSeconds,
    ChartTimeUnit.millisecond => ChartLocaleData.seconds,
  };

  /// The default label for [t] at a step of [unit], in English. Ticks
  /// without a [format] write it as the `ChartLocale` of the app says.
  static String defaultFormat(DateTime t, ChartTimeUnit unit, bool isBoundary) =>
      ChartLocaleData.defaultDate(t, _pattern(unit, isBoundary));

  bool _isBoundary(DateTime t, ChartTimeUnit unit) {
    switch (unit) {
      case ChartTimeUnit.year:
        return false;
      case ChartTimeUnit.month:
        return t.month == 1;
      case ChartTimeUnit.day:
        return t.day == 1 && t.month == 1;
      case ChartTimeUnit.hour:
      case ChartTimeUnit.minute:
        return t.hour == 0 && t.minute == 0;
      case ChartTimeUnit.second:
      case ChartTimeUnit.millisecond:
        return false;
    }
  }

  @override
  List<ChartTick> generate(ChartTickContext context) {
    final double span = context.max - context.min;
    if (!(span > 0) || !span.isFinite) return const <ChartTick>[];
    final (ChartTimeUnit unit, int n, _) = _stepFor(context, span);
    final List<ChartTick> ticks = <ChartTick>[];
    // A window can reach further than a DateTime can.
    if (context.min > _farthest || context.max < -_farthest) return ticks;
    DateTime? t = _firstTick(_at(math.max(context.min, -_farthest)), unit, n);
    for (int i = 0; i < 1000 && t != null; i++) {
      final double value = t.millisecondsSinceEpoch.toDouble();
      if (value > context.max) break;
      if (value >= context.min) {
        final bool boundary = _isBoundary(t, unit);
        ticks.add(
          ChartTick(
            value,
            format?.call(t, unit, boundary) ?? context.locale.date(t, _pattern(unit, boundary)),
            level: boundary ? 1 : 0,
          ),
        );
      }
      t = _nextTick(t, unit, n);
    }
    return ticks;
  }

  @override
  bool operator ==(Object other) =>
      other is TimeTicks && other.spacing == spacing && other.utc == utc && other.format == format;

  @override
  int get hashCode => Object.hash(spacing, utc, format);
}
