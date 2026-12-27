part of 'chart_data.dart';

// Keep ordinary ChartData columns and indexes so a pan, a hit or a range
// query costs exactly what it does on a line of the original samples.
class _MovingAverage extends ChartData {
  _MovingAverage(this._source, this._window, List<int> columns)
    : _means = <_Mean>[for (final int column in columns) _Mean(column, _window)],
      super(valueColumns: columns.length, capacity: _source.length) {
    _sync();
    _source.addListener(_sync);
  }

  final ChartData _source;
  final int _window;
  final List<_Mean> _means;
  int? _seen;

  @override
  void dispose() {
    _source.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    // A listener registered before us may itself change the source. When
    // several revisions arrived together, read all rows afresh.
    final bool incremental = _seen == _source.revision - 1;
    _seen = _source.revision;
    final int? column = incremental ? _source._editedColumn : null;
    if (column != null && !_means.any((_Mean mean) => mean.column == column)) return;

    final int n = _source.length;
    final int? start = incremental ? _source._changedFrom : 0;
    final int from = start ?? 0;
    int end = n;
    if (start == null) {
      // Only the first window at the join can reach the new or lost rows.
      final int shift = _source.firstOrdinal - _firstOrdinal;
      if (shift < 0) _reserve(front: -shift);
      _start += shift;
      final int added = math.max(0, -shift);
      end = added + math.min(n - added, _window - 1);
    } else {
      if (n > _length) _reserve(back: n - _length);
      if (column != null) end = from + math.min(_window, n - from);
    }

    final bool append = start == _length && n > _length;
    if (column == null) {
      for (int i = from; i < end; i++) {
        _columns[0][_start + i] = _source.x(i);
      }
    }
    for (int c = 0; c < _means.length; c++) {
      final _Mean mean = _means[c];
      if (column != null && mean.column != column) continue;
      final Float64List values = _columns[c + 1];
      mean.write(_source, values, _start, from, end);
      final _MinMaxIndex? index = _indexes[c];
      if (index != null && column != null) {
        // Each update covers a whole block, even for an edit in its middle.
        for (int i = from - from % _MinMaxIndex._b0; i < end; i += _MinMaxIndex._b0) {
          index.update(values, _start, i);
        }
      }
    }
    if (append) _appended(n - _length);
    _length = n;
    _firstOrdinal = _source.firstOrdinal;
    _sorted = _source.isSorted;
    _changed(from: from, invalidateIndexes: !append && column == null);
  }

  Never _readOnly() => throw UnsupportedError('Change the source of a moving average instead.');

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

class _Mean {
  _Mean(this.column, this.window) : _limit = double.maxFinite / window;

  final int column;
  final int window;
  final double _limit;

  // The preceding window - 1 values, ready to accept the last row again.
  // A trade that changes the close and a new candle both take constant work.
  int _next = 0;
  int _count = 0;
  double _sum = 0;
  double _error = 0;
  double _scale = 1;

  void _reset() {
    _count = 0;
    _sum = _error = 0;
    _scale = 1;
  }

  // Compensated summation keeps small readings when a large one rolls out.
  void _add(double value) {
    final double sum = _sum + value;
    _error += _sum.abs() >= value.abs() ? (_sum - sum) + value : (value - sum) + _sum;
    _sum = sum;
  }

  void write(ChartData source, Float64List output, int base, int from, int end) {
    if (from == end) {
      // Truncating the tail leaves no new row to cache a sum for.
      _reset();
      _next = 0;
      return;
    }
    if (from == 0 || _next > from || _next < from - 1) {
      _reset();
      _next = math.max(0, from - (window - 1));
    }
    for (int i = _next; i < end; i++) {
      final double sample = source.value(i, column);
      // The mean of finite samples is finite even if their sum overflows.
      // Scale by a power of two only when the window could overflow.
      if (_scale == 1 && sample.abs() >= _limit && sample.isFinite && window > 1) {
        _scale = math.pow(2.0, (window - 1).bitLength).toDouble();
        _sum /= _scale;
        _error /= _scale;
      }
      final double value = sample / _scale;
      if (i >= from) {
        output[base + i] = value.isFinite && _count == window - 1
            ? ((_sum + value) + _error) / window * _scale
            : double.nan;
      }
      if (i == end - 1) {
        _next = i;
        return;
      }
      if (!value.isFinite || window == 1) {
        _reset();
      } else {
        _add(value);
        if (++_count == window) {
          _add(-source.value(i - window + 1, column) / _scale);
          _count--;
        }
      }
    }
  }
}
