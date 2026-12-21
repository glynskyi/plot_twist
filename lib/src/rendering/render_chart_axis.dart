import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../core/chart_controller.dart';
import '../core/chart_view.dart';
import '../core/ticks.dart';
import '../interaction/pointer_hub.dart';
import 'render_chart_layout.dart';
import 'view_channel.dart';

/// Keeps the axes of several charts equally thick, so their plots line up.
///
/// Give the same group to the axes on the same side of each chart with
/// `ChartAxisExtent.shared`. Every axis is then as thick as the thickest one
/// needs to be.
class ChartGutterGroup extends ChangeNotifier {
  /// Creates an empty group for axes aligned with [ChartAxisExtent.shared].
  ChartGutterGroup();

  final Map<Object, double> _needs = <Object, double>{};
  double _extent = 0;
  bool _scheduled = false;
  bool _disposed = false;

  /// The thickness all axes of the group use.
  double get extent => _extent;

  void _update() {
    if (_disposed) return;
    double extent = 0;
    for (final double v in _needs.values) {
      extent = math.max(extent, v);
    }
    if (extent == _extent) return;
    _extent = extent;
    // Reported during layout: tell the other axes after this frame.
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((Duration _) {
      _scheduled = false;
      if (!_disposed) notifyListeners();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _report(Object axis, double needed) {
    if (_needs[axis] == needed) return;
    _needs[axis] = needed;
    _update();
  }

  void _remove(Object axis) {
    if (_needs.remove(axis) != null) _update();
  }
}

/// How thick an axis is across its direction.
@immutable
class ChartAxisExtent {
  /// As thick as its labels need, rounded up to a multiple of [step] so it
  /// does not jitter. Grows immediately; shrinks only while the chart is idle.
  const ChartAxisExtent.auto({this.min = 0, this.step = 4}) : size = null, group = null;

  /// Exactly [size] logical pixels thick.
  const ChartAxisExtent.fixed(double this.size) : min = 0, step = 1, group = null;

  /// As thick as the thickest axis in [group] needs, so the plots of several
  /// charts line up.
  const ChartAxisExtent.shared(ChartGutterGroup this.group, {this.min = 0, this.step = 4})
    : size = null;

  /// The group this axis shares its thickness with, if any.
  final ChartGutterGroup? group;

  /// Fixed thickness, or null when measured.
  final double? size;

  /// Smallest measured thickness.
  final double min;

  /// Measured thickness is rounded up to a multiple of this.
  final double step;

  @override
  bool operator ==(Object other) =>
      other is ChartAxisExtent &&
      other.size == size &&
      other.min == min &&
      other.step == step &&
      identical(other.group, group);

  @override
  int get hashCode => Object.hash(size, min, step, group);
}

/// What an axis does with tick labels that have no room beside each other.
///
/// Labels are measured where they are laid out, so the answer follows the
/// size of the chart and the zoom level: give it to `ChartAxis.labelFit`.
///
/// Whatever the choice, a label that still runs into another one is hidden.
/// How many ticks a scale has is up to its ticks: a band scale, for one,
/// labels a band every 56 pixels unless `BandTicks.spacing` says otherwise.
@immutable
sealed class ChartLabelFit {
  const ChartLabelFit();

  /// Hides a label that would run into the one before it. This is what an
  /// axis does by default.
  const factory ChartLabelFit.hide() = HideLabelFit;

  /// Turns the labels by [angle] while they would run into each other, and
  /// lays them level again when they have room.
  const factory ChartLabelFit.rotate({double angle}) = RotateLabelFit;

  /// Stands the labels of a horizontal axis in [rows] rows, one after the
  /// other, while they would run into each other in one.
  const factory ChartLabelFit.stagger({int rows, double gap}) = StaggerLabelFit;

  /// Gives each label the room of its own tick and no more: a longer one is
  /// cut short with an ellipsis, or wraps onto [maxLines] lines.
  const factory ChartLabelFit.shorten({int maxLines, double minWidth}) = ShortenLabelFit;
}

/// Hides a label that would run into the one before it.
final class HideLabelFit extends ChartLabelFit {
  /// Creates the fit an axis has by default.
  const HideLabelFit();

  @override
  bool operator ==(Object other) => other is HideLabelFit;

  @override
  int get hashCode => (HideLabelFit).hashCode;
}

/// Turns the labels while they would run into each other.
///
/// The axis turns them as soon as two collide. It lays them level again when
/// they have room and no gesture or animation is running, so the labels do
/// not flip back and forth while the chart is zoomed.
final class RotateLabelFit extends ChartLabelFit {
  /// Creates a fit that turns colliding labels by [angle].
  const RotateLabelFit({this.angle = -math.pi / 4});

  /// The angle of the turned labels, in radians, clockwise. The default is
  /// an eighth of a turn against the clock: the text rises towards its tick.
  /// See `ChartAxis.labelRotation` for where a turned label stands.
  final double angle;

  @override
  bool operator ==(Object other) => other is RotateLabelFit && other.angle == angle;

  @override
  int get hashCode => Object.hash(RotateLabelFit, angle);
}

/// Stands the labels of a horizontal axis in rows while they would run into
/// each other in one.
///
/// A label keeps its row while the chart is panned. On a vertical axis, and
/// with labels that are turned, this is [HideLabelFit].
final class StaggerLabelFit extends ChartLabelFit {
  /// Creates a fit that stands colliding labels in [rows] rows.
  const StaggerLabelFit({this.rows = 2, this.gap = 2}) : assert(rows >= 2);

  /// How many rows the labels take turns in.
  final int rows;

  /// The room between two rows, in logical pixels.
  final double gap;

  @override
  bool operator ==(Object other) =>
      other is StaggerLabelFit && other.rows == rows && other.gap == gap;

  @override
  int get hashCode => Object.hash(StaggerLabelFit, rows, gap);
}

/// Gives each label the room of its own tick and no more.
///
/// The default label of a `ChartAxis` is then cut short with an ellipsis, or
/// wraps when [maxLines] is more than one. A label from a `labelBuilder` is
/// laid out in that room and deals with it as its widget does.
///
/// The room is what lies between two neighbouring ticks, less
/// `ChartAxis.labelSpacing`, where the text runs along the axis. Across the
/// axis a label is as long as the axis is thick at most, which matters for
/// an axis with a fixed `ChartAxisExtent`.
final class ShortenLabelFit extends ChartLabelFit {
  /// Creates a fit that keeps each label within the room of its tick.
  const ShortenLabelFit({this.maxLines = 1, this.minWidth = 32}) : assert(maxLines >= 1);

  /// How many lines the default label may wrap onto.
  final int maxLines;

  /// The least room a label is worth showing in. Where the ticks are closer
  /// together than that, only every second label is shown, or every third,
  /// and so on, and each has the room of the ticks it stands for.
  final double minWidth;

  @override
  bool operator ==(Object other) =>
      other is ShortenLabelFit && other.maxLines == maxLines && other.minWidth == minWidth;

  @override
  int get hashCode => Object.hash(ShortenLabelFit, maxLines, minWidth);
}

/// The role of a child of [RenderChartAxis].
enum ChartAxisChildKind {
  /// A tick label: sizes the axis and takes part in overlap hiding.
  label,

  /// A marker pinned to a value: floats over the labels.
  marker,

  /// An invisible child used only to reserve thickness.
  prototype,
}

/// Computes the data value a marker sits at. Return null to hide the marker.
typedef ChartAxisValueResolver = double? Function(ChartView view);

/// Parent data of the children of [RenderChartAxis].
class ChartAxisParentData extends ContainerBoxParentData<RenderBox> {
  /// What the child is.
  ChartAxisChildKind kind = ChartAxisChildKind.label;

  /// The data value the child is placed at.
  double? value;

  /// Computes the value from the view, instead of [value].
  ChartAxisValueResolver? resolver;

  /// Whether a marker whose value is outside the window sticks to the nearest
  /// end of the axis instead of disappearing.
  bool clamp = false;

  bool _visible = true;

  // Where the tick of a label is along the axis, or null if it has none.
  double? _pixel;

  // The row a label stands in when the labels take turns in several.
  int _row = 0;

  // How a turned label gets from its own box into the axis. Null for a child
  // that is level: [offset] is all it needs.
  Matrix4? _transform;

  // The most a label may take along the axis, when its fit says so.
  double? _room;

  // The box of the child seen along its own text: what collisions are
  // decided on. The same as its place in the axis while it is level.
  Rect _frame = Rect.zero;
}

/// Draws an axis and places its label and marker widgets along it.
///
/// Labels are positioned from tick values during layout, so they slide with
/// the data without being rebuilt. The axis reports its thickness from its
/// labels, which is how the chart sizes the gutter.
class RenderChartAxis extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, ChartAxisParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, ChartAxisParentData>,
        ChartViewDependent {
  /// Creates an axis render object.
  RenderChartAxis({
    required ChartSide side,
    required Object scaleId,
    required this.controller,
    required ChartPointerHub hub,
    ChartViewChannel? channel,
    ChartAxisExtent extent = const ChartAxisExtent.auto(),
    List<double> tickValues = const <double>[],
    double tickLength = 4,
    double minorTickLength = 2,
    ChartTicks? ticks,
    double labelGap = 4,
    double labelSpacing = 6,
    double labelRotation = 0,
    ChartLabelFit labelFit = const HideLabelFit(),
    bool showLine = true,
    Color color = const Color(0x59000000),
    double lineWidth = 1,
  }) : _side = side,
       _scaleId = scaleId,
       _hub = hub,
       _extent = extent,
       _tickValues = tickValues,
       _tickLength = tickLength,
       _minorTickLength = minorTickLength,
       _ticks = ticks,
       _labelGap = labelGap,
       _labelSpacing = labelSpacing,
       _labelRotation = labelRotation,
       _labelFit = labelFit,
       _showLine = showLine,
       _color = color,
       _lineWidth = lineWidth {
    this.channel = channel;
  }

  /// The side of the plot the axis is docked to.
  ChartSide get side => _side;
  ChartSide _side;
  set side(ChartSide value) {
    if (value == _side) return;
    _side = value;
    markNeedsLayout();
  }

  /// Id of the scale the axis shows.
  Object get scaleId => _scaleId;
  Object _scaleId;
  set scaleId(Object value) {
    if (value == _scaleId) return;
    _scaleId = value;
    if (attached) _hub.registerAxis(this, value);
    markNeedsLayout();
  }

  /// The chart's controller (used to know when the chart is idle).
  ChartController controller;

  /// The hub the axis registers its area with.
  ChartPointerHub get hub => _hub;
  ChartPointerHub _hub;
  set hub(ChartPointerHub value) {
    if (identical(value, _hub)) return;
    if (attached) _hub.unregisterAxis(this);
    _hub = value;
    if (attached) _hub.registerAxis(this, _scaleId);
  }

  /// How thick the axis is.
  ChartAxisExtent get extent => _extent;
  ChartAxisExtent _extent;
  set extent(ChartAxisExtent value) {
    if (value == _extent) return;
    if (attached && !identical(value.group, _extent.group)) {
      _extent.group?.removeListener(markNeedsLayout);
      _extent.group?._remove(this);
      value.group?.addListener(markNeedsLayout);
    }
    _extent = value;
    _measured = 0;
    markNeedsLayout();
  }

  /// Data values at which tick marks are drawn.
  List<double> get tickValues => _tickValues;
  List<double> _tickValues;
  set tickValues(List<double> value) {
    if (listEquals(value, _tickValues)) return;
    _tickValues = value;
    markNeedsPaint();
  }

  /// Length of the marks at minor ticks.
  double get minorTickLength => _minorTickLength;
  double _minorTickLength;
  set minorTickLength(double value) {
    if (value == _minorTickLength) return;
    _minorTickLength = value;
    markNeedsPaint();
  }

  /// The ticks of this axis, when they are not the ones of its scale.
  ChartTicks? get ticks => _ticks;
  ChartTicks? _ticks;
  set ticks(ChartTicks? value) {
    if (value == _ticks) return;
    _ticks = value;
    markNeedsPaint();
  }

  // The minor ticks of [scale], or of the ticks given to this axis. They are
  // read while painting, so they follow the window without a rebuild.
  List<double> _minorTicks(ChartScaleView scale) {
    final ChartTicks? own = _ticks;
    if (own == null) return scale.minorTicks;
    final ChartTicks resolved = scale.scale.resolveTicks(own);
    final ChartTickContext context = scale.tickContext;
    return resolved.generateMinor(context, resolved.generate(context));
  }

  /// Length of tick marks. `0` draws none.
  double get tickLength => _tickLength;
  double _tickLength;
  set tickLength(double value) {
    if (value == _tickLength) return;
    _tickLength = value;
    markNeedsLayout();
  }

  /// Gap between tick marks and labels.
  double get labelGap => _labelGap;
  double _labelGap;
  set labelGap(double value) {
    if (value == _labelGap) return;
    _labelGap = value;
    markNeedsLayout();
  }

  /// Minimum room between neighbouring labels, along the axis; closer ones
  /// are hidden.
  double get labelSpacing => _labelSpacing;
  double _labelSpacing;
  set labelSpacing(double value) {
    if (value == _labelSpacing) return;
    _labelSpacing = value;
    markNeedsLayout();
  }

  /// The angle the labels are turned by, in radians, clockwise.
  double get labelRotation => _labelRotation;
  double _labelRotation;
  set labelRotation(double value) {
    if (value == _labelRotation) return;
    _labelRotation = value;
    markNeedsLayout();
  }

  /// What happens to labels that have no room beside each other.
  ChartLabelFit get labelFit => _labelFit;
  ChartLabelFit _labelFit;
  set labelFit(ChartLabelFit value) {
    if (value == _labelFit) return;
    _labelFit = value;
    _fitted = false;
    markNeedsLayout();
  }

  /// Whether the axis line is drawn.
  bool get showLine => _showLine;
  bool _showLine;
  set showLine(bool value) {
    if (value == _showLine) return;
    _showLine = value;
    markNeedsPaint();
  }

  /// Colour of the line and tick marks.
  Color get color => _color;
  Color _color;
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  /// Width of the line and tick marks.
  double get lineWidth => _lineWidth;
  double _lineWidth;
  set lineWidth(double value) {
    if (value == _lineWidth) return;
    _lineWidth = value;
    markNeedsPaint();
  }

  double _measured = 0;

  // Whether the labels are turned, or stand in rows, because they collided.
  // Set at once; cleared only when they have room and the chart is idle.
  bool _fitted = false;

  // Going back to level labels takes this much more room than staying level,
  // so a chart at the limit does not flip from one frame to the next.
  static const double _fitSlack = 4;

  // A label is compared with this many of the labels kept before it. One is
  // enough in a single row; rows and turned labels of unequal length need a
  // few more.
  static const int _lookBack = 12;

  bool get _horizontal => _side.isHorizontal;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ChartAxisParentData) child.parentData = ChartAxisParentData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _hub.registerAxis(this, _scaleId);
    _extent.group?.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _hub.unregisterAxis(this);
    _extent.group?.removeListener(markNeedsLayout);
    _extent.group?._remove(this);
    super.detach();
  }

  static ChartAxisParentData _data(RenderBox child) => child.parentData! as ChartAxisParentData;

  // [angle] within one turn, and exactly zero for a label that is level.
  static double _normalize(double angle) {
    if (!angle.isFinite) return 0;
    final double turned = angle.remainder(2 * math.pi);
    return turned.abs() < 1e-9 ? 0 : turned;
  }

  // What a label turned by [angle] may take up. [room] is the most it may
  // take along the axis, for a label whose text runs that way.
  BoxConstraints _labelConstraints(double angle, double main, double labelRoom, double? room) {
    final double along = main.isFinite ? main : double.infinity;
    if (angle == 0) {
      return _horizontal
          ? BoxConstraints(maxWidth: math.min(along, room ?? along), maxHeight: labelRoom)
          : BoxConstraints(maxWidth: labelRoom, maxHeight: along);
    }
    // Across the axis the turned box has to fit in the room of the labels.
    final double sin = math.sin(angle).abs();
    final double cos = math.cos(angle).abs();
    final double widthAcross = _horizontal ? sin : cos;
    final double heightAcross = _horizontal ? cos : sin;
    double width = widthAcross > 1e-3 ? labelRoom / widthAcross : along;
    final double height = heightAcross > 1e-3 ? labelRoom / heightAcross : along;
    if (room != null && widthAcross <= 1e-3) width = math.min(width, room);
    return BoxConstraints(maxWidth: width, maxHeight: height);
  }

  // Gives each of [labels], which are in the order of their values, the room
  // of its own tick: what lies between two ticks, less the label spacing.
  void _measureRooms(List<RenderBox> labels, double main, double angle, ShortenLabelFit fit) {
    double gap = double.infinity;
    double? last;
    for (final RenderBox label in labels) {
      final double? pixel = _data(label)._pixel;
      if (pixel == null || !pixel.isFinite) continue;
      if (last != null) gap = math.min(gap, (pixel - last).abs());
      last = pixel;
    }
    double between = gap - _labelSpacing;
    if (between < fit.minWidth && gap > 0) {
      // Too little for a label: some will be hidden, so each one that stays
      // has the ticks of its hidden neighbours to itself.
      between = ((fit.minWidth + _labelSpacing) / gap).ceil() * gap - _labelSpacing;
    }
    for (final RenderBox label in labels) {
      final ChartAxisParentData data = _data(label);
      final double? pixel = data._pixel;
      double room = between;
      if (angle == 0 && pixel != null && pixel.isFinite && main.isFinite) {
        // A label at an end of the axis is moved inside it, towards its
        // neighbour, so it has less.
        room = math.min(room, between / 2 + math.max(0, math.min(pixel, main - pixel)));
      }
      room = math.max(room, fit.minWidth);
      // Whole pixels, so a pan does not lay the labels out again.
      data._room = room.isFinite ? (room + 1e-6).floorToDouble() : null;
    }
  }

  @override
  void performLayout() {
    final BoxConstraints constraints = this.constraints;
    final double main = _horizontal ? constraints.maxWidth : constraints.maxHeight;
    final double maxCross = _horizontal ? constraints.maxHeight : constraints.maxWidth;
    final double chrome = _tickLength + _labelGap;
    final ChartScaleView? scale = hasChartView && chartView.scales.containsKey(_scaleId)
        ? chartView.scale(_scaleId)
        : null;
    final ChartLabelFit fit = _labelFit;
    final double? fixed = _extent.size;
    // Labels may be as long across the axis as the chart is, and then reach
    // out of an axis of a fixed thickness. Shortened ones stay inside it.
    final double labelRoom = math.max(
      0,
      (fit is ShortenLabelFit && fixed != null ? math.min(maxCross, fixed) : maxCross) - chrome,
    );

    // The labels in the order of their values, each with the place of its tick.
    final List<RenderBox> labels = <RenderBox>[];
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      final ChartAxisParentData data = _data(child);
      data
        .._row = 0
        .._room = null;
      if (data.kind != ChartAxisChildKind.label) continue;
      final double? value = data.value;
      data._pixel = value == null ? null : scale?.toPixel(value);
      if (value != null) labels.add(child);
    }
    labels.sort((RenderBox a, RenderBox b) => _data(a).value!.compareTo(_data(b).value!));

    double angle = _normalize(_labelRotation);
    if (fit is ShortenLabelFit && scale != null) _measureRooms(labels, main, angle, fit);

    void layoutLabels(double angle) {
      for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
        final ChartAxisParentData data = _data(child);
        if (data.kind == ChartAxisChildKind.marker) continue;
        child.layout(_labelConstraints(angle, main, labelRoom, data._room), parentUsesSize: true);
      }
    }

    final BoxConstraints markerConstraints = _labelConstraints(0, main, labelRoom, null);
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      if (_data(child).kind == ChartAxisChildKind.marker) {
        child.layout(markerConstraints, parentUsesSize: true);
      }
    }
    layoutLabels(angle);

    // Do the labels collide as they are? Then they are turned, or take turns
    // in rows, until they have room again and nothing is moving.
    final bool fits =
        fit is RotateLabelFit || (fit is StaggerLabelFit && _horizontal && angle == 0);
    if (!fits) {
      _fitted = false;
    } else if (scale != null) {
      final List<RenderBox> placed = _arrange(scale, main, 0, chrome, angle, 0, 0);
      if (_collide(placed, angle, _labelSpacing, hide: false)) {
        _fitted = true;
      } else if (_fitted &&
          !controller.isInteracting &&
          !_collide(placed, angle, _labelSpacing + _fitSlack, hide: false)) {
        _fitted = false;
      }
    }
    int rows = 1;
    double rowGap = 0;
    if (_fitted && fit is RotateLabelFit) {
      final double turned = _normalize(fit.angle);
      if (turned != angle) {
        angle = turned;
        layoutLabels(angle);
      }
    } else if (_fitted && fit is StaggerLabelFit) {
      rows = fit.rows;
      rowGap = fit.gap;
      if (scale != null && labels.length > 1) {
        // Counted from the values, so a label keeps its row when another one
        // comes into view before it.
        final double first = scale.scale.transform(_data(labels.first).value!);
        final double last = scale.scale.transform(_data(labels.last).value!);
        final double step = (last - first) / (labels.length - 1);
        final double start = step > 0 ? first / step : 0;
        final int offset = start.isFinite ? start.round() : 0;
        for (int i = 0; i < labels.length; i++) {
          _data(labels[i])._row = (offset + i) % rows;
        }
      }
    }

    double labelCross = 0;
    final double sin = math.sin(angle).abs();
    final double cos = math.cos(angle).abs();
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      if (_data(child).kind == ChartAxisChildKind.marker) continue;
      final Size box = child.size;
      final double across;
      if (angle == 0) {
        across = _horizontal ? box.height : box.width;
      } else {
        across = _horizontal
            ? box.width * sin + box.height * cos
            : box.width * cos + box.height * sin;
      }
      labelCross = math.max(labelCross, across);
    }

    double cross;
    if (fixed != null) {
      cross = fixed;
    } else {
      final double needed = math.max(
        _extent.min,
        labelCross > 0 ? rows * labelCross + (rows - 1) * rowGap + chrome : _tickLength,
      );
      final double step = _extent.step > 0 ? _extent.step : 1;
      // Less a hair: a turned label measures a rounding error over or under.
      final double stepped = ((needed - 1e-6) / step).ceilToDouble() * step;
      // Growing is immediate; shrinking waits until the gesture or animation
      // is over, so the plot does not twitch while panning.
      if (stepped > _measured || !controller.isInteracting) _measured = stepped;
      cross = _measured;
      final ChartGutterGroup? group = _extent.group;
      if (group != null) {
        group._report(this, cross);
        cross = math.max(cross, group.extent);
      }
    }
    cross = cross.clamp(0, maxCross.isFinite ? maxCross : cross).toDouble();
    size = constraints.constrain(_horizontal ? Size(main, cross) : Size(cross, main));

    if (scale == null) {
      for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
        _data(child)._visible = false;
      }
      return;
    }
    // Place the children, then hide the labels that would collide.
    _collide(
      _arrange(scale, main, cross, chrome, angle, labelCross, rowGap),
      angle,
      _labelSpacing,
      hide: true,
    );
  }

  // Places every child, with the labels turned by [angle] and each in its
  // row. Returns the labels that have a place, in the order they are kept in
  // when they collide.
  List<RenderBox> _arrange(
    ChartScaleView scale,
    double main,
    double cross,
    double chrome,
    double angle,
    double rowExtent,
    double rowGap,
  ) {
    final ChartView view = chartView;
    final List<RenderBox> labels = <RenderBox>[];
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      final ChartAxisParentData data = _data(child);
      data._transform = null;
      if (data.kind == ChartAxisChildKind.prototype) {
        data._visible = false;
        continue;
      }
      double? value = data.resolver != null ? data.resolver!(view) : data.value;
      if (value != null && data.kind == ChartAxisChildKind.marker && data.clamp) {
        value = value.clamp(math.min(scale.min, scale.max), math.max(scale.min, scale.max));
      }
      final double? pixel = value == null ? null : scale.toPixel(value);
      if (pixel == null || !pixel.isFinite || pixel < -0.5 || pixel > main + 0.5) {
        data._visible = false;
        continue;
      }
      data
        .._visible = true
        .._pixel = pixel;
      final bool isLabel = data.kind == ChartAxisChildKind.label;
      if (isLabel && angle != 0) {
        _placeTurned(child, data, pixel, angle, cross, chrome);
      } else {
        final double childMain = _horizontal ? child.size.width : child.size.height;
        final double childCross = _horizontal ? child.size.height : child.size.width;
        // Centre on the value, but keep edge labels inside the axis.
        double start = pixel - childMain / 2;
        if (childMain <= main) start = start.clamp(0, main - childMain).toDouble();
        final double row = isLabel ? data._row * (rowExtent + rowGap) : 0;
        final double across = switch (_side) {
          ChartSide.bottom || ChartSide.right => chrome + row,
          ChartSide.top || ChartSide.left => cross - chrome - childCross - row,
        };
        data.offset = _horizontal ? Offset(start, across) : Offset(across, start);
        data._frame = data.offset & child.size;
      }
      if (isLabel) labels.add(child);
    }
    if (angle == 0) {
      labels.sort((RenderBox a, RenderBox b) => _mainStart(a).compareTo(_mainStart(b)));
    } else {
      labels.sort((RenderBox a, RenderBox b) => _data(a)._pixel!.compareTo(_data(b)._pixel!));
    }
    return labels;
  }

  // Places a label that is turned by [angle] at the tick at [pixel].
  void _placeTurned(
    RenderBox child,
    ChartAxisParentData data,
    double pixel,
    double angle,
    double cross,
    double chrome,
  ) {
    final double sin = math.sin(angle);
    final double cos = math.cos(angle);
    final double width = child.size.width;
    final double height = child.size.height;
    // The end of the text that is nearest to the line of the axis stays at
    // the tick: the start of a label that runs away from the line, the end of
    // one that runs towards it, the middle of one that runs along it.
    final double away = switch (_side) {
      ChartSide.bottom => sin,
      ChartSide.top => -sin,
      ChartSide.left => -cos,
      ChartSide.right => cos,
    };
    final double ax = away > 1e-6 ? 0 : (away < -1e-6 ? width : width / 2);
    final double ay = height / 2;
    // The box around the turned label, measured from that point.
    double minX = double.infinity;
    double maxX = double.negativeInfinity;
    double minY = double.infinity;
    double maxY = double.negativeInfinity;
    void corner(double x, double y) {
      final double tx = x * cos - y * sin;
      final double ty = x * sin + y * cos;
      minX = math.min(minX, tx);
      maxX = math.max(maxX, tx);
      minY = math.min(minY, ty);
      maxY = math.max(maxY, ty);
    }

    corner(-ax, -ay);
    corner(width - ax, -ay);
    corner(-ax, height - ay);
    corner(width - ax, height - ay);
    final Offset at = switch (_side) {
      ChartSide.bottom => Offset(pixel, chrome - minY),
      ChartSide.top => Offset(pixel, cross - chrome - maxY),
      ChartSide.left => Offset(cross - chrome - maxX, pixel),
      ChartSide.right => Offset(chrome - minX, pixel),
    };
    data
      ..offset = at + Offset(minX, minY)
      .._transform = Matrix4(
        cos,
        sin,
        0,
        0, //
        -sin,
        cos,
        0,
        0, //
        0,
        0,
        1,
        0, //
        at.dx - (ax * cos - ay * sin),
        at.dy - (ax * sin + ay * cos),
        0,
        1, //
      )
      // Seen along its own text, the label is a level box again.
      .._frame = Rect.fromLTWH(
        at.dx * cos + at.dy * sin - ax,
        -at.dx * sin + at.dy * cos - ay,
        width,
        height,
      );
  }

  // Whether any of [labels] runs into one that comes before it. With [hide],
  // those that do are hidden, and so are no obstacle to the next ones.
  bool _collide(List<RenderBox> labels, double angle, double spacing, {required bool hide}) {
    // The direction of the axis, seen along the text of the labels.
    final double alongX;
    final double alongY;
    if (angle == 0) {
      alongX = _horizontal ? 1 : 0;
      alongY = _horizontal ? 0 : 1;
    } else {
      final double sin = math.sin(angle);
      final double cos = math.cos(angle);
      alongX = _horizontal ? cos : sin;
      alongY = _horizontal ? -sin : cos;
    }
    final List<Rect> kept = <Rect>[];
    bool any = false;
    for (final RenderBox label in labels) {
      final ChartAxisParentData data = _data(label);
      bool collides = false;
      for (int i = kept.length - 1; i >= 0 && i >= kept.length - _lookBack; i--) {
        if (_tooClose(kept[i], data._frame, alongX, alongY, spacing)) {
          collides = true;
          break;
        }
      }
      if (!collides) {
        kept.add(data._frame);
        continue;
      }
      if (!hide) return true;
      any = true;
      data._visible = false;
    }
    return any;
  }

  // Whether [a] and [b] would overlap if one of them were moved by up to
  // [spacing] in the direction ([alongX], [alongY]): whether there is less
  // room than that between them along the axis.
  static bool _tooClose(Rect a, Rect b, double alongX, double alongY, double spacing) {
    double low = double.negativeInfinity;
    double high = double.infinity;
    // The moves that make the two overlap in one dimension.
    bool overlap(double distance, double along, double reach) {
      if (along.abs() < 1e-9) return distance.abs() < reach;
      final double from = (-reach - distance) / along;
      final double to = (reach - distance) / along;
      low = math.max(low, math.min(from, to));
      high = math.min(high, math.max(from, to));
      return true;
    }

    // Less a hair: two labels that touch do not overlap, whatever the
    // rounding of a turned box says.
    const double hair = 1e-6;
    if (!overlap(b.center.dx - a.center.dx, alongX, (a.width + b.width) / 2 - hair)) return false;
    if (!overlap(b.center.dy - a.center.dy, alongY, (a.height + b.height) / 2 - hair)) return false;
    return low < high && low < spacing && high > -spacing;
  }

  double _mainStart(RenderBox child) {
    final Offset offset = _data(child).offset;
    return _horizontal ? offset.dx : offset.dy;
  }

  @override
  bool paintsChild(RenderBox child) => _data(child)._visible;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (hasChartView && chartView.scales.containsKey(_scaleId)) {
      final ChartScaleView scale = chartView.scale(_scaleId);
      final Canvas canvas = context.canvas;
      final Paint paint = Paint()
        ..color = _color
        ..strokeWidth = _lineWidth
        ..style = PaintingStyle.stroke;
      // The edge of this box that touches the plot.
      final Offset a;
      final Offset b;
      final Offset tick;
      switch (_side) {
        case ChartSide.bottom:
          a = offset;
          b = offset + Offset(size.width, 0);
          tick = Offset(0, _tickLength);
        case ChartSide.top:
          a = offset + Offset(0, size.height);
          b = offset + Offset(size.width, size.height);
          tick = Offset(0, -_tickLength);
        case ChartSide.left:
          a = offset + Offset(size.width, 0);
          b = offset + Offset(size.width, size.height);
          tick = Offset(-_tickLength, 0);
        case ChartSide.right:
          a = offset;
          b = offset + Offset(0, size.height);
          tick = Offset(_tickLength, 0);
      }
      if (_showLine) canvas.drawLine(a, b, paint);
      if (_tickLength > 0) {
        final double main = _horizontal ? size.width : size.height;
        for (final double value in _tickValues) {
          final double pixel = scale.toPixel(value);
          if (!pixel.isFinite || pixel < -0.5 || pixel > main + 0.5) continue;
          final Offset p = a + (_horizontal ? Offset(pixel, 0) : Offset(0, pixel));
          canvas.drawLine(p, p + tick, paint);
        }
      }
      if (_minorTickLength > 0) {
        final double main = _horizontal ? size.width : size.height;
        final Offset mark = tick == Offset.zero
            ? switch (_side) {
                ChartSide.bottom => Offset(0, _minorTickLength),
                ChartSide.top => Offset(0, -_minorTickLength),
                ChartSide.left => Offset(-_minorTickLength, 0),
                ChartSide.right => Offset(_minorTickLength, 0),
              }
            : tick * (_minorTickLength / _tickLength);
        for (final double value in _minorTicks(scale)) {
          final double pixel = scale.toPixel(value);
          if (!pixel.isFinite || pixel < -0.5 || pixel > main + 0.5) continue;
          final Offset p = a + (_horizontal ? Offset(pixel, 0) : Offset(0, pixel));
          canvas.drawLine(p, p + mark, paint);
        }
      }
    }
    for (RenderBox? child = firstChild; child != null; child = childAfter(child)) {
      final ChartAxisParentData data = _data(child);
      if (!data._visible) continue;
      final Matrix4? turned = data._transform;
      if (turned == null) {
        context.paintChild(child, data.offset + offset);
      } else {
        final RenderBox label = child;
        context.pushTransform(
          needsCompositing,
          offset,
          turned,
          (PaintingContext context, Offset offset) => context.paintChild(label, offset),
        );
      }
    }
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final Matrix4? turned = _data(child)._transform;
    if (turned == null) {
      super.applyPaintTransform(child, transform);
    } else {
      transform.multiply(turned);
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // A turned label near an end of the axis reaches past that end, into the
    // corner of the chart. It is hit there too.
    if (hitTestChildren(result, position: position) ||
        (size.contains(position) && hitTestSelf(position))) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (RenderBox? child = lastChild; child != null; child = childBefore(child)) {
      final ChartAxisParentData data = _data(child);
      if (!data._visible) continue;
      final RenderBox target = child;
      bool hitTest(BoxHitTestResult result, Offset transformed) =>
          target.hitTest(result, position: transformed);
      final Matrix4? turned = data._transform;
      final bool isHit = turned == null
          ? result.addWithPaintOffset(offset: data.offset, position: position, hitTest: hitTest)
          : result.addWithPaintTransform(transform: turned, position: position, hitTest: hitTest);
      if (isHit) return true;
    }
    return false;
  }
}
