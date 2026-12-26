import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Writes [value] with [decimals] digits after the decimal point.
typedef ChartNumberFormatter = String Function(double value, int decimals);

/// Writes [time] as [pattern] says. The charts ask for the patterns that
/// [ChartLocaleData] names, such as [ChartLocaleData.monthDay].
typedef ChartDateFormatter = String Function(DateTime time, String pattern);

/// How charts write numbers and dates: the labels of an axis, the values in
/// a tooltip, data labels and the entries of a legend.
///
/// plot_twist has no locale data of its own. The default writes numbers with
/// a decimal point and commas between the thousands, and dates in English. A
/// `ChartLocale` above the charts replaces it with the formatters of the app.
/// With the `intl` package that is two lines:
///
/// ```dart
/// ChartLocale(
///   data: ChartLocaleData(
///     number: (double value, int decimals) =>
///         NumberFormat.decimalPatternDigits(locale: tag, decimalDigits: decimals).format(value),
///     date: (DateTime time, String pattern) => DateFormat(pattern, tag).format(time),
///   ),
///   child: app,
/// )
/// ```
///
/// The patterns a chart asks [date] for are skeletons of `intl`, so
/// `DateFormat(pattern, tag)` understands each of them. An app without `intl`
/// can give the symbols of its language to [ChartLocaleData.symbols].
///
/// Two of these are equal when their formatters are, so make one where it is
/// kept (a field, or a top-level value) instead of in a `build` method: a new
/// one lays the charts below it out again.
@immutable
class ChartLocaleData {
  /// Creates formatters. One that is left out writes as the default does.
  const ChartLocaleData({ChartNumberFormatter? number, ChartDateFormatter? date})
    : _number = number,
      _date = date;

  /// Formatters made of the symbols of one language, for an app that does
  /// not use the `intl` package.
  ///
  /// [decimal] stands between the whole part of a number and its decimals
  /// and [group] between groups of three digits; an empty [group], the
  /// default, writes no groups. [months] are twelve short names from January
  /// on and [weekdays] seven from Monday on; a list of another length is
  /// replaced by the English names. With [dayFirst] the day of the
  /// month comes before its name: "5 Jan" where the default writes "Jan 5".
  ///
  /// ```dart
  /// const ChartLocaleData german = ChartLocaleData.symbols(
  ///   decimal: ',',
  ///   group: '.',
  ///   months: ['Jan', 'Feb', 'März', 'Apr', 'Mai', 'Juni', 'Juli', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'],
  ///   weekdays: ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
  ///   dayFirst: true,
  /// );
  /// ```
  const factory ChartLocaleData.symbols({
    String decimal,
    String group,
    List<String> months,
    List<String> weekdays,
    bool dayFirst,
  }) = _SymbolsLocale;

  final ChartNumberFormatter? _number;
  final ChartDateFormatter? _date;

  /// A year: "2026".
  static const String year = 'y';

  /// A month by its short name: "Jan".
  static const String month = 'LLL';

  /// A day of the week by its short name: "Mon".
  static const String weekday = 'EEE';

  /// A month with its year: "Jan 2026".
  static const String monthYear = 'yMMM';

  /// A day of a month: "Jan 5".
  static const String monthDay = 'MMMd';

  /// A day with its year: "Jan 5, 2026".
  static const String fullDate = 'yMMMd';

  /// A day with its weekday and year: "Mon, Jan 5, 2026".
  static const String weekdayDate = 'yMMMEd';

  /// A time of day in hours and minutes: "15:00", or "3:00 PM" where the
  /// formatter of a locale writes it so.
  static const String time = 'jm';

  /// A time of day with seconds: "15:00:05".
  static const String timeSeconds = 'jms';

  /// Seconds with milliseconds: "05.123".
  static const String seconds = 'ss.SSS';

  static const List<String> _months = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];

  static const List<String> _weekdays = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// Writes [value] with [decimals] digits after the decimal point.
  String number(double value, int decimals) =>
      _number?.call(value, decimals) ?? defaultNumber(value, decimals);

  /// Writes [time] as [pattern] says: one of the patterns this class names.
  String date(DateTime time, String pattern) =>
      _date?.call(time, pattern) ?? defaultDate(time, pattern);

  /// The default of [number]: digits with a decimal point, and from 10,000 on
  /// with commas between groups of three.
  ///
  /// Four digits stay together, so that a year on a scale of numbers is
  /// "2026". Where they stand beside longer numbers [formatNumber] groups
  /// them too. `ChartLocaleData.symbols()` writes numbers without groups.
  static String defaultNumber(double value, int decimals) => _digits(value, decimals, '.', ',', 5);

  // [value] with [decimal] before its decimals, and with [group] between
  // groups of three digits where it has [from] digits or more before them.
  static String _digits(double value, int decimals, String decimal, String group, int from) {
    final String plain = value.abs().toStringAsFixed(decimals);
    final int point = plain.indexOf('.');
    String whole = point < 0 ? plain : plain.substring(0, point);
    // A number too large for digits is written with an exponent, and one that
    // is not finite as a word: both are left as they are.
    if (group.isNotEmpty && whole.length >= from && value.isFinite && !whole.contains('e')) {
      final StringBuffer grouped = StringBuffer();
      for (int i = 0; i < whole.length; i++) {
        if (i > 0 && (whole.length - i) % 3 == 0) grouped.write(group);
        grouped.write(whole[i]);
      }
      whole = grouped.toString();
    }
    // A value that rounds to zero has no sign.
    final String sign = value < 0 && double.parse(plain) != 0 ? '-' : '';
    return point < 0 ? '$sign$whole' : '$sign$whole$decimal${plain.substring(point + 1)}';
  }

  /// The default of [date]: English, with a 24-hour clock.
  static String defaultDate(DateTime time, String pattern) =>
      _write(time, pattern, _months, _weekdays, false);

  static String _two(int v) => v < 10 ? '0$v' : '$v';

  static String _write(
    DateTime t,
    String pattern,
    List<String> months,
    List<String> weekdays,
    bool dayFirst,
  ) {
    final String name = months[t.month - 1];
    final String day = dayFirst ? '${t.day} $name' : '$name ${t.day}';
    return switch (pattern) {
      year => '${t.year}',
      month => name,
      weekday => weekdays[t.weekday - 1],
      monthYear => '$name ${t.year}',
      monthDay => day,
      fullDate => dayFirst ? '$day ${t.year}' : '$day, ${t.year}',
      weekdayDate =>
        dayFirst
            ? '${weekdays[t.weekday - 1]} $day ${t.year}'
            : '${weekdays[t.weekday - 1]}, $day, ${t.year}',
      time => '${_two(t.hour)}:${_two(t.minute)}',
      timeSeconds => '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}',
      seconds => '${_two(t.second)}.${t.millisecond.toString().padLeft(3, '0')}',
      // A pattern the charts do not ask for: the day, in the order of ISO 8601.
      _ => '${t.year}-${_two(t.month)}-${_two(t.day)}',
    };
  }

  /// How many decimals tell values a [step] apart: 2.5 needs one and 0.25
  /// two. Without a [step] it goes by the size of [value]: none for a whole
  /// number, and otherwise more the smaller the value is, so that 0.0004 is
  /// not written as zero.
  static int decimalsFor(double value, {double? step}) {
    int decimals = 0;
    if (step != null && step > 0) {
      // The fewest decimals that write the step exactly.
      double scaled = step;
      while (decimals < 10 && (scaled - scaled.roundToDouble()).abs() > 1e-9 * scaled.abs()) {
        scaled *= 10;
        decimals++;
      }
    } else {
      final double abs = value.abs();
      if (abs != abs.roundToDouble()) decimals = abs < 1 ? 3 : (abs < 100 ? 2 : 1);
      // Two digits of a small value. What is smaller still is more likely the
      // error of a calculation than a value.
      if (decimals == 3 && abs >= 1e-9) {
        decimals = math.max(3, 1 - (math.log(abs) / math.ln10).floor());
      }
    }
    return decimals;
  }

  /// Writes [value] with the decimals [decimalsFor] gives it, or with
  /// [decimals] of your own. A value that is not finite gives an empty text.
  ///
  /// [among] is the largest of the numbers that are read together with
  /// [value]: the end of an axis for its labels. From 10,000 on the default
  /// groups the digits of all of them, so "5,000" stands beside "10,000".
  String formatNumber(double value, {double? step, int? decimals, double? among}) {
    if (!value.isFinite) return '';
    final int digits = decimals ?? decimalsFor(value, step: step);
    // A value that rounds to zero is written as zero, not as "-0".
    final double shown = value.abs() < 0.5 / math.pow(10, digits) ? 0 : value;
    final bool long = among != null && among.abs() >= 10000;
    // The formatter of an app has rules of its own.
    return long && _number == null && runtimeType == ChartLocaleData
        ? _digits(shown, digits, '.', ',', 4)
        : number(shown, digits);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other.runtimeType == runtimeType &&
          other is ChartLocaleData &&
          other._number == _number &&
          other._date == _date);

  @override
  int get hashCode => Object.hash(runtimeType, _number, _date);
}

class _SymbolsLocale extends ChartLocaleData {
  const _SymbolsLocale({
    this.decimal = '.',
    this.group = '',
    this.months = ChartLocaleData._months,
    this.weekdays = ChartLocaleData._weekdays,
    this.dayFirst = false,
  });

  final String decimal;
  final String group;
  final List<String> months;
  final List<String> weekdays;
  final bool dayFirst;

  @override
  String number(double value, int decimals) =>
      ChartLocaleData._digits(value, decimals, decimal, group, 4);

  @override
  String date(DateTime time, String pattern) => ChartLocaleData._write(
    time,
    pattern,
    // A list of the wrong length gives the English names.
    months.length == 12 ? months : ChartLocaleData._months,
    weekdays.length == 7 ? weekdays : ChartLocaleData._weekdays,
    dayFirst,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is _SymbolsLocale &&
          other.decimal == decimal &&
          other.group == group &&
          listEquals(other.months, months) &&
          listEquals(other.weekdays, weekdays) &&
          other.dayFirst == dayFirst);

  @override
  int get hashCode =>
      Object.hash(decimal, group, Object.hashAll(months), Object.hashAll(weekdays), dayFirst);
}
