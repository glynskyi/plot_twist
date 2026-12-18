import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../../plot_twist.dart';

/// Makes a polar chart a dial: reports the value of the angle scale under a
/// drag or a tap.
///
/// ```dart
/// PolarChart(
///   angle: const LinearScale(range: FixedRange(0, 100)),
///   startAngle: 0.75 * math.pi,
///   sweepAngle: 1.5 * math.pi,
///   children: [
///     ChartNeedle(value: volume),
///     ChartPolarDrag(value: volume, onChanged: (double v) => setState(() => volume = v)),
///   ],
/// )
/// ```
///
/// It draws nothing: what shows the value is up to the chart, such as a
/// `ChartNeedle`, a `RadialBarSeries` or a widget in a `ChartPolarPositioned`.
/// The value is the one at the angle of the pointer, wherever on the plot the
/// pointer is. In the part of the circle a gauge leaves empty it is the
/// nearer end of the scale, and a drag stops at an end: it does not jump
/// from one end of the scale to the other.
///
/// Its drag competes in the gesture arena like any other, so a list that
/// scrolls up and down still scrolls when the drag starts that way.
class ChartPolarDrag extends StatefulWidget {
  /// Creates a drag behavior for a dial.
  const ChartPolarDrag({
    super.key,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.value,
    this.step,
    this.tap = true,
    this.semanticLabel,
  }) : assert(step == null || step > 0, 'A step is more than zero');

  /// Called with the value under the pointer whenever it changes during a
  /// drag, and once for a tap.
  final ValueChanged<double> onChanged;

  /// Called when a drag starts, or a tap is made, with the value there.
  final ValueChanged<double>? onChangeStart;

  /// Called when a drag ends, or after a tap, with the last value.
  final ValueChanged<double>? onChangeEnd;

  /// The value the dial shows. With it, the dial is a slider for assistive
  /// technologies: they read the value and can raise and lower it by [step],
  /// or by a tenth of the scale without one.
  final double? value;

  /// The values the dial stops at, counted from the low end of the scale:
  /// with 5 it reports 0, 5, 10 and so on. Null reports every value.
  final double? step;

  /// Whether a tap sets the value as well.
  final bool tap;

  /// What assistive technologies call the dial.
  final String? semanticLabel;

  @override
  State<ChartPolarDrag> createState() => _ChartPolarDragState();
}

class _ChartPolarDragState extends State<ChartPolarDrag> {
  late ChartController _controller;
  late ChartPolar _polar;

  // How far around the sweep the drag is, and the value last reported.
  double? _fraction;
  double? _reported;

  // Where the pointer of the drag went down, and whether the drag has
  // reported its start.
  Offset? _down;
  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = ChartScope.of(context).controller;
    _polar = ChartPolarScope.of(context);
  }

  // The low and the high end of the angle scale, or null before the chart
  // is laid out.
  (double, double)? get _ends {
    final ChartScaleView? scale = _controller.view?.scales[_polar.angleScale];
    if (scale == null) return null;
    return (math.min(scale.min, scale.max), math.max(scale.min, scale.max));
  }

  double _snap(double value, (double, double) ends) {
    final double? step = widget.step;
    final double snapped = step == null
        ? value
        : ends.$1 + ((value - ends.$1) / step).roundToDouble() * step;
    return snapped.clamp(ends.$1, ends.$2).toDouble();
  }

  // The value at a position local to the chart, or null where there is none.
  double? _valueAt(Offset chartLocal) {
    final ChartView? view = _controller.view;
    final (double, double)? ends = _ends;
    if (view == null || ends == null) return null;
    final ChartPolarView circle = _polar.resolve(view);
    if (!(circle.radius > 0)) return null;
    double fraction = circle.fractionAt(view.chartToPlot(chartLocal));
    // More than half the sweep in one move is a pointer that crossed from
    // one end to the other: the drag stays at the end it was at.
    final double? before = _fraction;
    if (before != null && (fraction - before).abs() > 0.5) fraction = before > 0.5 ? 1 : 0;
    _fraction = fraction;
    final double value = circle.angleValue(fraction);
    return value.isFinite ? _snap(value, ends) : null;
  }

  void _report(double value) {
    if (value == _reported) return;
    _reported = value;
    widget.onChanged(value);
  }

  void _begin(Offset chartLocal) {
    _fraction = null;
    _reported = null;
    final double? value = _valueAt(chartLocal);
    if (value == null) return;
    _begun = true;
    widget.onChangeStart?.call(value);
    _report(value);
  }

  void _move(Offset chartLocal) {
    final double? value = _valueAt(chartLocal);
    if (value != null) _report(value);
  }

  void _end() {
    final double? value = _reported;
    _fraction = null;
    _reported = null;
    _begun = false;
    if (value != null) widget.onChangeEnd?.call(value);
  }

  void _handleDown(DragDownDetails details) => _down = details.localPosition;

  // A drag that is alone in the gesture arena is accepted with the press,
  // before the pointer has moved. That is not a drag yet: it begins with
  // the first move, so a press alone changes nothing.
  void _handleStart(DragStartDetails details) {
    _begun = false;
    if (details.localPosition != _down) _begin(details.localPosition);
  }

  void _handleUpdate(DragUpdateDetails details) =>
      _begun ? _move(details.localPosition) : _begin(details.localPosition);

  void _handleEnd(DragEndDetails details) => _end();

  // Moves the value by one step, up or down, for assistive technologies.
  void _nudge(double direction) {
    final (double, double)? ends = _ends;
    final double? value = widget.value;
    if (ends == null || value == null) return;
    final double next = _snap(value + direction * _nudgeStep(ends), ends);
    if (next == value) return;
    widget.onChangeStart?.call(value);
    widget.onChanged(next);
    widget.onChangeEnd?.call(next);
  }

  double _nudgeStep((double, double) ends) => widget.step ?? (ends.$2 - ends.$1) / 10;

  String _read(double value) => ChartLocale.of(context).formatNumber(value);

  @override
  Widget build(BuildContext context) {
    final double? value = widget.value;
    return ChartGestureDetector(
      gestures: <Type, GestureRecognizerFactory>{
        PanGestureRecognizer: GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
          () => PanGestureRecognizer(debugOwner: this),
          (PanGestureRecognizer recognizer) {
            recognizer
              ..onDown = _handleDown
              ..onStart = _handleStart
              ..onUpdate = _handleUpdate
              ..onEnd = _handleEnd
              ..onCancel = _end;
          },
        ),
        if (widget.tap)
          TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
            () => TapGestureRecognizer(debugOwner: this),
            (TapGestureRecognizer recognizer) => recognizer.onTapUp = (TapUpDetails d) {
              _begin(d.localPosition);
              _end();
            },
          ),
      },
      // Built with the view, which says where the scale ends.
      child: value == null
          ? null
          : ChartLayoutBuilder<ChartRange?>(
              selector: (ChartView view) => view.scales[_polar.angleScale]?.range,
              builder: (BuildContext context, ChartRange? range) {
                final (double, double)? ends = range == null ? null : (range.min, range.max);
                return Semantics(
                  slider: true,
                  label: widget.semanticLabel,
                  value: _read(value),
                  increasedValue: ends == null
                      ? null
                      : _read(_snap(value + _nudgeStep(ends), ends)),
                  decreasedValue: ends == null
                      ? null
                      : _read(_snap(value - _nudgeStep(ends), ends)),
                  onIncrease: () => _nudge(1),
                  onDecrease: () => _nudge(-1),
                  child: const SizedBox.expand(),
                );
              },
            ),
    );
  }
}
