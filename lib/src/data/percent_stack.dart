part of 'chart_data.dart';

// Keep the raw value with the two edges. Editing or disposing an input after
// stacking must not change the count shown next to a percentage.
class _PercentLayer extends ChartData {
  _PercentLayer(int length) : super(valueColumns: 3, capacity: length);

  @override
  ChartShare? shareAt(int index, {int column = 0}) {
    if (column != 0) return null;
    final double size = y(index) - value(index, 1);
    // Keep an integral share integral after subtracting two rounded edges.
    final double whole = size.roundToDouble();
    return (
      value: value(index, 2),
      percent: whole != 0 && (size - whole).abs() <= 1e-12 ? whole : size,
    );
  }
}

List<ChartData> _percentStack(List<ChartData> layers) {
  if (layers.isEmpty) return <ChartData>[];
  final ChartData first = layers.first;
  final int length = first.length;
  final List<ChartData> result = <ChartData>[];
  for (final (int k, ChartData layer) in layers.indexed) {
    if (layer.length != length) {
      throw ArgumentError('layers[$k] needs $length rows to match layers[0]');
    }
    final ChartData output = _PercentLayer(length);
    for (int i = 0; i < length; i++) {
      final double x = layer.x(i);
      if (x != first.x(i)) {
        throw ArgumentError('layers[$k] has a different x at row $i from layers[0]');
      }
      final double v = layer.y(i);
      if (v < 0 || v == double.infinity) {
        throw ArgumentError.value(
          v,
          'layers[$k] at row $i',
          'Expected a non-negative finite value or NaN',
        );
      }
      output._columns[0][i] = x;
      output._columns[3][i] = v.isNaN ? 0 : v;
    }
    result.add(output);
  }

  for (int i = 0; i < length; i++) {
    double total = 0;
    for (final ChartData layer in result) {
      total += layer._columns[3][i];
    }
    if (total == 0) continue;
    // Scale before adding only if the total overflowed.
    final double divisor = total.isInfinite ? double.maxFinite : 1;
    if (total.isInfinite) {
      total = 0;
      for (final ChartData layer in result) {
        total += layer._columns[3][i] / divisor;
      }
    }
    // Use the same sum for both passes. The top of the last nonzero layer
    // is exactly 100 and adjacent layers share exactly the same boundary.
    double sum = 0;
    double edge = 0;
    for (final ChartData layer in result) {
      layer._columns[2][i] = edge;
      sum += layer._columns[3][i] / divisor;
      edge = sum / total * 100;
      layer._columns[1][i] = edge;
    }
  }
  for (final ChartData layer in result) {
    layer._appended(length);
  }
  return result;
}
