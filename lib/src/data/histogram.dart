part of 'chart_data.dart';

/// One histogram interval. It includes `lower` and excludes `upper`, except
/// for the final bin, which includes both ends.
typedef ChartBin = ({double lower, double upper, int count, bool includesUpper});

/// Formats a histogram interval for tooltips.
extension ChartBinFormat on ChartBin {
  /// Writes the interval using [locale] for both edges. Use [decorate] for
  /// units. A square bracket includes an end and a parenthesis excludes it.
  String interval({ChartLocaleData? locale, String Function(String)? decorate}) {
    final ChartLocaleData format = locale ?? const ChartLocaleData();
    String a = format.formatNumber(lower);
    String b = format.formatNumber(upper);
    // At a large offset, the usual precision may give both ends the same name.
    if (a == b && upper > lower) {
      final int digits = ChartLocaleData.decimalsFor(0, step: upper - lower);
      a = format.formatNumber(lower, decimals: digits);
      b = format.formatNumber(upper, decimals: digits);
      if (a == b) {
        a = lower.toString();
        b = upper.toString();
      }
    }
    return '[${decorate?.call(a) ?? a}, ${decorate?.call(b) ?? b}${includesUpper ? ']' : ')'}';
  }
}

/// Live, read-only frequency counts created by [ChartData.histogram].
final class HistogramData extends ChartData with _ReadOnlyData {
  HistogramData._(this._source, this._column, this._bins, this._width) : super(capacity: 0) {
    _sync();
    _source.addListener(_sync);
  }

  /// Upper bound on storage even for a tiny bin width and distant outliers.
  /// If necessary, a requested width grows by a whole multiple to fit.
  static const int maxBins = 10000;
  final ChartData _source;
  final int _column;
  final int? _bins;
  final double? _width;
  int _seen = -1;
  int _rows = 0;
  int _samples = 0;
  double _min = double.infinity;
  double _max = double.negativeInfinity;
  double _lower = 0;
  double _upper = 0;
  double _step = 1;

  /// Effective bin width in data units, or 1 for an empty histogram.
  double get binWidth => _step;

  /// Number of finite observations across all bins.
  int get sampleCount => _samples;

  double _at(double index) {
    if (index == 0) return _lower;
    if (index == length) return _upper;
    if (_width != null && length > 1) return ((_lower / _step).roundToDouble() + index) * _step;
    final double offset = index * _step;
    if (offset.isFinite) return _lower + offset;
    // The full span of finite values on opposite sides of zero can overflow.
    final double t = index / length;
    return _lower * (1 - t) + _upper * t;
  }

  /// Exact bounds and frequency of the bin at [index].
  ChartBin binAt(int index) {
    RangeError.checkValidIndex(index, this, 'index', length);
    final bool last = index == length - 1;
    return (
      lower: _at(index.toDouble()),
      upper: _at(index + 1.0),
      count: y(index).toInt(),
      includesUpper: last,
    );
  }

  // A decimal boundary such as 0.3 / 0.1 can land just below 3.
  static double _snap(double x) {
    final double whole = x.roundToDouble();
    return (x - whole).abs() <= math.min(1e-9, 2e-15 * x.abs()) ? whole : x;
  }

  // Use the very same rule for a pointer on a shared edge as for a sample.
  @override
  int nearestIndex(double x) {
    if (isEmpty) return -1;
    if (x <= _lower) return 0;
    if (x >= _upper) return length - 1;
    // For aligned intervals, take the floor before subtracting the first
    // bin number. Subtracting a negative lower edge first can round a tiny
    // negative sample up to the zero boundary.
    if (_width != null && length > 1) {
      final double i = _snap(x / _step).floorToDouble() - (_lower / _step).roundToDouble();
      return i.clamp(0, length - 1).toInt();
    }
    final double offset = x - _lower;
    final double position = offset.isFinite ? offset / _step : x / _step - _lower / _step;
    return _snap(position).clamp(0, length - 1).floor();
  }

  (double, double, double, int) _layout() {
    if (_samples == 0) return (0, 0, 1, 0);
    final double span = _max - _min;
    final double? width = _width;
    if (width != null) {
      // Bound the allocation before converting any ratio to an integer.
      double step = width;
      double start = _snap(_min / step).floorToDouble();
      double end = _snap(_max / step).ceilToDouble();
      if (end - start > maxBins || span / step > maxBins) {
        final double limit = _max / (maxBins - 1) - _min / (maxBins - 1);
        final double factor = (limit / width).ceilToDouble();
        step = factor.isFinite && (width * factor).isFinite ? width * factor : limit;
        start = _snap(_min / step).floorToDouble();
        end = _snap(_max / step).ceilToDouble();
      }
      final double lower = start * step;
      final double upper = math.max(start + 1, end) * step;
      if (lower.isFinite && upper.isFinite && upper > lower) {
        return (lower, upper, step, (end - start).clamp(1, maxBins).toInt());
      }
    }
    if (_max == _min) {
      // Keep isolated values visible even when adding 0.5 would round away.
      final double half = math.max(0.5, _min.abs() * 1e-12);
      final double lower = math.max(-double.maxFinite, _min - half);
      final double upper = math.min(double.maxFinite, _min + half);
      return (lower, upper, upper - lower, 1);
    }
    final int count = _bins ?? 1 + (_samples - 1).bitLength;
    final double step = span.isFinite ? span / count : _max / count - _min / count;
    if (step <= 0 || _min + step == _min || _max - step == _max) {
      return (_min, _max, span, 1);
    }
    return (_min, _max, step, count);
  }

  void _sync() {
    final bool incremental = _source.revision == _seen + 1;
    _seen = _source.revision;
    final int? edited = incremental ? _source._editedColumn : null;
    if (edited != null && edited != _column) return;
    final bool append = incremental && _source._changedFrom == _rows && _source.length > _rows;
    final int first = append ? _rows : 0;
    if (!append) {
      _min = double.infinity;
      _max = double.negativeInfinity;
      _samples = 0;
    }
    _rows = _source.length;
    for (int i = first; i < _rows; i++) {
      final double v = _source.value(i, _column);
      if (!v.isFinite) continue;
      _min = math.min(_min, v);
      _max = math.max(_max, v);
      _samples++;
    }
    final (double lower, double upper, double step, int count) = _layout();
    // An append inside the same intervals can keep all the previous counts.
    final bool keep =
        append && _lower == lower && _upper == upper && _step == step && _length == count;
    if (!keep) {
      _lower = lower;
      _upper = upper;
      _step = step;
      _length = 0;
      _reserve(back: count);
      _length = count;
      for (int i = 0; i < count; i++) {
        _columns[0][i] = _at(i + 0.5);
        _columns[1][i] = 0;
      }
    }
    for (int i = keep ? first : 0; i < _rows; i++) {
      final double v = _source.value(i, _column);
      if (v.isFinite) _columns[1][nearestIndex(v)]++;
    }
    _changed(invalidateIndexes: true);
  }

  @override
  void dispose() {
    _source.removeListener(_sync);
    super.dispose();
  }
}
