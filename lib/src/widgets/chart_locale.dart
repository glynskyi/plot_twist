import 'package:flutter/widgets.dart';

import '../core/chart_locale.dart';

/// Tells the charts below it how to write numbers and dates.
///
/// Every label a chart writes by itself goes through it: the ticks of an
/// axis, the values of the default tooltip, data labels and the entries of a
/// legend. A label with a `format` of its own is written by that format.
///
/// Put one above the app, with the formatters of its locale:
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
/// Without a `ChartLocale`, numbers have a decimal point and dates are in
/// English.
class ChartLocale extends InheritedWidget {
  /// Creates a locale for the charts in [child].
  const ChartLocale({super.key, required this.data, required super.child});

  /// The formatters of the subtree.
  final ChartLocaleData data;

  /// The formatters for [context]: those of the closest `ChartLocale` above
  /// it, or the default.
  static ChartLocaleData of(BuildContext context) => maybeOf(context) ?? const ChartLocaleData();

  /// The formatters of the closest `ChartLocale` above [context], or null
  /// when there is none.
  static ChartLocaleData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChartLocale>()?.data;

  @override
  bool updateShouldNotify(ChartLocale oldWidget) => oldWidget.data != data;
}
