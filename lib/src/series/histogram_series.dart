import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// A frequency histogram of the finite observations in a value column.
///
/// ```dart
/// Chart(
///   children: [
///     HistogramSeries(data: responseTimes, binWidth: 25, label: 'Requests'),
///     const ChartCrosshair(),
///     const ChartTooltip(),
///   ],
/// )
/// ```
///
/// Each bar spans its interval on a linear x scale. The height is the count.
/// A sample on a shared edge goes into the bin on its right. The final bin
/// includes the maximum. Use [ChartData.histogram] for the counts alone.
class HistogramSeries extends StatefulWidget {
  /// Draws equal-width bins, automatically chosen when both [bins] and
  /// [binWidth] are omitted.
  const HistogramSeries({
    super.key,
    required this.data,
    this.column = 0,
    this.bins,
    this.binWidth,
    this.id,
    this.label,
    this.color,
    this.colorOf,
    this.visible = true,
    this.xScale = kChartX,
    this.yScale = kChartY,
  }) : assert(bins == null || binWidth == null),
       assert(bins == null || (bins > 0 && bins <= HistogramData.maxBins)),
       assert(binWidth == null || (binWidth > 0 && binWidth < double.infinity));

  /// The original samples. Changes to this store update the histogram.
  final ChartData data;

  /// Source value column. The x column is ignored.
  final int column;

  /// Number of intervals between the smallest and largest observations.
  /// A constant sample always gets one bin.
  final int? bins;

  /// Width in data units, with edges at multiples of this number.
  /// See [HistogramData.maxBins] for the limit on the number of bins.
  final double? binWidth;

  /// Identifier used by the chart controller and other layers.
  final Object? id;

  /// Name in the legend and tooltip.
  final String? label;

  /// Fill colour. Defaults to the chart palette.
  final Color? color;

  /// Chooses a colour by bin index, midpoint and count.
  final ChartBarColor? colorOf;

  /// Whether this series is drawn.
  final bool visible;

  /// Scale for the intervals.
  final Object xScale;

  /// Scale for the frequencies.
  final Object yScale;

  @override
  State<HistogramSeries> createState() => _HistogramSeriesState();
}

class _HistogramSeriesState extends State<HistogramSeries> {
  late HistogramData _counts;

  HistogramData _listen() => ChartData.histogram(
    widget.data,
    column: widget.column,
    bins: widget.bins,
    binWidth: widget.binWidth,
  );

  @override
  void initState() {
    super.initState();
    _counts = _listen();
  }

  @override
  void didUpdateWidget(HistogramSeries oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.data, oldWidget.data) ||
        widget.column != oldWidget.column ||
        widget.bins != oldWidget.bins ||
        widget.binWidth != oldWidget.binWidth) {
      _counts.dispose();
      _counts = _listen();
    }
  }

  @override
  void dispose() {
    _counts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BarSeries(
    id: widget.id,
    label: widget.label,
    data: _counts,
    color: widget.color,
    colorOf: widget.colorOf,
    widthFactor: 1,
    xScale: widget.xScale,
    yScale: widget.yScale,
    visible: widget.visible,
  );
}
