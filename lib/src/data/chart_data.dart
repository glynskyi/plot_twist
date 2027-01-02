import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/chart_locale.dart';
import '../core/range.dart';

part 'histogram.dart';
part 'moving_average.dart';
part 'percent_stack.dart';

/// One layer's original value and its share of a stack, from 0 to 100.
typedef ChartShare = ({double value, double percent});

/// Column-oriented storage for the data of one series: an x column plus one
/// or more value columns, held in typed arrays.
///
/// Keep a `ChartData` in your state (not in `build`) and mutate it: series
/// listen to it, so appending, prepending or evicting rows repaints the chart
/// and re-fits automatic ranges without rebuilding any widget.
///
/// Rows can be added at both ends cheaply. Use `double.nan` as a value to
/// leave a gap. Range queries are fast when x is sorted ascending, which is
/// tracked automatically ([isSorted]).
class ChartData extends ChangeNotifier {
  /// Creates an empty store with [valueColumns] value columns.
  ChartData({int valueColumns = 1, int capacity = 64})
    : assert(valueColumns >= 1),
      assert(capacity >= 0),
      _capacity = capacity,
      _columns = List<Float64List>.generate(valueColumns + 1, (_) => Float64List(capacity)),
      _indexes = List<_MinMaxIndex?>.filled(valueColumns, null);

  /// Creates a store from parallel lists of x and y values.
  factory ChartData.fromXY(List<double> x, List<double> y) =>
      ChartData(capacity: x.length)..addAll(x, y);

  /// Counts finite values of [column] in equal intervals. The source x
  /// coordinates do not affect the result. Each output x is a bin centre
  /// and its y is the count, including zero for an empty bin.
  ///
  /// Choose [bins] for a number of intervals from the minimum to the
  /// maximum, or [binWidth] to align intervals to multiples of a width.
  /// By default the count is one plus the ceiling of log2(sample count).
  /// Constant data produces one bin. An empty sample produces none.
  ///
  /// The result follows edits to [source]. Dispose it to stop listening.
  /// For a chart, `HistogramSeries` manages the result automatically.
  static HistogramData histogram(ChartData source, {int column = 0, int? bins, double? binWidth}) {
    RangeError.checkValueInInterval(column, 0, source.valueColumns - 1, 'column');
    if (bins != null && binWidth != null) {
      throw ArgumentError('Choose bins or binWidth.');
    }
    if (bins != null) RangeError.checkValueInInterval(bins, 1, HistogramData.maxBins, 'bins');
    if (binWidth != null && (!binWidth.isFinite || binWidth <= 0)) {
      throw ArgumentError.value(binWidth, 'binWidth', 'Expected a positive finite width');
    }
    return HistogramData._(source, column, bins, binWidth);
  }

  /// A live, read-only simple moving average of [source].
  ///
  /// Each output row keeps its x and averages the last [window] rows in
  /// storage order, including that row. A window needs [window] finite
  /// values. Until then, and after a gap, the result is NaN. A window of
  /// one copies each finite value. [window] must be positive.
  ///
  /// [columns] selects one or more value columns, in output order. For
  /// example, `ChartData.movingAverage(candles, window: 20, columns: [3])`
  /// puts the average closing price in column 0.
  ///
  /// Keep the result in state, change [source] and dispose the result when
  /// done to stop listening. For a single line, `LineSeries(movingAverage: …)`
  /// manages this for you.
  factory ChartData.movingAverage(
    ChartData source, {
    required int window,
    List<int> columns = const <int>[0],
  }) => ChartData._average(source, window, columns, exponential: false);

  /// A live, read-only exponential moving average (EMA) of [source].
  ///
  /// The first [window] consecutive finite samples seed the EMA with their
  /// arithmetic mean. Each later sample has weight `2 / (window + 1)` and
  /// the previous EMA carries the remaining weight. A non-finite sample
  /// starts a new run. Values are NaN until a run has [window] samples.
  ///
  /// As in [ChartData.movingAverage], [window] counts rows in storage order
  /// and must be positive. Each of the selected [columns] is independent.
  /// For example, `ChartData.exponentialMovingAverage(candles, window: 12,
  /// columns: [3])` tracks closing prices in output column 0.
  ///
  /// Dispose the result when done to stop listening to [source]. For one
  /// line, `LineSeries(exponentialMovingAverage: 12, …)` manages the result.
  factory ChartData.exponentialMovingAverage(
    ChartData source, {
    required int window,
    List<int> columns = const <int>[0],
  }) => ChartData._average(source, window, columns, exponential: true);

  factory ChartData._average(
    ChartData source,
    int window,
    List<int> columns, {
    required bool exponential,
  }) {
    if (window < 1) throw RangeError.range(window, 1, null, 'window');
    if (columns.isEmpty) {
      throw ArgumentError.value(columns, 'columns', 'Select at least one column');
    }
    for (final int column in columns) {
      RangeError.checkValueInInterval(column, 0, source.valueColumns - 1, 'column');
    }
    return _MovingAverage(source, window, columns, exponential: exponential);
  }

  /// Creates a store from y values spaced [step] apart, starting at [start].
  factory ChartData.fromValues(Iterable<double> values, {double start = 0, double step = 1}) {
    final List<double> ys = values.toList(growable: false);
    final ChartData data = ChartData(capacity: ys.length);
    data._reserve(back: ys.length);
    for (int i = 0; i < ys.length; i++) {
      data._columns[0][data._start + i] = start + i * step;
      data._columns[1][data._start + i] = ys[i];
    }
    data._appended(ys.length);
    return data;
  }

  /// Creates a store with [length] rows produced by [generator].
  factory ChartData.generate(int length, (double x, double y) Function(int index) generator) {
    final ChartData data = ChartData(capacity: length);
    data._reserve(back: length);
    for (int i = 0; i < length; i++) {
      final (double x, double y) = generator(i);
      data._columns[0][data._start + i] = x;
      data._columns[1][data._start + i] = y;
    }
    data._appended(length);
    return data;
  }

  /// Creates a store from a table: each list in [rows] is one row, with a
  /// value for every value column. The x values start at [start] and are
  /// [step] apart.
  ///
  /// This is the shape a `HeatmapSeries` reads: a row is one position along
  /// x, a value column one position along y.
  factory ChartData.fromRows(List<List<double>> rows, {double start = 0, double step = 1}) {
    final int columns = rows.isEmpty ? 1 : rows.first.length;
    final ChartData data = ChartData(valueColumns: columns, capacity: rows.length);
    data._reserve(back: rows.length);
    for (int i = 0; i < rows.length; i++) {
      assert(rows[i].length == columns, 'Every row needs a value for each of the $columns columns');
      final int row = data._start + i;
      data._columns[0][row] = start + i * step;
      for (int c = 0; c < columns; c++) {
        data._columns[c + 1][row] = rows[i][c];
      }
    }
    data._appended(rows.length);
    return data;
  }

  /// Creates a store from one list per value column, each with a value for
  /// every row. The x values start at [start] and are [step] apart.
  ///
  /// For a `HeatmapSeries` each list is one line of cells along x: the
  /// first list is the line at the first position on the y scale.
  factory ChartData.fromColumns(List<List<double>> columns, {double start = 0, double step = 1}) {
    assert(columns.isNotEmpty, 'A store has at least one value column');
    final int length = columns.first.length;
    return ChartData(valueColumns: columns.length, capacity: length)
      ..addRows(List<double>.generate(length, (int i) => start + i * step), columns);
  }

  /// Lays days out as a calendar: one row per week and one value column per
  /// day of the week, which a `HeatmapSeries` draws as a calendar heatmap.
  ///
  /// The x of a row is the middle of its week in UTC, in milliseconds since
  /// the Unix epoch. The rows are a week apart ([millisecondsPerWeek]), so a
  /// cell that wide covers its seven days exactly, and a
  /// `ChartScale.time(utc: true)` writes the months where they begin. Column
  /// 0 is [firstDayOfWeek], Monday by default. Only the calendar date of a
  /// key counts: its year, month and day, whatever its time of day or its
  /// time zone. [calendarDay] gives the day of a cell back.
  ///
  /// The calendar runs from [from] to [to], which default to the earliest
  /// and the latest day in [days]. A day in between that has no value gets
  /// [missing]: NaN by default, which leaves its cell out. The days of the
  /// first and the last week that are outside the calendar are always NaN.
  static ChartData calendar(
    Map<DateTime, double> days, {
    DateTime? from,
    DateTime? to,
    int firstDayOfWeek = DateTime.monday,
    double missing = double.nan,
  }) {
    assert(firstDayOfWeek >= DateTime.monday && firstDayOfWeek <= DateTime.sunday);
    const int perDay = Duration.millisecondsPerDay;
    // Midnight UTC is a whole number of days, so days can be counted.
    int number(DateTime day) =>
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ perDay;
    final Map<int, double> byDay = <int, double>{
      for (final MapEntry<DateTime, double> day in days.entries) number(day.key): day.value,
    };
    final ChartData data = ChartData(valueColumns: 7);
    if (byDay.isEmpty && (from == null || to == null)) return data;
    final int first = from != null ? number(from) : byDay.keys.reduce(math.min);
    final int last = to != null ? number(to) : byDay.keys.reduce(math.max);
    if (last < first) return data;
    final int weekday = DateTime.fromMillisecondsSinceEpoch(first * perDay, isUtc: true).weekday;
    final int start = first - (weekday - firstDayOfWeek) % 7;
    for (int week = start; week <= last; week += 7) {
      data.addRow(week * perDay + millisecondsPerWeek / 2, <double>[
        for (int day = week; day < week + 7; day++)
          day < first || day > last ? double.nan : byDay[day] ?? missing,
      ]);
    }
    return data;
  }

  /// The distance between two rows of a [calendar]: the `step` of the
  /// `HeatmapSeries` that draws it.
  static const double millisecondsPerWeek = 7.0 * Duration.millisecondsPerDay;

  /// The day a cell of a [calendar] stands for: [x] is the x of its row and
  /// [column] its value column. The result is in UTC.
  static DateTime calendarDay(double x, int column) => DateTime.fromMillisecondsSinceEpoch(
    (x - millisecondsPerWeek / 2).round(),
    isUtc: true,
  ).add(Duration(days: column));

  /// Creates a store from app objects. [more] maps additional value columns.
  static ChartData from<T>(
    Iterable<T> items, {
    required double Function(T item) x,
    required double Function(T item) y,
    List<double Function(T item)> more = const <Never>[],
  }) {
    final List<T> list = items.toList(growable: false);
    final ChartData data = ChartData(valueColumns: 1 + more.length, capacity: list.length);
    data._reserve(back: list.length);
    for (int i = 0; i < list.length; i++) {
      final int row = data._start + i;
      data._columns[0][row] = x(list[i]);
      data._columns[1][row] = y(list[i]);
      for (int c = 0; c < more.length; c++) {
        data._columns[c + 2][row] = more[c](list[i]);
      }
    }
    data._appended(list.length);
    return data;
  }

  /// Stacks [layers], which must share their x values, on top of each other.
  ///
  /// Returns one store per layer. Column 0 is the top of the layer and
  /// column 1 its bottom, ready for a bar series or a line series with
  /// `baseColumn: 1`. A missing value (NaN) counts as 0. The
  /// result is a copy: it does not follow later changes to [layers].
  ///
  /// Negative values are added to the same running total as positive ones.
  /// With [diverging] they stack downwards from zero instead, each sign on
  /// its own total, which is what stacked bars with gains and losses need.
  ///
  /// With [percent], each row with a positive total runs from 0 to 100.
  /// For example, 30 and 20 give layers from 0 to 60 and from 60 to 100.
  /// A row of zeros stays at zero. Values must be non-negative and finite
  /// apart from gaps. [diverging] has no effect in this mode. Column 2
  /// holds the original value. [shareAt] gives both that value and its
  /// percentage, also available as `ChartHit.share` in a tooltip.
  ///
  /// ```dart
  /// final layers = ChartData.stacked([online, retail], percent: true);
  /// Chart(
  ///   y: const LinearScale(range: FixedRange(0, 100)),
  ///   children: [
  ///     for (final layer in layers) BarSeries(data: layer, baseColumn: 1),
  ///   ],
  /// )
  /// ```
  static List<ChartData> stacked(
    List<ChartData> layers, {
    bool diverging = false,
    bool percent = false,
  }) {
    if (percent) return _percentStack(layers);
    final List<ChartData> result = <ChartData>[];
    List<double>? above;
    List<double>? below;
    for (final ChartData layer in layers) {
      final int n = layer.length;
      final List<double> up = above ??= List<double>.filled(n, 0);
      final List<double> down = below ??= List<double>.filled(n, 0);
      assert(up.length == n, 'Stacked layers must have the same number of rows');
      final List<double> top = List<double>.filled(n, 0);
      final List<double> base = List<double>.filled(n, 0);
      for (int i = 0; i < n; i++) {
        final double v = layer.y(i);
        final double value = v.isNaN ? 0 : v;
        final List<double> total = diverging && value < 0 ? down : up;
        base[i] = total[i];
        top[i] = total[i] += value;
      }
      result.add(
        ChartData(valueColumns: 2, capacity: n)
          ..addRows(List<double>.generate(n, layer.x), <List<double>>[top, base]),
      );
    }
    return result;
  }

  /// The original value and the percentage of row [index] in a 100% stack.
  ///
  /// Only the top column of a layer made by `stacked(percent: true)` has
  /// a share. For other stores and columns this returns null.
  ChartShare? shareAt(int index, {int column = 0}) => null;

  final List<Float64List> _columns;
  final List<_MinMaxIndex?> _indexes;
  int _capacity;
  int _start = 0;
  int _length = 0;
  int _firstOrdinal = 0;
  int _revision = 0;
  bool _sorted = true;

  /// Number of rows.
  int get length => _length;

  /// Whether there are no rows.
  bool get isEmpty => _length == 0;

  /// Whether there is at least one row.
  bool get isNotEmpty => _length != 0;

  /// Number of value columns.
  int get valueColumns => _columns.length - 1;

  /// How many rows the arrays hold before they are reallocated. Only for
  /// tests of the storage policy.
  @visibleForTesting
  int get debugCapacity => _capacity;

  /// Increases with every mutation.
  int get revision => _revision;

  /// Whether x values are in ascending order.
  bool get isSorted => _sorted;

  /// A stable number for the first row: prepending rows lowers it, so
  /// `firstOrdinal + index` identifies a row across prepends.
  int get firstOrdinal => _firstOrdinal;

  /// The x value of row [index].
  double x(int index) => _columns[0][_start + index];

  /// The first value of row [index].
  double y(int index) => _columns[1][_start + index];

  /// The value in [column] of row [index].
  double value(int index, [int column = 0]) => _columns[column + 1][_start + index];

  // ------------------------------------------------------------ mutation

  void _reserve({int front = 0, int back = 0}) {
    final bool needFront = front > _start;
    final bool needBack = _start + _length + back > _capacity;
    if (!needFront && !needBack) return;
    // Rows evicted by removeFirst sit before _start. Keep at most half the
    // length of room there, so a sliding window does not carry them along.
    final int head = needFront ? math.max(front, _length ~/ 2) : math.min(_start, _length ~/ 2);
    final int tail = needBack ? math.max(back, _length ~/ 2 + 16) : _capacity - _start - _length;
    final int capacity = head + _length + tail;
    for (int c = 0; c < _columns.length; c++) {
      final Float64List next = Float64List(capacity);
      next.setRange(head, head + _length, _columns[c], _start);
      _columns[c] = next;
    }
    _start = head;
    _capacity = capacity;
  }

  void _appended(int count) {
    final Float64List xs = _columns[0];
    int from = _start + _length;
    if (_sorted) {
      double previous = _length > 0 ? xs[from - 1] : double.negativeInfinity;
      for (int i = from; i < from + count; i++) {
        if (xs[i] < previous) {
          _sorted = false;
          break;
        }
        previous = xs[i];
      }
    }
    for (int c = 0; c < _indexes.length; c++) {
      final _MinMaxIndex? index = _indexes[c];
      if (index == null) continue;
      final Float64List column = _columns[c + 1];
      for (int i = from; i < from + count; i++) {
        index.append(column[i]);
      }
    }
    from += count;
    _length += count;
  }

  // Rows before this index are unchanged since the preceding revision.
  // Null means rows were inserted or removed at the front. A column
  // identifies a single edit by setValue.
  int? _changedFrom;
  int? _editedColumn;

  void _changed({bool invalidateIndexes = false, int? from = 0, int? column}) {
    if (invalidateIndexes) {
      for (int c = 0; c < _indexes.length; c++) {
        _indexes[c] = null;
      }
    }
    _changedFrom = from;
    _editedColumn = column;
    _revision++;
    notifyListeners();
  }

  /// Appends a row with one value.
  void add(double x, double y) {
    assert(valueColumns == 1, 'Use addRow for stores with several value columns');
    _reserve(back: 1);
    final int row = _start + _length;
    _columns[0][row] = x;
    _columns[1][row] = y;
    _appended(1);
    _changed(from: _length - 1);
  }

  /// Appends a row with one value per value column.
  void addRow(double x, List<double> values) {
    assert(values.length == valueColumns);
    _reserve(back: 1);
    final int row = _start + _length;
    _columns[0][row] = x;
    for (int c = 0; c < values.length; c++) {
      _columns[c + 1][row] = values[c];
    }
    _appended(1);
    _changed(from: _length - 1);
  }

  /// Appends rows from parallel lists.
  void addAll(List<double> xs, List<double> ys) => addRows(xs, <List<double>>[ys]);

  /// Appends rows from an x list and one list per value column.
  void addRows(List<double> xs, List<List<double>> values) {
    assert(values.length == valueColumns);
    final int count = xs.length;
    if (count == 0) return;
    _reserve(back: count);
    final int row = _start + _length;
    _columns[0].setRange(row, row + count, xs);
    for (int c = 0; c < values.length; c++) {
      assert(values[c].length == count);
      _columns[c + 1].setRange(row, row + count, values[c]);
    }
    _appended(count);
    _changed(from: _length - count);
  }

  /// Inserts rows before the first row. The visible window of a chart does
  /// not move, because it is kept in data space.
  void prependAll(List<double> xs, List<double> ys) => prependRows(xs, <List<double>>[ys]);

  /// Inserts rows, given as an x list and one list per value column, before
  /// the first row.
  void prependRows(List<double> xs, List<List<double>> values) {
    assert(values.length == valueColumns);
    final int count = xs.length;
    if (count == 0) return;
    _reserve(front: count);
    final int row = _start - count;
    _columns[0].setRange(row, row + count, xs);
    for (int c = 0; c < values.length; c++) {
      assert(values[c].length == count);
      _columns[c + 1].setRange(row, row + count, values[c]);
    }
    if (_sorted) {
      final Float64List column = _columns[0];
      final int end = _length > 0 ? row + count : row + count - 1;
      for (int i = row; i < end; i++) {
        if (column[i + 1] < column[i]) {
          _sorted = false;
          break;
        }
      }
    }
    _start = row;
    _length += count;
    _firstOrdinal -= count;
    _changed(invalidateIndexes: true, from: null);
  }

  /// Removes the first [count] rows.
  void removeFirst(int count) {
    final int n = math.min(count, _length);
    if (n <= 0) return;
    _start += n;
    _length -= n;
    _firstOrdinal += n;
    if (_length == 0) _sorted = true;
    _changed(invalidateIndexes: true, from: null);
  }

  /// Removes the last [count] rows.
  void removeLast(int count) {
    final int n = math.min(count, _length);
    if (n <= 0) return;
    _length -= n;
    if (_length == 0) _sorted = true;
    _changed(invalidateIndexes: true, from: _length);
  }

  /// Changes one value in place — for example the still-forming last point.
  ///
  /// The min/max index of [column] is updated, not rebuilt, so this stays
  /// cheap on large stores.
  void setValue(int index, double value, {int column = 0}) {
    RangeError.checkValidIndex(index, this, 'index', _length);
    final Float64List values = _columns[column + 1];
    values[_start + index] = value;
    _indexes[column]?.update(values, _start, index);
    _changed(from: index, column: column);
  }

  /// Removes all rows.
  void clear() {
    if (_length == 0) return;
    _start = 0;
    _length = 0;
    _sorted = true;
    _changed(invalidateIndexes: true);
  }

  /// Replaces all rows.
  void replaceAll(List<double> xs, List<double> ys) => replaceRows(xs, <List<double>>[ys]);

  /// Replaces all rows, given an x list and one list per value column.
  void replaceRows(List<double> xs, List<List<double>> values) {
    assert(values.length == valueColumns);
    _start = 0;
    _length = 0;
    _sorted = true;
    for (int c = 0; c < _indexes.length; c++) {
      _indexes[c] = null;
    }
    final int count = xs.length;
    _reserve(back: count);
    _columns[0].setRange(_start, _start + count, xs);
    for (int c = 0; c < values.length; c++) {
      assert(values[c].length == count);
      _columns[c + 1].setRange(_start, _start + count, values[c]);
    }
    _appended(count);
    _changed();
  }

  // ------------------------------------------------------------- queries

  /// The index of the first row whose x is `>= x`. Requires sorted x.
  int lowerBound(double x) {
    final Float64List xs = _columns[0];
    int lo = 0;
    int hi = _length;
    while (lo < hi) {
      final int mid = (lo + hi) >> 1;
      if (xs[_start + mid] < x) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// The index of the first row whose x is `> x`. Requires sorted x.
  int upperBound(double x) {
    final Float64List xs = _columns[0];
    int lo = 0;
    int hi = _length;
    while (lo < hi) {
      final int mid = (lo + hi) >> 1;
      if (xs[_start + mid] <= x) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// The half-open row range `[start, end)` that can be seen in `[min, max]`,
  /// widened by [overscan] rows on each side so lines reach the plot edges.
  ///
  /// For unsorted data this is all rows.
  (int start, int end) indexRange(double min, double max, {int overscan = 1}) {
    if (!_sorted) return (0, _length);
    final int start = math.max(0, lowerBound(min) - overscan);
    final int end = math.min(_length, upperBound(max) + overscan);
    return (start, math.max(start, end));
  }

  /// The index of the row whose x is closest to [x], or -1 if empty.
  int nearestIndex(double x) {
    if (_length == 0) return -1;
    if (!_sorted) {
      int best = 0;
      double bestDistance = double.infinity;
      for (int i = 0; i < _length; i++) {
        final double d = (this.x(i) - x).abs();
        if (d < bestDistance) {
          bestDistance = d;
          best = i;
        }
      }
      return best;
    }
    final int i = lowerBound(x);
    if (i <= 0) return 0;
    if (i >= _length) return _length - 1;
    return (x - this.x(i - 1)) <= (this.x(i) - x) ? i - 1 : i;
  }

  /// The extent of the x column, or null if empty.
  ChartRange? get xExtent {
    if (_length == 0) return null;
    if (_sorted) return ChartRange(x(0), x(_length - 1));
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    for (int i = 0; i < _length; i++) {
      final double v = x(i);
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    return lo <= hi ? ChartRange(lo, hi) : null;
  }

  /// The extent of the x values that lie inside [window], or null when there
  /// are none.
  ChartRange? xExtentWithin(ChartRange window) {
    if (_length == 0) return null;
    if (_sorted) {
      final int first = lowerBound(window.min);
      final int last = upperBound(window.max) - 1;
      return last >= first ? ChartRange(x(first), x(last)) : null;
    }
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    for (int i = 0; i < _length; i++) {
      final double v = x(i);
      if (v < window.min || v > window.max) continue;
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    return lo <= hi ? ChartRange(lo, hi) : null;
  }

  /// The smallest and largest value of [column] in rows `[start, end)`, or
  /// null when there is no finite value there.
  ///
  /// Large stores answer this from a min/max index instead of scanning rows.
  /// With [within], only values inside that range count, and the rows are
  /// scanned: this is what a scale that cannot show every value, such as a
  /// logarithmic one, asks for.
  ChartRange? valueExtent({int column = 0, int start = 0, int? end, ChartRange? within}) {
    if (within != null) {
      final int s = math.max(0, start);
      final int e = math.min(_length, end ?? _length);
      final Float64List values = _columns[column + 1];
      double lo = double.infinity;
      double hi = double.negativeInfinity;
      for (int i = _start + s; i < _start + e; i++) {
        final double v = values[i];
        // False for NaN as well.
        if (!(v >= within.min && v <= within.max) || !v.isFinite) continue;
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
      return lo <= hi ? ChartRange(lo, hi) : null;
    }
    final (double lo, double hi) = minMax(start, end ?? _length, column: column);
    return lo <= hi ? ChartRange(lo, hi) : null;
  }

  /// Like [valueExtent] but returns `(infinity, -infinity)` when empty.
  (double min, double max) minMax(int start, int end, {int column = 0}) {
    final int s = math.max(0, start);
    final int e = math.min(_length, end);
    if (e <= s) return (double.infinity, double.negativeInfinity);
    final Float64List values = _columns[column + 1];
    _MinMaxIndex? index = _indexes[column];
    if (index == null && e - s >= _MinMaxIndex.threshold) {
      index = _indexes[column] = _MinMaxIndex.build(values, _start, _length);
    }
    // An index that is there anyway also pays off for a few blocks, such as
    // the rows of one pixel column of a long line.
    if (index != null && e - s >= 2 * _MinMaxIndex._b0) {
      return index.query(values, _start, s, e);
    }
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    for (int i = _start + s; i < _start + e; i++) {
      final double v = values[i];
      if (v < lo && v != double.negativeInfinity) lo = v;
      if (v > hi && v != double.infinity) hi = v;
    }
    return (lo, hi);
  }

  /// The row indices of the smallest and largest value of [column] in rows
  /// `[start, end)`, or `(-1, -1)` when there is no finite value there.
  (int minIndex, int maxIndex) argMinMax(int start, int end, {int column = 0}) {
    final int s = math.max(0, start);
    final int e = math.min(_length, end);
    if (e <= s) return (-1, -1);
    final Float64List values = _columns[column + 1];
    if (e - s >= _MinMaxIndex.threshold) {
      final _MinMaxIndex index = _indexes[column] ??= _MinMaxIndex.build(values, _start, _length);
      return index.argQuery(values, _start, s, e);
    }
    return _scanArg(values, _start, s, e);
  }

  static (int, int) _scanArg(Float64List values, int base, int s, int e) {
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    int minIndex = -1;
    int maxIndex = -1;
    for (int i = s; i < e; i++) {
      final double v = values[base + i];
      if (v < lo && v != double.negativeInfinity) {
        lo = v;
        minIndex = i;
      }
      if (v > hi && v != double.infinity) {
        hi = v;
        maxIndex = i;
      }
    }
    return (minIndex, maxIndex);
  }

  /// The value of [column] at [x], linearly interpolated between the
  /// neighbouring rows. Null outside the data or next to a gap. Requires
  /// sorted x.
  double? interpolate(double x, {int column = 0}) {
    if (_length == 0 || !_sorted) return null;
    final int hi = lowerBound(x);
    if (hi >= _length) return null;
    final double x1 = this.x(hi);
    final double y1 = value(hi, column);
    if (x1 == x) return y1.isNaN ? null : y1;
    if (hi == 0) return null;
    final double x0 = this.x(hi - 1);
    final double y0 = value(hi - 1, column);
    if (y0.isNaN || y1.isNaN || x1 == x0) return null;
    return y0 + (y1 - y0) * (x - x0) / (x1 - x0);
  }
}

// A two-level block index over one value column: level 0 holds the min/max of
// every 64 rows, level 1 of every 64 level-0 blocks. NaN and infinite values
// are ignored.
class _MinMaxIndex {
  _MinMaxIndex._(int blocks0)
    : _min0 = Float64List(blocks0),
      _max0 = Float64List(blocks0),
      _min1 = Float64List(blocks0 ~/ _b1 + 1),
      _max1 = Float64List(blocks0 ~/ _b1 + 1);

  factory _MinMaxIndex.build(Float64List column, int start, int length) {
    final _MinMaxIndex index = _MinMaxIndex._(length ~/ _b0 + 2);
    for (int i = start; i < start + length; i++) {
      index.append(column[i]);
    }
    return index;
  }

  static const int _b0 = 32;
  static const int _b1 = 32;

  /// Ranges shorter than this are not worth building an index for.
  static const int threshold = 2048;

  Float64List _min0;
  Float64List _max0;
  Float64List _min1;
  Float64List _max1;
  int _rows = 0;

  void append(double v) {
    final int block = _rows ~/ _b0;
    if (block >= _min0.length) {
      final int size = _min0.length * 2;
      _min0 = Float64List(size)..setRange(0, _min0.length, _min0);
      _max0 = Float64List(size)..setRange(0, _max0.length, _max0);
    }
    final int big = block ~/ _b1;
    if (big >= _min1.length) {
      final int size = _min1.length * 2;
      _min1 = Float64List(size)..setRange(0, _min1.length, _min1);
      _max1 = Float64List(size)..setRange(0, _max1.length, _max1);
    }
    if (_rows % _b0 == 0) {
      _min0[block] = double.infinity;
      _max0[block] = double.negativeInfinity;
      if (block % _b1 == 0) {
        _min1[big] = double.infinity;
        _max1[big] = double.negativeInfinity;
      }
    }
    if (v.isFinite) {
      if (v < _min0[block]) _min0[block] = v;
      if (v > _max0[block]) _max0[block] = v;
      if (v < _min1[big]) _min1[big] = v;
      if (v > _max1[big]) _max1[big] = v;
    }
    _rows++;
  }

  /// Recomputes the blocks holding [row] after its value changed.
  void update(Float64List column, int base, int row) {
    assert(row < _rows);
    final int block = row ~/ _b0;
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    final int end = math.min(_rows, (block + 1) * _b0);
    for (int i = block * _b0; i < end; i++) {
      final double v = column[base + i];
      if (!v.isFinite) continue;
      if (v < lo) lo = v;
      if (v > hi) hi = v;
    }
    _min0[block] = lo;
    _max0[block] = hi;
    final int big = block ~/ _b1;
    final int blocks = (_rows + _b0 - 1) ~/ _b0;
    lo = double.infinity;
    hi = double.negativeInfinity;
    for (int b = big * _b1; b < math.min(blocks, (big + 1) * _b1); b++) {
      if (_min0[b] < lo) lo = _min0[b];
      if (_max0[b] > hi) hi = _max0[b];
    }
    _min1[big] = lo;
    _max1[big] = hi;
  }

  // Like [query], but returns the row indices of the extremes. Finds the
  // block holding each extreme, then scans only that block.
  (int, int) argQuery(Float64List column, int base, int start, int end) {
    final (double lo, double hi) = query(column, base, start, end);
    if (lo > hi) return (-1, -1);
    int find(double target, Float64List level0, Float64List level1) {
      int i = start;
      final int headEnd = math.min(end, ((start + _b0 - 1) ~/ _b0) * _b0);
      for (; i < headEnd; i++) {
        if (column[base + i] == target) return i;
      }
      if (i < end) {
        int block = i ~/ _b0;
        final int endBlock = end ~/ _b0;
        int scanBlock(int b) {
          for (int r = b * _b0; r < (b + 1) * _b0; r++) {
            if (column[base + r] == target) return r;
          }
          return -1;
        }

        if (block < endBlock) {
          final int bigHeadEnd = math.min(endBlock, ((block + _b1 - 1) ~/ _b1) * _b1);
          for (; block < bigHeadEnd; block++) {
            if (level0[block] == target) return scanBlock(block);
          }
          final int endBig = endBlock ~/ _b1;
          int big = block ~/ _b1;
          for (; big < endBig; big++) {
            if (level1[big] == target) {
              for (int b = big * _b1; b < (big + 1) * _b1; b++) {
                if (level0[b] == target) return scanBlock(b);
              }
            }
          }
          if (big * _b1 > block) block = big * _b1;
          for (; block < endBlock; block++) {
            if (level0[block] == target) return scanBlock(block);
          }
          i = endBlock * _b0;
        }
        for (; i < end; i++) {
          if (column[base + i] == target) return i;
        }
      }
      return -1;
    }

    return (find(lo, _min0, _min1), find(hi, _max0, _max1));
  }

  (double, double) query(Float64List column, int base, int start, int end) {
    assert(end <= _rows);
    double lo = double.infinity;
    double hi = double.negativeInfinity;
    int i = start;
    final int headEnd = math.min(end, ((start + _b0 - 1) ~/ _b0) * _b0);
    for (; i < headEnd; i++) {
      final double v = column[base + i];
      if (v < lo && v != double.negativeInfinity) lo = v;
      if (v > hi && v != double.infinity) hi = v;
    }
    if (i < end) {
      int block = i ~/ _b0;
      final int endBlock = end ~/ _b0;
      if (block < endBlock) {
        final int bigHeadEnd = math.min(endBlock, ((block + _b1 - 1) ~/ _b1) * _b1);
        for (; block < bigHeadEnd; block++) {
          if (_min0[block] < lo) lo = _min0[block];
          if (_max0[block] > hi) hi = _max0[block];
        }
        final int endBig = endBlock ~/ _b1;
        int big = block ~/ _b1;
        for (; big < endBig; big++) {
          if (_min1[big] < lo) lo = _min1[big];
          if (_max1[big] > hi) hi = _max1[big];
        }
        if (big * _b1 > block) block = big * _b1;
        for (; block < endBlock; block++) {
          if (_min0[block] < lo) lo = _min0[block];
          if (_max0[block] > hi) hi = _max0[block];
        }
        i = endBlock * _b0;
      }
      for (; i < end; i++) {
        final double v = column[base + i];
        if (v < lo && v != double.negativeInfinity) lo = v;
        if (v > hi && v != double.infinity) hi = v;
      }
    }
    return (lo, hi);
  }
}

// Derived stores are changed only by their source listeners.
mixin _ReadOnlyData on ChartData {
  Never _readOnly() => throw UnsupportedError('Change the source data instead.');

  @override
  void add(double x, double y) => _readOnly();
  @override
  void addRow(double x, List<double> values) => _readOnly();
  @override
  void addRows(List<double> xs, List<List<double>> values) => _readOnly();
  @override
  void prependRows(List<double> xs, List<List<double>> values) => _readOnly();
  @override
  void removeFirst(int count) => _readOnly();
  @override
  void removeLast(int count) => _readOnly();
  @override
  void setValue(int index, double value, {int column = 0}) => _readOnly();
  @override
  void clear() => _readOnly();
  @override
  void replaceRows(List<double> xs, List<List<double>> values) => _readOnly();
}
