# Flutter chart recipes

[Run the first line chart](../README.md#quick-start) or
[open the gallery](https://glynskyi.github.io/plot_twist/).
Each recipe links to a working example and its Dart source.
All examples import the [public API](https://pub.dev/documentation/plot_twist/latest/plot_twist/).

## Choose a chart

Use `Chart` to share axes and widgets across series. Use `PolarChart` for
circular layouts and `Sparkline` for a single trend without axes.

| Live example | What to use | Source |
|---|---|---|
| [Pick the closest point on a gradient area chart](https://glynskyi.github.io/plot_twist/#/a34) | `LineSeries`, `ChartHitMode.nearest` and `ChartTooltip` | [Dart](../example/lib/demos/a34_nearest_point.dart) |
| [Compare counts and shares in 100% stacked bars and areas](https://glynskyi.github.io/plot_twist/#/a35) | `ChartData.stacked(layers, percent: true)`, `BarSeries` and `LineSeries` | [Dart](../example/lib/demos/a35_percent_stack.dart) |
| [Shade a temperature target and the hours the fan ran](https://glynskyi.github.io/plot_twist/#/a36) | `ChartReferenceBand.y` for the target and `ChartReferenceBand.x` for the time interval | [Dart](../example/lib/demos/a36_target_bands.dart) |
| [Compare exponential and simple moving averages](https://glynskyi.github.io/plot_twist/#/a37) | Two lines on the same data with `exponentialMovingAverage` and `movingAverage` | [Dart](../example/lib/demos/a37_moving_averages.dart) |
| [Control bar width while zooming](https://glynskyi.github.io/plot_twist/#/a38) | `BarGroup` with `BarWidth.fixed(10)` or `BarWidth(max: 24)` | [Dart](../example/lib/demos/a38_bar_width.dart) |
| [Wrap long radar and rose labels](https://glynskyi.github.io/plot_twist/#/a39) | `ChartPolarAxis.angle` with `ChartLabelFit.shorten` and `maxLabelWidth` | [Dart](../example/lib/demos/a39_radar_labels.dart) |
| [Count wait times in equal intervals](https://glynskyi.github.io/plot_twist/#/a40) | `HistogramSeries`, `binWidth` and `ChartHit.bin` | [Dart](../example/lib/demos/a40_histogram.dart) |
| [Plot rain and temperature together](https://glynskyi.github.io/plot_twist/#/a11) | `BarSeries` and `LineSeries` with separate Y scales | [Dart](../example/lib/demos/a11_weather_combo.dart) |
| [Plot a 20-day moving average over live candles](https://glynskyi.github.io/plot_twist/#/a26) | `CandlestickSeries` and `LineSeries` with `column: 3, movingAverage: 20` | [Dart](../example/lib/demos/a26_candlesticks.dart) |
| [Explore a scatter plot in two dimensions](https://glynskyi.github.io/plot_twist/#/a2) | `ScatterSeries` and `ChartPanZoom` with `panY` and `zoomY` | [Dart](../example/lib/demos/a02_star_map.dart) |
| [Compare shares, progress and categories](https://glynskyi.github.io/plot_twist/#/a21) | `PieSeries`, `RadialBarSeries` and `RadarSeries` | [Dart](../example/lib/demos/a21_polar.dart) |
| [Build a draggable dial, progress rings or a rose chart](https://glynskyi.github.io/plot_twist/#/a27) | `ChartPolarDrag`, `RadialBarSeries.value` and `RoseSeries` | [Dart](../example/lib/demos/a27_dials.dart) |
| [Show activity by hour or on a calendar](https://glynskyi.github.io/plot_twist/#/a29) | `HeatmapSeries` and `ChartData.calendar` | [Dart](../example/lib/demos/a29_heatmaps.dart) |
| [Zoom into groups of a treemap](https://glynskyi.github.io/plot_twist/#/a31) | `TreemapSeries` and `ChartTreemapTile` | [Dart](../example/lib/demos/a31_treemap.dart) |
| [Show project tasks on a timeline](https://glynskyi.github.io/plot_twist/#/a32) | Horizontal `BarSeries` with a start column and an end column | [Dart](../example/lib/demos/a32_timeline.dart) |
| [Show trends in 500 list rows](https://glynskyi.github.io/plot_twist/#/a24) | `Sparkline` and `Sparkline.bars` | [Dart](../example/lib/demos/a24_sparklines.dart) |
| [Draw a chart from JSON and copy main.dart](https://glynskyi.github.io/plot_twist/#/a30) | `JsonChart` and `ChartSpec.check` with the [JSON format](charts_from_json.md) | [Dart](../example/lib/demos/a30_json_chart.dart) |

## Work with time series and large datasets

Keep `ChartData` in state. Use `addAll` for batches of new samples and
`prependAll` to load older history. A time axis expects milliseconds since
the Unix epoch. Use `date.chartValue` to convert a `DateTime`.

| Live example | What to use | Source |
|---|---|---|
| [Follow a real-time data stream](https://glynskyi.github.io/plot_twist/#/a15) | `ChartRangePolicy.follow` and `ChartData.removeFirst` | [Dart](../example/lib/demos/a15_live.dart) |
| [Load history as the user pans back](https://glynskyi.github.io/plot_twist/#/a5) | `ChartLoader` and `ChartData.prependAll` | [Dart](../example/lib/demos/a05_infinite_history.dart) |
| [Pan and zoom a million points](https://glynskyi.github.io/plot_twist/#/a10) | `LineSeries` with data sorted by X | [Dart](../example/lib/demos/a10_million_points.dart) |
| [Fit the Y axis to visible values](https://glynskyi.github.io/plot_twist/#/a13) | `ChartRangePolicy.fitVisible` | [Dart](../example/lib/demos/a13_auto_fit.dart) |
| [Read or animate the visible window](https://glynskyi.github.io/plot_twist/#/a1) | `ChartController` and `ChartScaleController` | [Dart](../example/lib/demos/a01_viewport_inspector.dart) |
| [Link three charts with a shared crosshair](https://glynskyi.github.io/plot_twist/#/a16) | A shared X controller, focus and `ChartGutterGroup` | [Dart](../example/lib/demos/a16_linked_panes.dart) |
| [Drag a range selector below a chart](https://glynskyi.github.io/plot_twist/#/a23) | A second chart and `ChartPositioned.span` | [Dart](../example/lib/demos/a23_navigator.dart) |
| [Switch between linear, log and custom scales](https://glynskyi.github.io/plot_twist/#/a14) | `ChartScale` and `ChartTicks` | [Dart](../example/lib/demos/a14_scales.dart) |

## Add interaction

Chart children use the same coordinates as your series. Place a widget
at a data point with `ChartPositioned` or build only the visible children
with `ChartLayoutBuilder`.

| Live example | What to use | Source |
|---|---|---|
| [Use a widget as a tooltip](https://glynskyi.github.io/plot_twist/#/a4) | `ChartTooltip.builder` | [Dart](../example/lib/demos/a04_rich_tooltip.dart) |
| [Mark where a line crosses the Y axis](https://glynskyi.github.io/plot_twist/#/a3) | `ChartPositioned.resolve` and `ChartAxisMarker` | [Dart](../example/lib/demos/a03_edge_crossing.dart) |
| [Load photo markers as they become visible](https://glynskyi.github.io/plot_twist/#/a6) | `ChartLayoutBuilder` and `ChartPositioned` | [Dart](../example/lib/demos/a06_photo_pins.dart) |
| [Pan inside a scrollable page](https://glynskyi.github.io/plot_twist/#/a9) | `ChartPanZoom` and `ChartGestureDetector` | [Dart](../example/lib/demos/a09_coexistence.dart) |
| [Synchronize a table with the crosshair](https://glynskyi.github.io/plot_twist/#/a12) | `ChartController.focus` and `ChartCrosshairBadge` | [Dart](../example/lib/demos/a12_crosshair.dart) |
| [Edit annotations by dragging handles](https://glynskyi.github.io/plot_twist/#/a17) | `ChartReferenceLine` and `ChartGestureShield` | [Dart](../example/lib/demos/a17_annotations.dart) |
| [Provide keyboard navigation and screen reader labels](https://glynskyi.github.io/plot_twist/#/a18) | `Chart.semanticLabel` and `Semantics` for visible bars | [Dart](../example/lib/demos/a18_accessibility.dart) |
| [Toggle series from an external legend](https://glynskyi.github.io/plot_twist/#/a20) | `ChartController.series` and `ChartLegend` | [Dart](../example/lib/demos/a20_legend.dart) |

## Adapt a chart to your app

Share typography and colours with `ChartTheme`. Use `ChartLocale` to
format numbers and dates across a dashboard.

| Live example | What to use | Source |
|---|---|---|
| [Put widgets on axis ticks](https://glynskyi.github.io/plot_twist/#/a7) | `ChartAxis.labelBuilder` | [Dart](../example/lib/demos/a07_widget_axis.dart) |
| [Fit long labels on small screens](https://glynskyi.github.io/plot_twist/#/a28) | `ChartLabelFit` and `ChartAxis.labelRotation` | [Dart](../example/lib/demos/a28_axis_labels.dart) |
| [Animate changes to bars](https://glynskyi.github.io/plot_twist/#/a19) | `AnimatedChartData` and `ChartDataLabels` | [Dart](../example/lib/demos/a19_transitions.dart) |
| [Colour a line by its values](https://glynskyi.github.io/plot_twist/#/a22) | `LineSeries.shader` | [Dart](../example/lib/demos/a22_styling.dart) |
| [Localize numbers, dates and reading direction](https://glynskyi.github.io/plot_twist/#/a33) | `ChartLocale`, `Directionality` and `ChartThemeData.fromColors` | [Dart](../example/lib/demos/a33_locale.dart) |
| [Export a chart and its widgets as a PNG](https://glynskyi.github.io/plot_twist/#/a25) | `RepaintBoundary` and `RenderRepaintBoundary.toImage` | [Dart](../example/lib/demos/a25_export.dart) |
| [Write a custom series with hit testing](https://glynskyi.github.io/plot_twist/#/a8) | `ChartSeriesPainter` and `ChartPaint` | [Dart](../example/lib/demos/a08_custom_series.dart) |

## Further reading

- Port an existing chart from [fl_chart](coming_from_fl_chart.md) or
  [charts_flutter](coming_from_charts_flutter.md).
- Read about the [rendering architecture](architecture.md) and
  [design of the 40 demos](aspects.md).
