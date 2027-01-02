<img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/plot-twist-like.webp" alt="Plot Twist dog holding a purple chart and pointing up. Like, please!" width="108" align="right">

# plot_twist · Interactive Flutter charts

[![pub package](https://img.shields.io/pub/v/plot_twist.svg)](https://pub.dev/packages/plot_twist)
[![pub points](https://img.shields.io/pub/points/plot_twist)](https://pub.dev/packages/plot_twist/score)
[![CI](https://github.com/glynskyi/plot_twist/actions/workflows/ci.yml/badge.svg)](https://github.com/glynskyi/plot_twist/actions/workflows/ci.yml)
[![MIT license](https://img.shields.io/badge/license-MIT-blue.svg)](https://github.com/glynskyi/plot_twist/blob/main/LICENSE)

**plot_twist** is a Flutter chart library for interactive dashboards.
Build a zoomable line chart, combine bars and lines in a multi-axis chart,
or track a real-time data stream. Use any Flutter widget as a tooltip,
marker or axis label.

**[Try 40 live demos](https://glynskyi.github.io/plot_twist/)** ·
[Quick start](#quick-start) · [Chart recipes](https://github.com/glynskyi/plot_twist/blob/main/doc/README.md) ·
[API reference](https://pub.dev/documentation/plot_twist/latest/plot_twist/) ·
[Performance](#performance)

<table>
<tr>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a10"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/line.webp" width="232" height="232" alt="A line of a million points, zoomed in with the mouse wheel, dragged, and reset with a double tap"></a><br><b>Line</b><br> <sub>a million points · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a10_million_points.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a11"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/combo.webp" width="232" height="232" alt="Rain bars, min-max bars and a temperature line grow in on two Y axes, then a tooltip follows the pointer"></a><br><b>Bars and a line</b><br> <sub>on two Y axes · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a11_weather_combo.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a21"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/doughnut.webp" width="232" height="232" alt="A doughnut draws itself in; a tap on the legend pulls the Travel slice out, and a tooltip shows its amount"></a><br><b>Pie and doughnut</b><br> <sub>the legend pulls a slice out · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a21_polar.dart">code</a></sub></td>
</tr>
</table>

**[Build the area chart from the cover](https://glynskyi.github.io/plot_twist/#/a34)**.
Run `flutter pub add plot_twist`, then choose **Source → Copy main.dart**
and paste the [complete app](https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a34_nearest_point.dart) into `lib/main.dart`.

## Quick start

Run `flutter pub add plot_twist` in a Flutter project, or add this dependency
to `pubspec.yaml`. The package runs on Android, iOS, web, Windows, macOS
and Linux with Flutter 3.41+ and Dart 3.11+. Its only dependency besides
Flutter is [ktx](https://pub.dev/packages/ktx), used internally to group
series and sort rows in JSON charts.

```yaml
dependencies:
  plot_twist: ^1.7.0
```

Paste this [complete example](https://github.com/glynskyi/plot_twist/blob/main/example/quick_start.dart) into `lib/main.dart`
and run `flutter run`. It plots eight daily prices on a time axis.

```dart
import 'package:flutter/widgets.dart';
import 'package:plot_twist/plot_twist.dart';

void main() {
  final prices = ChartData.fromValues(
    [42, 45, 43, 48, 47, 51, 49, 53],
    start: DateTime.utc(2026, 1, 1).chartValue,
    step: Duration.millisecondsPerDay.toDouble(),
  );
  runApp(
    Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: ChartTheme(data: ChartThemeData.fallback(), child: priceChart(prices)),
        ),
      ),
    ),
  );
}

Widget priceChart(ChartData prices) => Chart(
  semanticLabel: 'Daily closing prices',
  x: const TimeScale(utc: true),
  y: const LinearScale(range: FitVisibleRange(padding: 0.1)),
  left: const [ChartAxis()],
  bottom: const [ChartAxis()],
  children: [
    const ChartGrid(),
    LineSeries(data: prices, label: 'Price', pointRadius: 3),
    const ChartPanZoom(),
    const ChartCrosshair(),
    const ChartTooltip(),
  ],
);
```

Pinch or scroll to zoom, drag to pan and double-tap to reset. Tap a price or
hover over it with a mouse, and the tooltip shows its date and value. The Y
axis fits the visible prices. For irregular intervals, use `ChartData.fromXY`
with each timestamp converted to milliseconds by `DateTime.chartValue`. In a
`ListView`, give the chart a height with `SizedBox`.

A tap that something else handles stays with it: a button on a marker, or a
card around the chart that opens when it is tapped. There, or to pin a value
with a mouse click, use `ChartCrosshair(tap: true)`.

A pan stops with half of the plot still filled, and zooming out stops at ten
times the data. Set `limits` on a scale to change that: `ChartLimits.data()`
keeps the window inside the data, and `ChartLimits()` lets it go anywhere.

**Upgrading from 0.7.0?** Change the dependency to `^1.7.0`. Your existing
Dart code works as is. The public API in `package:plot_twist/plot_twist.dart`
follows [semantic versioning](https://dart.dev/tools/pub/versioning).
See the [changelog](https://pub.dev/packages/plot_twist/changelog) for earlier releases.

## Choose a chart

Try these interactive charts in the browser. Each demo includes its Dart
source. For large datasets, see [frame timings](#performance) for a million
points on macOS and Android.

| What you want to show | Start here | Live example |
|---|---|---|
| An area chart with gradient fills and a tooltip | [Nearest point](#select-the-nearest-point) | [Hourly traffic](https://glynskyi.github.io/plot_twist/#/a34) |
| A line graph or area chart with a million samples | [LineSeries](https://pub.dev/documentation/plot_twist/latest/plot_twist/LineSeries-class.html) | [Pan and zoom](https://glynskyi.github.io/plot_twist/#/a10) |
| A bar chart, stacked bars or a mixed chart with two Y axes | [BarSeries](#bars-stacks-and-labels) | [Dual-axis chart of rain and temperature](https://glynskyi.github.io/plot_twist/#/a11) |
| Bars that stay the same width as you zoom | [BarWidth](#bar-width-in-logical-pixels) | [Zoom in on weekend bike rentals](https://glynskyi.github.io/plot_twist/#/a38) |
| A histogram from raw observations | [HistogramSeries](#histograms) | [Group call wait times into intervals](https://glynskyi.github.io/plot_twist/#/a40) |
| Long names around a radar or rose chart | [Adaptive radar labels](#adaptive-radar-labels) | [Compare two phones](https://glynskyi.github.io/plot_twist/#/a39) |
| A 100% stacked bar or area chart | [ChartData.stacked](#100-stacked-bars-and-areas) | [Compare counts and shares](https://glynskyi.github.io/plot_twist/#/a35) |
| A target range or a period of time | [ChartReferenceBand](#target-bands) | [Room temperature and fan hours](https://glynskyi.github.io/plot_twist/#/a36) |
| A simple or exponential moving average | [Moving averages](#moving-averages) | [Compare EMA and SMA on a latency spike](https://glynskyi.github.io/plot_twist/#/a37) |
| A scatter plot or bubble chart | [ScatterSeries](https://pub.dev/documentation/plot_twist/latest/plot_twist/ScatterSeries-class.html) | [Star map](https://glynskyi.github.io/plot_twist/#/a2) |
| A streaming chart with a scrolling time series | [ChartData](#data) | [Realtime ECG](https://glynskyi.github.io/plot_twist/#/a15) |
| A stock chart with OHLC candles, volume and a moving average | [Candlesticks](#candlesticks) | [Financial chart with simulated trades](https://glynskyi.github.io/plot_twist/#/a26) |
| A pie chart, donut chart, gauge or radar chart | [PolarChart](#pie-gauge-and-radar) | [Polar charts](https://glynskyi.github.io/plot_twist/#/a21) |
| A calendar heatmap or a matrix of values | [Heatmaps](#heatmaps) | [Activity by day and hour](https://glynskyi.github.io/plot_twist/#/a29) |
| A hierarchy of groups and values | [Treemaps](#treemaps) | [Market sectors](https://glynskyi.github.io/plot_twist/#/a31) |
| A project timeline or Gantt chart | [Timelines](#timelines) | [Project plan](https://glynskyi.github.io/plot_twist/#/a32) |
| A compact line or bar chart in a dashboard | [Sparklines](#sparklines) | [500 rows](https://glynskyi.github.io/plot_twist/#/a24) |
| Server-driven data visualization or AI-generated charts | [Charts from JSON](#charts-from-json) | [Edit JSON](https://glynskyi.github.io/plot_twist/#/a30) |

<table>
<tr>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a6"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/area.webp" width="232" height="232" alt="An elevation profile filled below its line, dragged along the track while photo pins come and go with their data"></a><br><b>Area</b><br> <sub>with widget pins · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a06_photo_pins.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a19"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/bar.webp" width="232" height="232" alt="Bars that morph into the data of a month and of a year, lie down, and stand up again"></a><br><b>Bar</b><br> <sub>morphs to new data · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a19_transitions.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a2"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/scatter.webp" width="232" height="232" alt="A scatter plot of 50,000 stars, zoomed in around the pointer, with a tooltip on the nearest star"></a><br><b>Scatter</b><br> <sub>50,000 points · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a02_star_map.dart">code</a></sub></td>
</tr>
<tr>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a26"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/candlestick.webp" width="232" height="232" alt="Daily candles, volume and a 20-day moving average, zoomed out to years of history and back"></a><br><b>Candlestick</b><br> <sub>with a moving average · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a26_candlesticks.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a21"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/gauge.webp" width="232" height="232" alt="A gauge whose ring follows a slider and turns red above 80 percent"></a><br><b>Gauge</b><br> <sub>follows a slider · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a21_polar.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a21"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/radar.webp" width="232" height="232" alt="A radar chart of two models; the tooltip lists both values of the trait under the pointer"></a><br><b>Radar</b><br> <sub>one tooltip for both · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a21_polar.dart">code</a></sub></td>
</tr>
<tr>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a27"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/rose.webp" width="232" height="232" alt="A rose chart of rain by month grows in, then a tooltip goes round the months"></a><br><b>Rose</b><br> <sub>a bar for each month · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a27_dials.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a27"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/dial.webp" width="232" height="232" alt="A dial with three coloured zones; its needle follows a drag up to 28, down to 12 and back to 21"></a><br><b>Dial</b><br> <sub>zones and a needle you drag · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a27_dials.dart">code</a></sub></td>
<td align="center"><a href="https://glynskyi.github.io/plot_twist/#/a29"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/.github/media/grid/heatmap.webp" width="232" height="232" alt="A heatmap of visits by weekday and hour and a calendar of a year of commits, with a tooltip on the cell under the pointer"></a><br><b>Heatmap</b><br> <sub>and a calendar of a year · <a href="https://github.com/glynskyi/plot_twist/blob/main/example/lib/demos/a29_heatmaps.dart">code</a></sub></td>
</tr>
</table>

The [gallery](#example-gallery) also covers
[linked charts](https://glynskyi.github.io/plot_twist/#/a16),
[custom series](https://glynskyi.github.io/plot_twist/#/a8),
[widget tooltips](https://glynskyi.github.io/plot_twist/#/a4),
[axis labels](#axis-labels-that-fit), [animations](https://glynskyi.github.io/plot_twist/#/a19),
[screen reader labels](https://glynskyi.github.io/plot_twist/#/a18)
and [right-to-left layouts](#languages-and-right-to-left).

Migrating an existing app? The guides for [fl_chart](https://github.com/glynskyi/plot_twist/blob/main/doc/coming_from_fl_chart.md)
and [charts_flutter](https://github.com/glynskyi/plot_twist/blob/main/doc/coming_from_charts_flutter.md) show three examples each
alongside their plot_twist equivalents.

## How it works

A `Chart` works like a `Stack` in data space. Series, grids, axes, tooltips
and your own widgets share one coordinate system. Pan and zoom update the
layout and paint without rebuilding the chart widgets.

- **`ChartScale`** is configuration: a transform, a range policy (`fit`,
  `fitVisible`, `fixed` or `follow`), limits and ticks. Passing an equal
  scale on rebuild never resets the user's pan.
- **`ChartController`** holds the live state: one `ChartScaleController` per
  scale, plus the shared crosshair focus. Read the window with `chart.x.min`.
  Set it with `jumpTo`, animate it with `animateTo`, and listen like any
  `Listenable`. Share a scale controller between charts to link them.
- **`ChartView`** is an immutable snapshot built once per layout. It holds
  the plot size, every scale's window, `toPixel` and `toValue`, and the
  ticks. Children receive it through a channel that marks only the render
  objects that depend on it.
- **Side slots** (`left`, `top`, `right`, `bottom`) take any widget. They are
  measured first and settle in the same frame, so an axis sizes itself from
  its own labels.

[doc/architecture.md](https://github.com/glynskyi/plot_twist/blob/main/doc/architecture.md) explains how this design works and
why it fits a chart.

## Extending a chart

| You need | Write | Example |
|---|---|---|
| A widget at a data point, a plot edge, or both | `ChartPositioned(x: .value(…), y: .fraction(…))` | markers, pills, handles |
| A position derived from live chart state | `ChartPositioned.resolve(position: (view) => …)` | the crossing dot below |
| Widgets built only for what is visible | `ChartLayoutBuilder<T>(selector: (view) => …, builder: …)` | lazy pins, per-bar semantics |
| A widget between two data values | `ChartPositioned.span(x1: …, x2: …)` | bands, placeholders, a navigator window |
| Custom drawing | `ChartPaint(painter: MyPainter())` with a `ChartPainter` | thresholds, shaded zones |
| A custom series | a `ChartSeriesPainter`: `paint`, `bounds`, `collectHits`, `valueAt` | a sleep hypnogram |
| A custom series around a circle | the same, with positions from `ChartPolar.resolve(view)` | a rose chart, a sunburst |
| A custom interaction | `ChartGestureDetector(gestures: …)` and the controller API | a long-press measure tool |
| A custom scale | subclass `ChartScale`: `transform`, `invert`, `defaultTicks` | a scale that skips weekends |
| Widget tick labels or axis markers | `ChartAxis(labelBuilder: …, markers: […])` | icons, chips, value pills |

The built-in series and behaviors are written against these same public
APIs, and a test makes sure they import nothing else.

### Target bands

Put a `ChartReferenceBand.y` before the series to shade a target range
behind it. Here the room reaches 26 °C, two degrees above the upper limit.

```dart
final ChartData room = ChartData.fromValues([19, 16, 23, 26, 22]);

Chart(
  left: const [ChartAxis()],
  children: [
    const ChartReferenceBand.y(
      18, 24,
      color: Color(0x3022C55E),
      borderColor: Color(0xFF008059),
      dash: [6, 4],
      label: Text('Comfort zone'),
      includeInRange: true,
    ),
    LineSeries(data: room, pointRadius: 3),
  ],
)
```

Use `ChartReferenceBand.x(start.chartValue, end.chartValue)` for a time
interval. The label is a widget aligned within the visible part of the
band as you pan and zoom. Omit the border settings for a plain fill.

Use `scale` to pick a second axis. The axes fit the series by default.
Set `includeInRange: true` to include the band in an automatic range.
Fixed limits still apply. JSON charts accept
[`referenceBands`](https://github.com/glynskyi/plot_twist/blob/main/doc/charts_from_json.md#reference-bands).

<a href="https://glynskyi.github.io/plot_twist/#/a36"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a36.png" width="720" alt="Hourly temperatures cross the green target range. A blue vertical band marks the four hours the fan ran."></a>

### The crossing dot

This is the case that motivated the package: draw a dot where the line
crosses the Y axis, and keep it on the axis while the user scrolls.

```dart
final ChartController chart = ChartController();

Chart(
  controller: chart,
  y: const .linear(range: .fitVisible()),
  left: const <Widget>[ChartAxis()],
  children: <Widget>[
    LineSeries(id: 'temp', data: temperature),
    const ChartPanZoom(),
    ChartPositioned.resolve(
      // Runs in layout on every view change. The dot itself is never rebuilt.
      position: (ChartView view) {
        final double? y = chart.seriesById('temp')?.valueAt(view.x.min);
        return y == null ? null : view.toPixel(view.x.min, y);
      },
      overflow: .visible, // paint over the axis line
      child: const Dot(),
    ),
  ],
)
```

The gallery's A3 demo adds a value pill in the axis gutter and an arrow for
when the crossing leaves the visible range.

### A custom series

```dart
/// Lollipops: a stem from zero to each value, with a dot on top.
class LollipopPainter extends ChartSeriesPainter {
  const LollipopPainter(this.rows, this.color) : super(data: rows);

  final ChartData rows;
  final Color color;

  @override
  void paint(ChartPaintContext context) {
    final ChartView view = context.view;
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (int i = 0; i < rows.length; i++) {
      final Offset top = view.toPixel(rows.x(i), rows.y(i));
      context.canvas
        ..drawLine(view.toPixel(rows.x(i), 0), top, paint)
        ..drawCircle(top, 4, paint);
    }
  }

  // Feeds automatic ranges.
  @override
  ChartDataBounds? bounds({ChartRange? xWindow, ChartRange? yWindow}) =>
      rows.isEmpty ? null : ChartDataBounds(x: rows.xExtent, y: rows.valueExtent()!.include(0));

  // Feeds tooltips and the crosshair.
  @override
  void collectHits(ChartHitQuery query, List<ChartHit> hits) {
    if (rows.isEmpty) return;
    final int i = rows.nearestIndex(query.view.x.toValue(query.position.dx));
    final Offset p = query.view.toPixel(rows.x(i), rows.y(i));
    final double distance = (p - query.position).distance;
    if (distance > query.maxDistance) return;
    hits.add(ChartHit(x: rows.x(i), y: rows.y(i), position: p, distance: distance, index: i));
  }

  @override
  bool shouldRepaint(LollipopPainter oldDelegate) =>
      oldDelegate.rows != rows || oldDelegate.color != color;
}

// In a chart:
ChartPaint(id: 'steps', label: 'Steps', color: color, painter: LollipopPainter(steps, color)),
```

The stems start at zero, so `bounds` adds zero to the Y range even though no
row holds it. With `collectHits` in place, `ChartTooltip` and `ChartCrosshair`
work on this series without knowing its type.

## Select the nearest point

Use `const ChartCrosshair(mode: ChartHitMode.nearest, tap: true)` and
`const ChartTooltip()` to pick the closest sample in screen pixels.
[Try all three curves](https://glynskyi.github.io/plot_twist/#/a34) at
the same hour. Tap to pin a value and tap it again to release it.

From 1.0.1, `LineSeries` searches the original rows even when thousands
of samples share a pixel column. Keep rows sorted by x for faster lookups. Set
`snapDistance` to limit how far the crosshair can snap. To compare all
series at the same x, keep the default `ChartHitMode.nearestX`.

## Data

For a streaming chart, keep the store in state, append samples in batches
with `addAll` and follow the newest values with `ChartRangePolicy.follow`.
The [live ECG demo](https://glynskyi.github.io/plot_twist/#/a15) keeps a
minute of readings and resumes following on demand. To scroll further back,
[load history](https://glynskyi.github.io/plot_twist/#/a5) with `ChartLoader`.

`ChartData` stores typed columns that can grow at both ends. Rows keep stable
ordinals when you prepend, so loading history never shifts the view. It keeps
a two-level min/max index, which is what makes Y auto-fit and million-row
lines cheap. When many rows share a pixel, line series reduce them to that
pixel column's extremes, so the line looks the same as the full-resolution
drawing.

```dart
final ChartData data = ChartData.from(
  readings,
  x: (r) => r.time.chartValue,
  y: (r) => r.celsius,
);
data.add(x, y); // live data: one notification, no widget rebuild
data.prependAll(xs, ys); // older history
data.removeFirst(100); // keep a window
```

### Moving averages

Give three lines the same data to compare daily readings with a simple
moving average (SMA) and an exponential moving average (EMA). Tap a day
to see all three values.

```dart
Chart(
  children: <Widget>[
    LineSeries(data: readings, label: 'Daily'),
    LineSeries(data: readings, movingAverage: 7, label: 'SMA 7'),
    LineSeries(data: readings, exponentialMovingAverage: 7, label: 'EMA 7'),
    const ChartCrosshair(),
    const ChartTooltip(),
  ],
)
```

Both lines start at the mean of the first seven readings. The SMA gives
each of the last seven rows equal weight. The EMA gives the newest reading
weight `2 / (7 + 1)`, so the new value is 25% of today's reading plus 75%
of yesterday's EMA. Both count rows in storage order, include off-screen
history and restart after a gap.

[Try the five-minute comparison](https://glynskyi.github.io/plot_twist/#/a37).
Change the response time at 12:15 from 72 to 240 ms. The EMA rises by 56 ms
and the SMA by 33.6 ms. Five minutes later the spike has left the SMA but
still affects the EMA.

<a href="https://glynskyi.github.io/plot_twist/#/a37"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a37.png" width="720" alt="At 12:15 latency jumps to 240 ms. The five-minute EMA rises to 136 ms and the SMA to 110 ms."></a>

The lines follow edits and new rows. To use the results elsewhere, keep
`ChartData.exponentialMovingAverage(readings, window: 7)` or
`ChartData.movingAverage(readings, window: 7)` in state. The read-only
result keeps the original x values. Dispose it when you stop using it.
A [JSON line](https://github.com/glynskyi/plot_twist/blob/main/doc/charts_from_json.md#examples)
accepts either `"exponentialMovingAverage": 7` or `"movingAverage": 7`.

## Bars, stacks and labels

Bars stand by default and lie with `direction: Axis.horizontal`. The data is
the same either way: the rows then run along the vertical scale and the
values along the horizontal one.

```dart
final List<ChartData> layers = ChartData.stacked(<ChartData>[online, retail]);

Chart(
  x: const LinearScale(range: FitDataRange(includeZero: true, padding: 0.1)),
  y: const BandScale(labels: <String>['Q1', 'Q2', 'Q3', 'Q4'], reversed: true),
  left: const <Widget>[ChartAxis()],
  top: const <Widget>[ChartLegend()],
  children: <Widget>[
    for (final (int i, String name) in <String>['Online', 'Retail'].indexed)
      BarSeries(
        data: layers[i],
        baseColumn: 1, // where the layer below ends
        direction: Axis.horizontal,
        label: name,
      ),
    // The size of every layer, written in its middle.
    ChartDataLabels(
      position: ChartDataLabelPosition.center,
      format: (ChartHit mark) => '${(mark.value - mark.base!).round()}',
    ),
    const ChartCrosshair(mode: ChartHitMode.nearestY), // picks a row
    const ChartTooltip(),
  ],
)
```

Put series side by side in a `BarGroup`. It shares the available space among
visible series. Here each bar is between 6 and 24 logical pixels wide, with
a 4-pixel gap between the two.

```dart
Chart(
  x: const BandScale(labels: <String>['Q1', 'Q2', 'Q3', 'Q4']),
  y: const LinearScale(range: FitDataRange(includeZero: true, padding: 0.1)),
  left: const <Widget>[ChartAxis()],
  bottom: const <Widget>[ChartAxis()],
  children: <Widget>[
    BarGroup(
      width: const BarWidth(min: 6, max: 24),
      gap: 4,
      children: <Widget>[
        BarSeries(data: online, label: 'Online'),
        BarSeries(data: retail, label: 'Retail'),
      ],
    ),
    const ChartCrosshair(),
    const ChartTooltip(), // Q2, and the value of each series
  ],
)
```

- A series without a `color` takes the next colour of the theme's palette.
- `ChartData.stacked` returns a store per layer with its top and its base.
  A `LineSeries` takes the same `baseColumn`, which makes a stacked area.
- For stacks beside each other, put the layers of each stack in a
  `ChartStack` and the stacks in a `BarGroup`.
- The tooltip begins with the date or the category. `ChartTooltip(title:)`
  writes a line of your own.
- The tooltip shows the size of each layer. In a `builder` of your own that
  is `hit.value - hit.base!`, because `hit.value` is the running total.
- `ChartLegend` lists the series that have a `label`. It reports taps and
  leaves it to your state which series is `visible`.
- `ChartDataLabels` labels every series, also one of your own. Above 250
  visible points it draws none.
- Around a series or a whole chart, `ChartAppear` grows the series in when
  they are first shown, under axes that stand still.
- `ChartReferenceLine.y(value)` draws a threshold or a target, with an
  optional label.

### Bar width in logical pixels

Use `BarSeries(data: sales, width: const BarWidth.fixed(12))` to keep each
bar 12 logical pixels wide as you zoom or resize the chart. For horizontal
bars and timelines the same setting controls the height.

Use `width: const BarWidth(max: 24)` to let bars shrink on a phone and stop
growing at 24 pixels on a wide screen. A fixed width or a minimum can make
bars overlap when many rows share a narrow plot.

Set `width` on a `BarGroup` to size each bar or stack in the group. The
group stays centred on the row, with the gap outside the bar width. Leave
`width` out for automatic sizing. The axis still fits the data using
`widthFactor` and `step`.

[Compare all three modes](https://glynskyi.github.io/plot_twist/#/a38).
Tap a bar to see its current width.

<a href="https://glynskyi.github.io/plot_twist/#/a38"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a38.png" width="720" alt="Daily bike rentals by members and day pass holders. Both bars are 24 logical pixels wide on Thursday."></a>

### 100% stacked bars and areas

Use `percent: true` to compare the mix of orders across months. The web
channel has 30 of 50 orders in January and 60 of 100 in February. Both
bars show 60%. Tap a month to see the counts alongside the percentages.

```dart
final ChartData online = ChartData.fromValues(<double>[30, 60, 10]);
final ChartData retail = ChartData.fromValues(<double>[20, 40, 30]);
final List<ChartData> shares = ChartData.stacked(<ChartData>[online, retail], percent: true);

Chart(
  x: const BandScale(labels: <String>['Jan', 'Feb', 'Mar']),
  y: const LinearScale(range: FixedRange(0, 100)),
  left: <Widget>[ChartAxis(format: (ChartTick tick) => '${tick.label}%')],
  bottom: const <Widget>[ChartAxis()],
  children: <Widget>[
    BarSeries(data: shares[0], baseColumn: 1, label: 'Web'),
    BarSeries(data: shares[1], baseColumn: 1, label: 'Store'),
    const ChartDataLabels(position: ChartDataLabelPosition.center),
    const ChartCrosshair(),
    const ChartTooltip(),
  ],
)
```

For **stacked areas**, replace each `BarSeries` with `LineSeries` and keep
`baseColumn: 1`. For horizontal bars, put the 0–100 scale along x as in the
[horizontal example](#bars-stacks-and-labels). In [JSON](#charts-from-json)
set `"stacked": "percent"`.

The inputs must have matching x values and non-negative, finite counts.
A gap (`double.nan`) contributes zero. A zero total leaves all layers at
zero. The result is a snapshot, so recalculate it when the inputs change.
`shares[0].shareAt(0)` and `hit.share` give the original `value` and the
layer's `percent`. The top and base remain in columns 0 and 1, and column 2
keeps the original count.

[Switch between bars and areas](https://glynskyi.github.io/plot_twist/#/a35)
and turn off **100%** to see how the totals changed.

<a href="https://glynskyi.github.io/plot_twist/#/a35"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a35.png" width="720" alt="Six 100% stacked bars show the web, app and store shares of each month’s orders. A tooltip shows counts and percentages."></a>

## Axis labels that fit

Twelve names under twelve bars have no room beside each other. An axis hides
the labels that would collide. With a `labelFit` it turns them, stands them
in rows or cuts them short instead.

```dart
Chart(
  // A band scale labels a band every 56 pixels; here every band has a tick.
  x: const BandScale(labels: teams, ticks: BandTicks(spacing: 1)),
  left: const <Widget>[ChartAxis()],
  bottom: const <Widget>[
    // Turned while they would collide, level again when they have room.
    ChartAxis(labelFit: ChartLabelFit.rotate()),
  ],
  children: <Widget>[BarSeries(data: closed), const ChartPanZoom()],
)
```

- `ChartLabelFit.rotate()` turns the labels by an eighth of a turn, or by
  the `angle` you give. `ChartLabelFit.stagger()` stands them in two rows,
  or more. `ChartLabelFit.shorten()` gives each label the room of its own
  tick: a longer one ends in an ellipsis, or wraps with `maxLines`.
- The axis decides while it lays its labels out, so the answer follows the
  size of the chart and the zoom level. It turns the labels at once, and
  lays them level again when they have room and the gesture has ended, so
  they do not flip back and forth during a zoom.
- `ChartAxis(labelRotation: -pi / 2)` turns the labels whatever room they
  have. The end of a turned label stands at its tick, and the axis grows as
  thick as the turned labels need.
- Whatever the choice, a label that still runs into another one is hidden.
  `labelSpacing` is the room two labels keep, measured along the axis.

## Histograms

Give `HistogramSeries` the observations in a value column. It groups them
on a linear x axis and draws a bar for the count in each interval. Here
the waits are in minutes. Two callers waited under five minutes, three
waited at least five but under ten, and two waited ten to fifteen.

```dart
final ChartData waits = ChartData.fromValues([10, 2, 15, 5, 6, 3, 5]);
final Chart histogram = Chart(
  left: const [ChartAxis()],
  bottom: const [ChartAxis()],
  children: [
    HistogramSeries(data: waits, binWidth: 5, label: 'Calls'),
    const ChartCrosshair(),
    const ChartTooltip(),
  ],
);
```

Use `binWidth: 5` for edges at multiples of five, or `bins: 8` for eight
equal intervals from the minimum to the maximum. Omit both to choose
the count automatically. Constant observations share one bin. Missing
and infinite values are ignored. The limit is 10,000 bins. A smaller
requested width grows when needed to stay within that limit.

The tooltip shows the interval and frequency. In `[5, 10)`, 5 is included
and 10 belongs to the next bin. The last interval includes both ends.
Read `hit.bin` in a custom tooltip. Outside a chart, use
`final counts = ChartData.histogram(waits, bins: 8)` and `counts.binAt(0)`.
The counts follow changes to `waits`. Dispose the counts when done.

[Change the interval and add calls](https://glynskyi.github.io/plot_twist/#/a40).

<a href="https://glynskyi.github.io/plot_twist/#/a40"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a40.png" width="720" alt="Histogram of 64 support calls, with 19 waits between 10 and 15 minutes."></a>

## Pie, gauge and radar

A `PolarChart` is a chart on a circle: its angle scale runs around the centre
and its radius scale from the centre outwards. The rest is as above. The
children are layers, and the legend, the tooltip, the data labels and the
animations are the same widgets.

```dart
// A doughnut with a total in its hole.
PolarChart(
  innerRadius: 0.6,
  bottom: const <Widget>[ChartLegend()],
  children: <Widget>[
    PieSeries(data: spending, labels: const <String>['Rent', 'Food', 'Fun'], gap: 2),
    const ChartDataLabels(position: ChartDataLabelPosition.center),
    const Center(child: Text('2,150')),
    const ChartCrosshair.point(), // follows the slice under the pointer
    const ChartTooltip(),
  ],
)

// A gauge: 72 of 100 on three quarters of a circle.
PolarChart(
  angle: const LinearScale(range: FixedRange(0, 100)),
  startAngle: 0.75 * math.pi,
  sweepAngle: 1.5 * math.pi,
  innerRadius: 0.8,
  children: <Widget>[
    const RadialBarSeries.value(72, track: true, cap: StrokeCap.round),
    const ChartPolarAxis.angle(inside: true),
  ],
)

// A radar chart: the categories around, the values outwards.
PolarChart(
  angle: const ChartScale.band(labels: <String>['Speed', 'Range', 'Comfort', 'Price']),
  radius: const LinearScale(range: FixedRange(0, 10)),
  margin: const EdgeInsets.symmetric(horizontal: 72, vertical: 42),
  children: <Widget>[
    const ChartPolarGrid(shape: ChartPolarGridShape.polygon),
    const ChartPolarAxis.angle(
      maxLabelWidth: 96,
      labelFit: ChartLabelFit.shorten(maxLines: 2),
    ),
    RadarSeries(data: modelA, label: 'Model A'),
    RadarSeries(data: modelB, label: 'Model B'),
  ],
)
```

- Angles are in radians and follow `Canvas.drawArc`: zero points to three
  o'clock and positive angles turn clockwise. A chart starts at twelve
  o'clock unless `startAngle` says otherwise.
- The slices of a `PieSeries` fill the whole sweep. On an angle scale with a
  fixed range they fill their share of it. `innerRadius` is the hole of a
  doughnut, `offsetOf` pulls a slice out, and with `labels` the legend shows
  one item per slice.
- A `RadialBarSeries` draws one ring per row of a `ChartData`.
  `RadialBarSeries.value(72)` is a ring for one number, with no data to
  keep: a progress ring. Give each ring a series of its own to get rings in
  different colours with a legend.
- A chart that turns less than a whole circle is laid out so that the part
  that is drawn fills the plot: a half-circle gauge is as wide as its plot.
- `ChartNeedle(value: …)` is the pointer of a gauge, and
  `ChartPolarPositioned` places any widget by an angle and a radius.
- `ChartAppear` with `ChartAppearEffect.reveal` draws a pie in around its
  centre. `AnimatedChartData` moves slices, bars and corners to new values.
- The polar series are painters on the public contract, like the Cartesian
  ones. In a painter of your own, `ChartPolar.resolve(view)` gives the
  centre, the radius and the pixel of every value.

### Adaptive radar labels

On a radar or rose chart, `maxLabelWidth` caps the width in logical pixels
and `ChartLabelFit.shorten(maxLines: 2)` lets a category name wrap. Set
`PolarChart.margin` to leave space around the circle. Labels face the
circle on the sides and centre above and below it. A name that still
doesn't fit ends in an ellipsis. Overlapping labels are skipped.

[Switch between one line and two](https://glynskyi.github.io/plot_twist/#/a39).

<a href="https://glynskyi.github.io/plot_twist/#/a39"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a39.png" width="720" alt="Radar chart with six two-line category names comparing two phones."></a>

### More polar charts

Labels on leader lines, a dial, progress rings and a rose chart are more
children of the same chart:

```dart
// A pie with its labels beside it, each joined to its slice by a line.
PolarChart(
  margin: const EdgeInsets.symmetric(horizontal: 72, vertical: 24), // room for the labels
  children: <Widget>[
    PieSeries(data: spending, labels: const <String>['Rent', 'Food', 'Fun']),
    ChartDataLabels(
      leader: const ChartLabelLeader(),
      format: (ChartHit mark) => '${mark.label}\n${mark.value.round()}',
    ),
  ],
)

// A dial: zones, a needle, and a drag or a tap that turns it.
PolarChart(
  angle: const LinearScale(range: FixedRange(0, 100)),
  startAngle: 0.75 * math.pi,
  sweepAngle: 1.5 * math.pi,
  innerRadius: 0.85,
  children: <Widget>[
    const ChartPolarZones(
      zones: <ChartPolarZone>[
        ChartPolarZone(0, 60, Color(0xFF59A14F)),
        ChartPolarZone(60, 85, Color(0xFFEDC948)),
        ChartPolarZone(85, 100, Color(0xFFE15759)),
      ],
    ),
    ChartNeedle(value: volume),
    ChartPolarDrag(
      value: volume,
      onChanged: (double value) => setState(() => volume = value),
    ),
  ],
)

// Progress rings: a number each.
PolarChart(
  angle: const LinearScale(range: FixedRange(0, 100)),
  radius: const ChartScale.band(),
  innerRadius: 0.4,
  children: const <Widget>[
    RadialBarSeries.value(64, at: 0, label: 'Exercise', track: true, cap: StrokeCap.round),
    RadialBarSeries.value(82, at: 1, label: 'Move', track: true, cap: StrokeCap.round),
  ],
)

// A rose chart: a bar for each category, around the centre.
PolarChart(
  angle: const ChartScale.band(labels: <String>['N', 'E', 'S', 'W']),
  children: <Widget>[
    const ChartPolarGrid(),
    RoseSeries(data: wind, gap: 2),
  ],
)
```

- `ChartDataLabels(leader: …)` puts the labels of a pie left and right of
  the circle and joins each to its slice. Labels that would cover each other
  move apart. The chart needs a `margin` wide enough for the texts.
- `ChartPolarZones` colours parts of the angle scale: the green, amber and
  red of a gauge.
- `ChartPolarDrag` reports the value at the angle of a drag or a tap, and
  stops at the ends of the scale. With `value:` a screen reader can raise
  and lower it. What shows the value is yours: a needle, a bar, or a widget
  in a `ChartPolarPositioned`.
- With a `duration`, a `RadialBarSeries.value` moves to a new number.
- A `RoseSeries` stands a bar per row around the centre. `baseColumn` and
  `ChartData.stacked` stack several of them, as with `BarSeries`.

## Candlesticks

`CandlestickSeries` reads four value columns of a `ChartData`: the open, high,
low and close.

```dart
class CandleChart extends StatelessWidget {
  const CandleChart({super.key, required this.candles});

  /// One row per candle, with four value columns: open, high, low, close.
  final ChartData candles;

  @override
  Widget build(BuildContext context) {
    return Chart(
      x: const .time(),
      y: const .linear(range: .fitVisible()),
      right: const <Widget>[ChartAxis()],
      bottom: const <Widget>[ChartAxis()],
      children: <Widget>[
        const ChartGrid(),
        CandlestickSeries(data: candles, label: 'ACME'),
        const ChartPanZoom(),
        const ChartCrosshair(),
        ChartTooltip(
          builder: (BuildContext context, List<ChartHit> hits) {
            final ChartCandle c = hits.first.datum! as ChartCandle;
            return Text('O ${c.open}  H ${c.high}  L ${c.low}  C ${c.close}');
          },
        ),
      ],
    );
  }
}
```

It is written on the same `ChartSeriesPainter` contract as a custom series, so
Y fits the lows and highs in view, the crosshair snaps to a candle, and every
hit carries the candle's four prices as a `ChartCandle`.

```dart
final ChartData candles = ChartData.from<Bar>(
  bars,
  x: (b) => b.time.chartValue,
  y: (b) => b.open,
  more: [(b) => b.high, (b) => b.low, (b) => b.close],
);
candles.setValue(candles.length - 1, price, column: 3); // the last candle is still trading
candles.addRow(time, <double>[open, high, low, close]); // the next candle opens
```

- A candle that closes at or above its open is drawn in `upColor`, any other
  in `downColor`. `style: CandleStyle.hollow` outlines the candles that close
  at or above their open, and `CandleStyle.ohlc` draws open-high-low-close
  bars.
- A body is `widthFactor` × `step` wide. `step` defaults to the smallest
  distance between the first rows, so a night or a weekend without rows does
  not widen the candles. On a time scale that gap stays empty. To close it,
  plot the candles against their row number and label the axis with dates, as
  the gallery's A26 demo does, or use a custom scale such as the one in A14
  that skips weekends.
- When there are more candles than pixels, each pixel column is drawn as one
  candle made of its rows: lowest low to highest high, coloured by the first
  open and the last close. A test checks this with 100,000 candles, and
  [Performance](#performance) has the frame times.

To overlay the average of the last 20 closes, add
`LineSeries(data: candles, column: 3, movingAverage: 20)` after the candles.
The [live demo](https://glynskyi.github.io/plot_twist/#/a26) shows the
average in the tooltip alongside the four prices and volume.

## Heatmaps

A `HeatmapSeries` reads a table: a row of the `ChartData` for each position
along x and a value column for each position along y. Each cell is coloured
by its value.

```dart
// One list per weekday, with a value for each hour.
final ChartData visits = ChartData.fromColumns(visitsByWeekday);

Chart(
  x: const BandScale(),
  y: const BandScale(labels: weekdays, reversed: true),
  left: const <Widget>[ChartAxis()],
  bottom: const <Widget>[ChartAxis(), ChartLegend()],
  children: <Widget>[
    HeatmapSeries(data: visits, labels: weekdays, steps: 5, gap: 2),
    const ChartDataLabels(position: ChartDataLabelPosition.center),
    const ChartCrosshair.point(), // picks the cell under the pointer
    const ChartTooltip(),
  ],
)
```

- The colours stand for the values from the lowest of the data to the
  highest, or from `min` to `max`. By default they are tints of the colour
  of the series; `colors` takes a list of your own, and `colorOf` decides
  for a single cell. With `steps` the values fall into bands of one colour
  each.
- A `ChartLegend` lists the colours with the values they stand for.
- A cell is a mark like a bar: `ChartCrosshair.point` and `ChartTooltip`
  show the one under the pointer, and `ChartDataLabels` writes each value in
  its cell, dark or light as the cell needs.
- A value of NaN leaves its cell out. With more rows than pixels, each pixel
  shows the highest value of the rows that share it.

`ChartData.calendar` lays days out in weeks, a row for each week and a value
column for each day of the week, and the same series draws a calendar:

```dart
Chart(
  x: const TimeScale(utc: true), // writes the months above the weeks
  y: const BandScale(labels: weekdays, reversed: true),
  left: const <Widget>[ChartAxis()],
  top: const <Widget>[ChartAxis()],
  children: <Widget>[
    HeatmapSeries(
      data: ChartData.calendar(commitsByDay),
      step: ChartData.millisecondsPerWeek,
      gap: 3,
      cornerRadius: 2,
    ),
  ],
)
```

`ChartData.calendarDay(hit.x, hit.y.round())` is the day of a cell, for a
tooltip.

## Treemaps

A `TreemapSeries` cuts the plot into a tile for each row of a `ChartData`, as
large as its value. With `groups` the tiles of a group lie together under its
name, and groups can be inside groups.

```dart
Chart(
  bottom: const <Widget>[ChartLegend()],
  children: <Widget>[
    TreemapSeries(
      data: ChartData.fromValues(<double>[for (final Stock s in stocks) s.worth]),
      labels: <String>[for (final Stock s in stocks) s.name],
      groups: <List<String>>[
        for (final Stock s in stocks) <String>[s.sector],
      ],
    ),
    const ChartCrosshair.point(), // picks the tile under the pointer
    const ChartTooltip(),
  ],
)
```

<a href="https://glynskyi.github.io/plot_twist/#/a31"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a31.png" width="720" alt="A treemap of 23 companies in six sectors, each tile sized by worth and coloured from red to green by the change of the day, with a tooltip on one tile"></a>

- The tiles of a group share a colour of the palette, and the legend lists
  the groups. With a `colorColumn` a tile is coloured by a value of its row
  instead, as a heatmap cell is: `colors`, `min`, `max` and `steps` work the
  same way.
- A tile writes its name and its value, as many lines as fit. A line that is
  too wide is cut short, and a tile too small for a line has none.
- The treemap covers the values from 0 to 1 on both scales, so `ChartPanZoom`
  zooms into it. The `datum` of a hit is a `ChartTreemapTile`, with the bounds
  of the tile and of its groups in data units:

```dart
final ChartTreemapTile tile = hit.datum! as ChartTreemapTile;
final ChartDataBounds sector = tile.groupBounds.first;
chart.x.animateTo(sector.x!.min, sector.x!.max);
chart.y.animateTo(sector.y!.min, sector.y!.max);
```

## Timelines

A timeline is bars that lie on a time scale, each from a start to an end.
Tasks with the same x share a row, as the tasks of one lane do, and a pointer
finds the bar it is on.

```dart
final ChartData plan = ChartData.from<Task>(
  tasks,
  x: (Task t) => t.lane.toDouble(),
  y: (Task t) => t.end.chartValue,
  more: <double Function(Task)>[(Task t) => t.start.chartValue],
);

Chart(
  x: const TimeScale(utc: true),
  y: const BandScale(labels: lanes, reversed: true),
  left: const <Widget>[ChartAxis()],
  bottom: const <Widget>[ChartAxis()],
  children: <Widget>[
    BarSeries(
      data: plan,
      baseColumn: 1, // the starts
      direction: Axis.horizontal,
      cornerRadius: 4,
      roundBase: true,
    ),
    ChartDataLabels(
      position: ChartDataLabelPosition.insideBase,
      overflow: ChartLabelOverflow.ellipsis,
      format: (ChartHit bar) => tasks[bar.index!].name,
    ),
    ChartReferenceLine.x(today.chartValue, label: const Text('Today')),
    const ChartPanZoom(),
  ],
)
```

<a href="https://glynskyi.github.io/plot_twist/#/a32"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a32.png" width="720" alt="A project plan of tasks in six lanes, grey when done, blue in progress and pale when planned, with a dashed line for today and a tooltip with the dates of a task"></a>

- `insideBase` puts a label at the start of its bar, and
  `ChartLabelOverflow.ellipsis` cuts a label that is wider than its bar
  instead of leaving it out.
- `roundBase` rounds the start of a bar as well as its end.
- To add task dependencies, draw connectors in a custom `ChartPaint` layer.
  Use [draggable handles](https://glynskyi.github.io/plot_twist/#/a17) to edit dates.

## Sparklines

A `Sparkline` is a small chart of a list of values, without axes, for a cell
of a table or a row of a list. It fills the box it is given.

```dart
Row(
  children: <Widget>[
    Expanded(child: Text(stock.name)),
    SizedBox(
      width: 96,
      height: 28,
      child: Sparkline(stock.lastMonth, fill: true, points: SparklinePoints.last),
    ),
    SizedBox(
      width: 64,
      height: 28,
      child: Sparkline.bars(stock.dailyChanges, color: green, negativeColor: red),
    ),
  ],
)
```

A sparkline has no gesture recognizer, ticker or layer of its own, so a list
of hundreds scrolls cheaply. For a tooltip or a second series, write the
`Chart`.

## Charts from JSON

[Edit a chart in the browser](https://glynskyi.github.io/plot_twist/#/a30)
and choose **Copy main.dart** to run it in a Flutter app with `plot_twist`.
The editor enables export when the description passes `ChartSpec.check`.

A `JsonChart` draws a chart from a description in JSON: what a language
model, a server or a file can write. It builds the same series and layers
you would write by hand.

```json
{
  "title": "Revenue by quarter",
  "categories": ["Q1", "Q2", "Q3", "Q4"],
  "y": {"prefix": "$", "suffix": "m"},
  "series": [
    {"type": "bar", "name": "2025", "data": [9, 11, 12, 15]},
    {"type": "bar", "name": "2026", "data": [12, 15, 14, 19]}
  ],
  "referenceLines": [{"y": 16, "label": "Target"}]
}
```

```dart
// `answer` is the JSON above: a string, or the map it decodes to.
SizedBox(height: 280, child: JsonChart(answer))
```

<a href="https://glynskyi.github.io/plot_twist/#/a30"><img src="https://raw.githubusercontent.com/glynskyi/plot_twist/main/doc/screenshots/a30.png" width="720" alt="The JSON above in an editor, and beside it the bar chart it describes, with a legend, a target line and a tooltip"></a>

- The fourteen series types are `line`, `area`, `bar`,
  `scatter`, `candlestick`, `heatmap`, `calendar`, `pie`, `radar`, `rose`,
  `gauge`, `treemap`, `timeline` and `histogram`. Defaults cover axes, a
  legend, a tooltip, a title, stacking, a second value axis, reference
  lines, colours.
- `ChartSpec.schema` is the JSON Schema of the format, with a description of
  every property, to give a model as the schema of a tool.
  `ChartSpec.strictSchema` is the same format for a mode that wants every
  property required.
- `ChartSpec.check` returns what is wrong with a description, each problem
  with its place: `categorys: unknown property; did you mean "categories"?`
  or `series[1].data[1]: expected a number or null, got the string "15"`.
- A `JsonChart` never throws for a description. It shows the problems in
  place of the chart, or what its `errorBuilder` returns.

```dart
final List<ChartSpecError> errors = ChartSpec.check(answer);
if (errors.isNotEmpty) {
  // One line for each problem, to send back to the model that wrote it.
  reply('This chart cannot be drawn:\n${errors.join('\n')}');
}
```

[doc/charts_from_json.md](https://github.com/glynskyi/plot_twist/blob/main/doc/charts_from_json.md) has the whole format with
an example of each chart, the steps for a language model, and a catalog item
for [GenUI](https://pub.dev/packages/genui).

## Languages and right to left

A `ChartLocale` above charts writes their numbers and dates: tick labels, the
default tooltip, data labels, legends and the charts of a `JsonChart`. It
takes two functions, so the formatters of the `intl` package fit:

```dart
ChartLocale(
  data: ChartLocaleData(
    number: (double value, int decimals) =>
        NumberFormat.decimalPatternDigits(locale: tag, decimalDigits: decimals).format(value),
    date: (DateTime time, String pattern) => DateFormat(pattern, tag).format(time),
  ),
  child: app,
)
```

`pattern` is a skeleton such as `yMMMd` or `jm`, which `DateFormat`
understands once `initializeDateFormatting` has loaded the language. Without
the `intl` package, `ChartLocaleData.symbols` sets the separators and the
names of the months and weekdays. A `format` given to an axis or a series
still wins.

Without a `ChartLocale`, dates are in English and numbers have commas from
10,000 on: `2026` stays as it is, and `12500` is written `12,500`.
`ChartLocaleData.symbols()` writes numbers without separators.

Under a right-to-left `Directionality`, as in an app in Arabic or Hebrew, a
`Chart` mirrors: horizontal scales run from the right, the docks on the left
and the right change sides, and gestures, tooltips and widgets placed by a
value follow. `Chart(textDirection: TextDirection.ltr)` keeps one chart as it
is. A `PolarChart` keeps its circle and changes the sides of its docks.

`ChartThemeData.fromColors` makes a theme from the colours of a design
system. From a Material theme:

```dart
ChartThemeData chartThemeOf(ThemeData theme) {
  final ColorScheme scheme = theme.colorScheme;
  return ChartThemeData.fromColors(
    foreground: scheme.onSurface,
    labelColor: scheme.onSurfaceVariant,
    axisColor: scheme.outline,
    gridColor: scheme.outlineVariant,
    seed: scheme.primary, // the series get colours that start from it
    tooltipColor: scheme.inverseSurface,
    tooltipForeground: scheme.onInverseSurface,
    textStyle: theme.textTheme.bodySmall,
  );
}
```

Put the result in a `ChartTheme` above your charts. The package itself does
not import Material.

## Performance

These numbers come from `example/test_driver/perf_test.dart`, run in profile
mode on macOS on a MacBook Air with an Apple M4. Both the Mac and phone
measurements of A26 predate the moving average overlay. The figures are the
90th percentile of UI-thread frame time and raster time:

| Scenario | Frames | Build p90 | Raster p90 | Missed frames |
|---|---|---|---|---|
| A10: wheel-zooming a 1,000,000-point line in and out | 120 | 2.2 ms | 1.3 ms | 0 |
| A10: panning about 160,000 visible points | 260 | 2.2 ms | 1.5 ms | 0 |
| A15: live ECG, 250 samples/s, following | 349 | 0.8 ms | 1.3 ms | 0 |
| A26: wheel-zooming 5,000 live candles with volume out and in | 80 | 2.7 ms | 1.7 ms | 0 |
| 100,000 candles: wheel-zooming in and out | 120 | 1.9 ms | 1.3 ms | 0 |
| 100,000 candles: panning about 16,000 visible candles | 305 | 1.9 ms | 1.5 ms | 0 |

The last three rows come from a separate run with the app window in the
background. For comparison, A10 wheel zoom in that run took 2.7 ms to build
and 1.7 ms to rasterize at p90. The driver includes the 100,000-candle chart.

### On a phone

The same driver ran on a Google Pixel 6a with Android 17 Beta and Flutter
3.50.0 in profile mode. The app fills the 60 Hz screen in portrait.
The figures are the median of five runs, and the missed frames are the fewest
and the most in one run. A frame is missed when building or rasterizing it
takes more than 16 ms:

| Scenario | Frames | Build p90 | Raster p90 | Missed frames |
|---|---|---|---|---|
| A10: wheel-zooming a 1,000,000-point line in and out | 118 | 9.5 ms | 9.0 ms | 0 to 2 |
| A10: panning about 160,000 visible points | 291 | 10.1 ms | 9.5 ms | 2 to 6 |
| A15: live ECG, 250 samples/s, following | 358 | 5.6 ms | 7.3 ms | 0 |
| A26: wheel-zooming 5,000 live candles with volume out and in | 77 | 15.4 ms | 8.9 ms | 2 to 7 |
| 100,000 candles: wheel-zooming in and out | 116 | 10.0 ms | 6.4 ms | 1 to 4 |
| 100,000 candles: panning about 16,000 visible candles | 310 | 9.0 ms | 6.4 ms | 0 to 4 |

The wheel and the finger are simulated inside the app. The Mac figures come
from an earlier version, which spent more time on dense lines.

## Example gallery

`example/` contains one small demo per aspect that chart libraries are judged
on, and [runs in the browser](https://glynskyi.github.io/plot_twist/); every
demo has its own link, such as
[`#/a10`](https://glynskyi.github.io/plot_twist/#/a10). Each demo is a single
file that uses only the public API. Their sizes are
counted in non-blank, non-comment lines after `dart format` at 100 columns,
and a test fails if any demo goes over 120 lines.

| | Aspect | Lines | | Aspect | Lines |
|---|---|---|---|---|---|
| A1 | Viewport controller | 76 | A21 | Pie, gauge and radar | 113 |
| A2 | 2D pan and zoom | 54 | A22 | Data-driven styling | 86 |
| A3 | Edge-crossing marker | 90 | A23 | Navigator by composition | 90 |
| A4 | Widgets as tooltips | 93 | A24 | Many small charts | 57 |
| A5 | Infinite history | 86 | A25 | Export to PNG | 85 |
| A6 | Lazy widget markers | 82 | A26 | Candlesticks | 117 |
| A7 | Widgets as axis labels | 82 | A27 | Dials, rings and a rose chart | 113 |
| A8 | Custom series | 99 | A28 | Axis labels that fit | 79 |
| A9 | Gestures that coexist | 113 | A29 | Heatmaps | 108 |
| A10 | One million points | 66 | A30 | A chart from JSON | 120 |
| A11 | Mixed series, two Y axes | 87 | A31 | Treemap | 117 |
| A12 | Crosshair as shared state | 94 | A32 | Timeline | 116 |
| A13 | Auto-fit Y | 61 | A33 | Locale and right to left | 118 |
| A14 | Pluggable scales | 86 | A34 | Nearest point | 118 |
| A15 | Live data | 85 | A35 | 100% stacked bars and areas | 102 |
| A16 | Linked charts | 82 | A36 | Target bands | 120 |
| A17 | Editable annotations | 106 | A37 | Exponential moving average | 97 |
| A18 | Accessibility | 95 | A38 | Bar width in pixels | 105 |
| A19 | Animated transitions | 78 | A39 | Adaptive radar labels | 89 |
| A20 | Legend outside the chart | 68 | A40 | Histogram | 86 |

```sh
cd example
flutter run -d macos   # or -d chrome
```

[doc/aspects.md](https://github.com/glynskyi/plot_twist/blob/main/doc/aspects.md) explains why each aspect matters, with the
problems app developers report, and shows how each one is met.

## License

[MIT](https://github.com/glynskyi/plot_twist/blob/main/LICENSE)
