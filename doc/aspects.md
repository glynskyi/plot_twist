# The 40 aspects

This is the list of things a Flutter chart library is judged on, why each one
matters, and how plot_twist meets it. Each aspect has one demo in
`example/lib/demos/`.

## How the list was made

The aspects were collected from three kinds of source:

- the source code of widely used Flutter chart packages;
- the issue trackers of chart libraries for Flutter and other platforms;
- the APIs of libraries that solve a given problem well.

Each "Why it matters" section describes the problems app developers report,
and, where one exists, the approach that solves them.

The aspects are ranked. A1 to A14 are things a general-purpose chart package
must do, A15 to A21 are things it should do, and A22 to A25 are nice to have.

A26 through A33 cover candlesticks, circular charts, label layout, heatmaps,
JSON, treemaps, project timelines and localization. These demos draw on
use cases from Flutter chart packages, requests for better axis labels and
the way Flutter handles numbers, dates and text direction. A34 covers
selecting a sample by distance on screen. A35 compares proportions across
groups of different sizes. A36 shows target ranges and time intervals.
A37 compares simple and exponential moving averages. A38 shows how a
group of bars responds to zooming with fixed and automatic widths.
A39 fits long labels around a radar or rose chart. A40 groups a live
sample into equal intervals.

## What "easy" means here

A demo counts as proof only if it follows three rules, which a test in
`example/test/demos_test.dart` enforces:

1. It is one file.
2. It imports only `package:plot_twist/plot_twist.dart`, Flutter and the
   example's shared helpers (fake data, a pill widget, a shimmer). Nothing
   under `package:plot_twist/src/`. A33 imports the `intl` package as well,
   for the numbers and dates of a language, as an app does.
3. It has at most 120 lines that are neither blank nor comments, after
   `dart format` at 100 columns.

The 40 demos have 3,719 such lines in total, 93 on average.

## Summary

| # | Aspect | Priority | Demo file | Lines | Main API used |
|---|---|---|---|---|---|
| A1 | Viewport controller | must | `a01_viewport_inspector.dart` | 76 | `ChartController`, `ChartScaleController` |
| A2 | 2D pan and zoom | must | `a02_star_map.dart` | 54 | `ChartPanZoom`, `ChartCrosshair(mode:)` |
| A3 | Mixed-anchor, derived overlays | must | `a03_edge_crossing.dart` | 90 | `ChartPositioned.resolve`, `ChartAxisMarker` |
| A4 | Widgets as tooltips | must | `a04_rich_tooltip.dart` | 93 | `ChartTooltip`, `ChartCrosshair` |
| A5 | Lazy history | must | `a05_infinite_history.dart` | 86 | `ChartLoader`, `ChartData.prependAll`, `ChartLimits` |
| A6 | Lazy widget markers | must | `a06_photo_pins.dart` | 82 | `ChartLayoutBuilder`, `ChartPositioned` |
| A7 | Widgets as axis labels | must | `a07_widget_axis.dart` | 82 | `ChartAxis.labelBuilder` |
| A8 | Custom series | must | `a08_custom_series.dart` | 99 | `ChartSeriesPainter`, `ChartPaint` |
| A9 | Custom interactions, coexisting gestures | must | `a09_coexistence.dart` | 113 | `ChartGestureDetector`, `ChartPanZoom` |
| A10 | Large data | must | `a10_million_points.dart` | 66 | `ChartData`, `LineSeries` |
| A11 | Mixed series, several Y axes | must | `a11_weather_combo.dart` | 87 | `Chart.yScales`, `yScale:`, `ChartAppear` |
| A12 | Crosshair as shared state | must | `a12_crosshair.dart` | 94 | `ChartController.focus`, `ChartCrosshairBadge` |
| A13 | Y auto-fit | must | `a13_auto_fit.dart` | 61 | `ChartRangePolicy.fitVisible` |
| A14 | Pluggable scales | must | `a14_scales.dart` | 86 | `ChartScale`, `ChartTicks` |
| A15 | Live data | should | `a15_live.dart` | 85 | `ChartRangePolicy.follow`, `ChartData.addAll` |
| A16 | Linked charts | should | `a16_linked_panes.dart` | 82 | shared `ChartScaleController`, `ChartGutterGroup` |
| A17 | Editable annotations | should | `a17_annotations.dart` | 106 | `ChartReferenceLine`, `ChartPainter`, `ChartGestureShield` |
| A18 | Accessibility | should | `a18_accessibility.dart` | 95 | `Chart.semanticLabel`, `ChartLayoutBuilder` |
| A19 | Animated transitions | should | `a19_transitions.dart` | 78 | `AnimatedChartData`, `BarSeries(direction:)`, `ChartDataLabels` |
| A20 | Legend outside the chart | should | `a20_legend.dart` | 68 | `ChartLegend`, `ChartController.series` |
| A21 | Pie, gauge and radar | should | `a21_polar.dart` | 113 | `PolarChart`, `PieSeries`, `RadialBarSeries`, `RadarSeries`, `ChartDataLabels(leader:)` |
| A22 | Data-driven styling | nice | `a22_styling.dart` | 86 | `LineSeries.shader`, `ChartTheme` |
| A23 | Navigator by composition | nice | `a23_navigator.dart` | 90 | `ChartPositioned.span`, `panBy` |
| A24 | Many small charts | nice | `a24_sparklines.dart` | 57 | `Sparkline`, `Sparkline.bars` |
| A25 | Export | nice | `a25_export.dart` | 85 | `RepaintBoundary.toImage` |
| A26 | Candlesticks | should | `a26_candlesticks.dart` | 117 | `CandlestickSeries`, `ChartCandle`, `LineSeries.movingAverage` |
| A27 | Dials, rings and a rose chart | should | `a27_dials.dart` | 113 | `ChartPolarZones`, `ChartPolarDrag`, `RadialBarSeries.value`, `RoseSeries` |
| A28 | Axis labels that fit | should | `a28_axis_labels.dart` | 79 | `ChartAxis.labelFit`, `ChartLabelFit`, `ChartAxis.labelRotation` |
| A29 | Heatmaps | should | `a29_heatmaps.dart` | 108 | `HeatmapSeries`, `ChartData.fromColumns`, `ChartData.calendar` |
| A30 | A chart from JSON | nice | `a30_json_chart.dart` | 120 | `JsonChart`, `ChartSpec`, `ChartSpecError` |
| A31 | Treemap | should | `a31_treemap.dart` | 117 | `TreemapSeries`, `ChartTreemapTile` |
| A32 | Timeline | nice | `a32_timeline.dart` | 116 | `BarSeries(baseColumn:, roundBase:)`, `ChartDataLabelPosition.insideBase`, `ChartLabelOverflow` |
| A33 | Locale, right to left and theme | should | `a33_locale.dart` | 118 | `ChartLocale`, `Chart.textDirection`, `ChartThemeData.fromColors` |
| A34 | Nearest point on an area chart | should | `a34_nearest_point.dart` | 118 | `LineSeries`, `ChartHitMode.nearest`, `ChartTooltip` |
| A35 | 100% stacked bars and areas | should | `a35_percent_stack.dart` | 102 | `ChartData.stacked`, `BarSeries`, `LineSeries`, `ChartHit.share` |
| A36 | Target bands | should | `a36_target_bands.dart` | 120 | `ChartReferenceBand.x`, `ChartReferenceBand.y` |
| A37 | Exponential moving average | should | `a37_moving_averages.dart` | 97 | `LineSeries.exponentialMovingAverage`, `LineSeries.movingAverage` |
| A38 | Bar width in pixels | should | `a38_bar_width.dart` | 105 | `BarWidth`, `BarGroup.width`, `BarSeries.width` |
| A39 | Adaptive radar labels | should | `a39_radar_labels.dart` | 89 | `ChartPolarAxis.angle`, `ChartLabelFit.shorten` |
| A40 | Histogram | should | `a40_histogram.dart` | 86 | `HistogramSeries`, `ChartData.histogram`, `ChartHit.bin` |

---

## A1. Viewport controller

**What it is.** The visible window is a range per scale in data units. App
code can read it, set it, animate it and listen to it.

**Why it matters.**

- After a zoom or pan, the app cannot find out which X range is on screen, so
  it cannot load data for that range, show it in a label or move another
  widget with it.
- When the viewport is a pixel-space transform matrix, every conversion to
  data units is app code. If the chart also calls `setState` on every
  transform tick, panning rebuilds widgets every frame.
- When the range callback and the range controller are separate features,
  they can conflict: binding the visible range to a controller turns off zoom
  and pan.
- The approach that works is a visible-range change event in data units and a
  scroll position the app can bind both ways.

**In plot_twist.** A `ChartController` holds one `ChartScaleController` per
scale. Each is a `Listenable` with `min`, `max`, `range`, `isAuto`, `jumpTo`,
`panBy`, `zoomBy`, `animateTo` and `resetToAuto`. A change causes layout and
paint in the chart. It does not rebuild the chart's widgets.

**Demo.** A live readout of both ranges, a `RangeSlider` bound both ways to
the X window, an animated "Zoom to Q3" button and "Show all".

## A2. 2D pan and zoom

**What it is.** Dragging pans X and Y together. Pinch, wheel and trackpad
zoom. Dragging an axis stretches that scale only. Flings have inertia, limits
apply, and a double tap resets.

**Why it matters.**

- A chart longer than the screen that the user can scroll along X is one of
  the most requested chart features.
- When zoom is a scale factor that must be at least 1, the user cannot zoom
  out past the declared range or pan outside it.
- When every part of pan and zoom is off by default and is switched on mode by
  mode, a plain "drag to move, pinch to zoom" chart takes configuration.

**In plot_twist.** `ChartPanZoom` is one behavior with a flag per dimension
(`panX`, `panY`, `zoomX`, `zoomY`) and options for the wheel, inertia, axis
drag, double-tap reset and anisotropic pinch. Gestures become deltas in scale
space, so they also work on log and time scales. Limits come from the scale's
`ChartLimits`. A scale without any keeps the user near the data: a pan stops
when half of the axis is empty, and zooming out stops at ten times the data.
`jumpTo` and `animateTo` can show any window.

**Demo.** A 50,000-point scatter. The whole feature is
`const ChartPanZoom(panY: true, zoomY: true)`. Hovering picks the star nearest
to the pointer in both dimensions, with `ChartCrosshair(mode: .nearest)`; the
tooltip then shows that one point.

## A3. Mixed-anchor, derived overlays

**What it is.** An overlay whose X and Y anchors are chosen independently (a
data value, a fraction of the plot, or pixels from an edge), or derived from
live chart state. The canonical case is a dot where the line crosses the Y
axis, which stays on the axis while the chart scrolls, with a value pill in
the axis gutter.

**Why it matters.**

- When an annotation has one coordinate unit for both dimensions, this case
  means converting pixels to data by hand, interpolating the line in a
  range-changed callback and calling `setState`.
- Without an overlay API, the app inverts the chart's transform itself and
  stacks widgets over the chart.
- The approach that works is to choose the reference frame for X and Y
  separately, to recompute positions from the current view on every redraw,
  and to allow drawing over the axes.

**In plot_twist.**

- `ChartPositioned(x: …, y: …)` takes a `ChartAnchor` per dimension:
  `.value(v)`, `.fraction(f)`, `.pixels(px)`, `.fromEnd(px)`, or `.start`,
  `.center` and `.end`.
- `ChartPositioned.resolve(position: (view) => …)` computes the position from
  the current `ChartView` during layout.
- `controller.seriesById(id)?.valueAt(x)` reads the drawn curve.
- `overflow: .visible` lets the widget paint outside the plot, over the axis
  line.
- `ChartAxisMarker` pins a widget to a value inside an axis gutter.

**Demo.** The dot, a value pill in the left gutter, an arrow that replaces the
dot when the crossing is above or below the window, and a last-value pill on
the right axis. The research's version also had an arrow pointing to an
off-screen selected point; the demo leaves that out.

## A4. Widgets as tooltips

**What it is.** A tooltip is any widget. It is anchored to a data point, flips
at the edges, follows its point during a pan, can hold working controls, and
can leave the chart.

**Why it matters.**

- When a tooltip item accepts only text and styled text spans, it cannot show
  an icon, an image or a layout of its own. Requests for widget tooltips stay
  open for years.
- Users want working controls in a tooltip, such as a button that opens the
  details of the hovered point.
- The approach that works is a tooltip builder that returns a widget.

**In plot_twist.** `ChartTooltip(builder: (context, hits) => …)` returns a
widget. `interactive: true` lets it receive pointer events. `overlay: true`
shows it in the app's `Overlay`, where it is never clipped by the chart and
still tracks its anchor in the same frame. A tap pins the focus.
`ChartCrosshair(tap: true)` also takes the click of a mouse and a tap that a
widget around the chart would handle.

**Demo.** A card with an avatar, a small chart and a button that opens a
snackbar, plus a switch for overlay mode.

## A5. Lazy history

**What it is.** When the window nears the loaded edge, the app is asked for
more. A placeholder covers what has not arrived. Prepending rows never moves
the view. The user can scroll into a range that exists but is not loaded.

**Why it matters.**

- Users want older data to load as they scroll back, as in a price chart.
  Without an API for it, and with zoom limited to the declared range, they
  cannot even pan past the first loaded point to trigger a load.
- When new data replaces the data source, the zoom position is not
  recalculated, so the view jumps.
- The approach that works keeps the viewport where it was when history is
  prepended, and shows a placeholder while more data loads.

**In plot_twist.**

- The window is stored in data space, so prepending cannot move it.
  `ChartData.prependAll` keeps row ordinals stable.
- `ChartLimits(min: …, max: …)` is the range the user may scroll in. It is
  separate from what is loaded. Without it the user gets up to half a window
  past the loaded edge.
- `ChartLoader(data: …, onLoadBefore: …, onLoadAfter: …)` calls back when the
  window comes within half its own width of the loaded edge (`prefetch`).
  Loading never blocks scrolling.
- The placeholder is `ChartPositioned.span(x1: …, x2: …, child: Shimmer())`.

**Demo.** Twenty years of daily values behind a fake API (300 ms per page of
200). A page counter shows the loading. Only loading older data is shown,
although `onLoadAfter` exists.

## A6. Lazy widget markers

**What it is.** Widgets per data point (pins, chips, photos) that exist only
while their data is visible.

**Why it matters.**

- Users want a widget at a data point, such as a photo or a chip. When point
  markers accept only a painter, the app has to draw these by hand or stack
  widgets over the chart and position them itself.
- The approach that works is a builder that returns a widget per point.

**In plot_twist.** `ChartLayoutBuilder<T>(selector: (view) => …, builder: …)`
runs its builder only when the selected value changes. Select the range of
visible indices and return a `ChartStack` of keyed `ChartPositioned` widgets.
While the chart is merely panned, the builder does not run.

**Demo.** Forty photo pins on a 2,000-point profile, with a counter of how
many pin widgets exist. Each pin has an ordinary Material `Tooltip`. Collision
avoidance between markers is not part of the package.

## A7. Widgets as axis labels

**What it is.** Tick labels are widgets. The axis sizes itself from them.
Labels slide during a pan instead of being rebuilt.

**Why it matters.**

- A label builder that returns a widget is only half the job. If the gutter's
  size must be set by hand, longer labels are cut off or overlap, and if
  panning rebuilds the label widgets every frame, panning is slow.
- A label formatter that returns only text and a style cannot show an icon or
  a two-line label.

**In plot_twist.** `ChartAxis` is a widget in a side slot of the chart. The
chart measures side slots before it fixes the plot rectangle, so
`ChartAxisExtent.auto()` (the default) makes the gutter as thick as the labels
need. It grows at once and shrinks only while the chart is idle, so it does
not jitter. `labelBuilder: (context, tick) => …` returns any widget, and
`format: (tick) => …` covers the text-only case. Labels are keyed by tick and
rebuilt only when a tick enters or leaves. Labels that would collide are
dropped unless the axis is told to turn them, stand them in rows or cut them
short, which is A28.

**Demo.** An icon over two lines of text on the X axis and chips on the Y
axis. A switch makes the chips longer and the gutter makes room.

## A8. Custom series

**What it is.** The app adds a new kind of mark without forking, and it works
with automatic ranges, tooltips, the crosshair and the legend.

**Why it matters.**

- Users ask how to build marks a library does not have, such as a sleep-cycle
  chart. Often a custom series means subclassing a series renderer and its
  segment class, which ties app code to the library's internals. Sometimes
  there is no extension point at all, and a custom line painter means forking.
- The approach that works is a public custom-series API that the built-in
  series use too.

**In plot_twist.** Extend `ChartSeriesPainter` and show it with `ChartPaint`.

| Method | What it gives the series |
|---|---|
| `paint(context)` | drawing, with `context.canvas` and `context.view` |
| `bounds({xWindow, yWindow})` | automatic ranges, including fit-to-visible |
| `collectHits(query, hits)` | tooltips, the crosshair and snapping |
| `valueAt(x)` | overlays that follow the drawn curve |

`ChartPaint(id: …, label: …, color: …)` lists it in `controller.series` for a
legend. The built-in line, bar, scatter and candlestick series use the same
contract.
Animation, semantics and data reduction for a custom series are the painter's
own job.

**Demo.** A sleep hypnogram written in the demo file, with a crosshair and a
tooltip that reads the stage from the hit's `datum`.

## A9. Custom interactions and coexisting gestures

**What it is.** Apps add their own behaviors next to the built-in ones, and a
chart inside a scrolling parent does not steal its gestures.

**Why it matters.**

- A chart inside a `PageView` breaks swiping between pages, because the chart
  takes every drag.
- Users ask to turn off scrolling in a chart inside a scroll view but keep its
  taps. When the interactions are a few fixed slots, the app cannot add its
  own or change the mix.
- The approach that works treats behaviors as an open list and lets the app
  register its own gestures next to the built-in ones.

**In plot_twist.**

- Behaviors are ordinary children, so the list is open.
- `ChartPanZoom` uses its own recognizer. It claims a drag only along the
  dimensions it pans, so a vertical drag falls through to a parent `ListView`.
  `yieldAtLimits: true` hands the drag to a parent `PageView` at the end of
  the data, and `wheelRequiresModifier: true` leaves the plain wheel to the
  page.
- `ChartGestureDetector(gestures: …)` registers any recognizer with the
  chart's pointer hub. It sees pointers over the plot and the gutters, even
  when a widget in the chart is on top.
- `ChartGestureShield` keeps a widget's own drags away from the chart.

**Demo.** A chart in a vertical list and three charts in a `PageView`, plus a
long-press measure tool written in the demo. The research's version also had a
Shift-drag brush; the demo leaves that out. Keyboard input is shown in A18.

## A10. Large data

**What it is.** A line with a million points pans smoothly and looks the same
as the full drawing.

**Why it matters.**

- Charts crash when given large data sets.
- Apps hang with 10,000 to 30,000 bars.

**In plot_twist.** `ChartData` keeps values in `Float64List` columns. Series
find the visible rows by binary search. When a straight-segment line has more
than ten rows per pixel, `LineSeries` reduces the rows in each half-pixel
column to that column's first, lowest, highest and last value. While the line
pans, columns that stay in view are kept and not reduced again. A test renders
200,000 points both ways and compares the two images. A two-level min/max
index answers "what is the Y extent of this X window" without a scan.

**Demo.** A million-point random walk with a switch for the reduction and a
readout of the slowest frame while moving.

**Measured.** On macOS in profile mode, 90% of frames built in 2.2 ms or less
and rastered in 1.5 ms or less while zooming and panning, with no missed
frames. On a Pixel 6a, 90% of frames built in 10.1 ms or less and rastered in
9.5 ms or less, and 2 to 6 of the 291 frames of a pan took longer than the
16 ms a frame has. The run is `example/test_driver/perf_test.dart`. The
research's version also had 100,000 candles; those are measured under A26.

## A11. Mixed series and several Y axes

**What it is.** Bars, lines, areas and points share a plot, on two or more Y
scales.

**Why it matters.**

- Users want bars and a line in one chart without stacking two chart widgets
  and lining them up by hand. A second Y axis is a related, long-standing
  request. The cause is that line charts and bar charts are separate widgets.

**In plot_twist.** There is one `Chart` widget and no chart types. A chart has
named scales (`x`, `y`, and more in `yScales:` and `xScales:`), and each series
and axis names the scale it uses with `yScale:` or `scale:`.

**Demo.** Rain as bars on a right-hand axis, mean temperature as a line on the
left, and a floating bar per day for the minimum and maximum, read from a
second value column. Each series is wrapped in a `ChartAppear`, so the bars
grow and the line is drawn in when the chart first shows. Bars lie down with
`BarSeries(direction: Axis.horizontal)`, which A19 shows.

## A12. Crosshair as shared state

**What it is.** What the user points at is a value app code can read, set and
share. It snaps to data and survives data updates.

**Why it matters.**

- Rebuilding the chart, for example after a `setState`, clears the selection
  and the crosshair.
- Tooltips synced across several charts get slower with every chart added.
- An imperative "show the trackball at x, y" call gives app code nothing to
  read or share.

**In plot_twist.** `ChartController.focus` is a
`ValueNotifier<ChartFocus?>` in data space. `ChartCrosshair` writes it.
`ChartTooltip` and `ChartCrosshairBadge` (a value badge on an axis) read it,
and so can any widget outside the chart. `controller.hitsAt(x)` returns the
nearest point of every series.

**Demo.** A snapped rule with dots, a badge on each axis, a tooltip, and a
table beside the chart that highlights and scrolls to the pointed-at row.
Setting the focus from code is shown in A18.

## A13. Y auto-fit

**What it is.** The Y range follows the data visible in the X window. When the
user moves Y by hand, fitting stops until it is asked for again.

**Why it matters.**

- When the user zooms into part of the data, the Y range stays fitted to the
  whole data set, so the visible part is a flat line. Without built-in
  fitting, the app scans the visible data and sets the range itself on every
  pan.
- The approach that works asks each series for its extent inside the visible
  X window.

**In plot_twist.** A scale's `range` is a policy: `.fit()`, `.fitVisible()`,
`.fixed(min, max)` or `.follow(span: …)`. With `.fitVisible()` the chart asks
every series for its bounds inside the X window, including custom series.
Moving the scale by hand switches it to manual. `isAuto` says which state it
is in and `resetToAuto(duration: …)` animates back.

**Demo.** Ten years of daily prices. The feature is
`y: const .linear(range: .fitVisible(padding: 0.1))`; a chip shows the state
and restores fitting.

## A14. Pluggable scales

**What it is.** Linear, logarithmic, time and category scales, custom scales,
custom ticks, and gaps in data.

**Why it matters.**

- Users ask for a `DateTime` X axis and a logarithmic axis. Without them,
  dates are converted to numbers and labelled by hand.
- When date-time, category and logarithmic axes are separate axis classes,
  the app cannot write a scale of its own, and switching scale means switching
  axis class.

**In plot_twist.** A `ChartScale` is a strictly increasing `transform`, its
`invert` and a default `ChartTicks`. The window is stored in transformed
units, so panning and zooming work the same on every scale. `LinearScale`,
`LogScale`, `TimeScale` and `BandScale` are built in, each can be `reversed`,
and `ticks:` replaces the tick strategy. A NaN value is a gap in a line.
Linear, logarithmic and band ticks can have minor ticks
(`LinearTicks(minorCount: 4)`, `LogTicks(minor: true)`): the axis marks them
and `ChartGrid(minor: true)` draws a fainter line at each.

**Demo.** Two years of hourly weekday prices. Time ticks change unit while
zooming, a chip switches Y between linear and logarithmic, both with minor
ticks, and another swaps X for `TradingDaysScale`, an 18-line scale written in
the demo that gives weekends no room.

## A15. Live data

**What it is.** Samples arrive many times a second. The window follows the
newest data until the user pans away.

**Why it matters.**

- A real-time line is not smooth, because each new sample rebuilds the chart.
- While live data arrives, the user cannot scroll back to older data; the
  chart snaps back to the newest.
- The approach that works follows the newest data until the user pans, and
  resumes following on request.

**In plot_twist.** `ChartData.add` and `addAll` append and notify once. The
series repaints; no widget is rebuilt. Following is a range policy,
`.follow(span: 10)`. Panning switches the scale to manual, which pauses
following, and `resetToAuto` resumes it. `removeFirst` drops old rows.

**Demo.** A 250-samples-per-second ECG with a ten-second window, one minute
kept, and a chip that shows "Live" or resumes following.

**Measured.** On macOS in profile mode, 90% of frames built in 0.8 ms or less
and rastered in 1.3 ms or less, with no missed frames. On a Pixel 6a it was
5.6 ms and 7.3 ms, also with no missed frames.

## A16. Linked charts

**What it is.** Several charts share an X window and a crosshair. Moving one
moves all.

**Why it matters.**

- Users want to zoom one chart and have the charts below it follow. The
  problems in A1 (binding the range turns off zoom) and A12 (synced tooltips
  slow down with each chart) stand in the way.

**In plot_twist.** Pass the same `ChartScaleController` and the same focus
notifier to several controllers: `ChartController(x: time, focus: focus)`. A
`ChartGutterGroup` with `ChartAxisExtent.shared(group)` makes the axes of all
the charts equally thick, so the plots line up.

**Demo.** Price, volume and a strength line as three `Chart` widgets in a
`Column`. Resizable dividers between panes are left out.

## A17. Editable annotations

**What it is.** Reference lines, bands and handles in data space that the user
can drag.

**Why it matters.**

- Reference lines and range bands that only paint cannot be dragged by the
  user, and they tend to be clipped wrongly at the edges of the plot.

**In plot_twist.** `ChartReferenceLine.y(value)` and `.x(value)` draw a line
at a value, solid or dashed, with an optional label widget; `includeInRange`
makes automatic ranges show it. Everything else is made of the public pieces.
A `ChartPainter` draws other lines and fills. The handles are
`ChartPositioned` widgets with their own `GestureDetector`, wrapped in
`ChartGestureShield` so that dragging them does not pan the chart.
`view.toValue(pixel)` turns a drag into data units.

**Demo.** A dashed threshold line with a pill that shows its value and a
tinted area above it, and a trend line with a handle at each end. Drawing new
lines and saving annotations are left out.

## A18. Accessibility

**What it is.** A summary for screen readers, a node per data point, and
keyboard navigation.

**Why it matters.**

- Screen readers do not read tooltip content, and often only one chart type,
  such as the pie, has any semantics.
- The approach that works offers keyboard navigation between points, a label
  per point for screen readers, and a data table as an alternative.

**In plot_twist.** `Chart(semanticLabel: …)` gives the summary. A node per
point is a `Semantics` widget stretched over its bar with
`ChartPositioned.span`, built for visible bars only by `ChartLayoutBuilder`.
Keyboard navigation is a `Focus` widget that sets `controller.focus`, which
the crosshair and tooltip already follow.

**Demo.** A 12-bar chart with all three. A widget test checks that the nodes
exist, sit on their bars and focus their bar when activated, and that the
arrow keys move the focus.
`AnimatedChartData` and `ChartAppear` skip their animations when
`MediaQuery.disableAnimations` is set; animated window changes (`animateTo`, `resetToAuto` with a duration)
and flings do not read it.

## A19. Animated transitions

**What it is.** When data changes, marks move to their new places, new ones
grow in and old ones shrink away.

**Why it matters.**

- Users want bars to grow in when the chart first appears, and marks to move
  when the data changes instead of jumping.

**In plot_twist.** There are two animations, for two cases.

- From one data set to another: `AnimatedChartData(data: target, builder:
  (context, animated) => …)` gives the series a `ChartData` that moves towards
  the target. Each frame repaints the series and re-fits the scales. A custom
  series reads the animated `ChartData` in the same way.
- The first show: `ChartAppear(child: …)` around a series or a whole chart
  grows the series in (`growY`, `growX`), uncovers them (`reveal`) or fades
  them in. Only the painting is animated, so the axes stand still, and every
  series gets it, also a custom one. A11 uses it.

Window moves animate with `animateTo` and `resetToAuto(duration: …)`.
`AnimatedChartData` and `ChartAppear` are skipped when the platform asks for
reduced motion; window moves and flings are not.

**Demo.** Week, month and year bars that morph into each other. A button lays
the bars down (`BarSeries(direction: Axis.horizontal)`), and a
`ChartDataLabels` layer writes each value at the end of its bar in both
directions.

## A20. Legend outside the chart

**What it is.** The legend is an ordinary widget, anywhere in the app, fed by
public series metadata.

**Why it matters.**

- Users want a legend they can place and style themselves. Without public
  series metadata, they keep their own copy of the series list and keep it in
  sync with the chart by hand.

**In plot_twist.** `controller.series` lists every series in paint order with
its `id`, `label`, `color` and `visible`, and `controller.seriesListenable`
notifies when the list changes. Every series has a `visible` flag. A hidden
series stays in the list but is not drawn or measured, so the scales re-fit.

`ChartLegend` is a legend built on that list: a dot and a label per series,
complete on the first frame. It goes in a side slot of the chart, or anywhere
else with the chart's controller. It reports taps and long presses and leaves
the `visible` of each series to the app's state. `itemBuilder` replaces its
items, and a legend of your own is still a `ListenableBuilder` over the same
list.

**Demo.** A `ChartLegend` above the chart. Tap hides a series and long-press
shows only that one. The four series have no colour of their own: each takes
the next colour of the theme's palette.

## A21. Pie, gauge and radar

**What it is.** A pie or doughnut, a gauge and a radar chart on the same core,
with the same widgets and interactions.

**Why it matters.**

- Circular charts are often a separate widget stack, with interactions of
  their own and none of the Cartesian chart's tools.
- A pie, a progress ring or a gauge is often the one chart of another kind
  that an app needs next to its lines and bars. A second package for it means
  a second theme, a second tooltip and a second way to animate.

**In plot_twist.** A `PolarChart` is a `Chart` with two more scales and a
frame that says how they lie on a circle: the angle scale runs around the
centre and the radius scale from the centre outwards. `PieSeries`,
`RadialBarSeries` and `RadarSeries` are painters on the public series
contract. They report their data to the scales, answer hit queries with the
slice, bar or corner at a position, and list what they show. So the layers
that the Cartesian series use work unchanged:

- `ChartLegend` shows one item per series, or per slice of a pie.
- `ChartCrosshair.point` and `ChartTooltip` follow the pointer.
- `ChartDataLabels` writes in the middle of a slice, at its rim or outside
  it. With `leader: ChartLabelLeader()` the labels stand left and right of
  the circle, each joined to its slice by a line. Labels on one side are
  pushed apart so that none covers another, and where a side has more labels
  than room, the narrowest slices lose theirs.
- `ChartAppear` grows a series out of the centre or uncovers it around it,
  and `AnimatedChartData` moves slices, bars and corners to new values.

Any widget still goes over the plot, and `ChartPolarPositioned` places one by
an angle and a radius. A chart that turns less than a whole circle is laid
out so that the drawn part fills the plot.

**Demo.** A doughnut whose legend pulls a slice out, with every share written
beside it on a leader line and a total in the hole. A gauge on three quarters
of a circle that follows a slider. A radar chart of two series whose tooltip
lists both at the category under the pointer.

For a dial that the user turns, progress rings and a rose chart, see A27.

## A22. Data-driven styling

**What it is.** Style depends on the data, and charts follow the app's theme.

**Why it matters.**

- Users want a line whose colour depends on its value, such as red above a
  threshold and blue below another.

**In plot_twist.** `LineSeries(shader: (view) => …)` builds a shader from the
current view, so gradient stops can be data values. `dash:` draws a dashed
line. `BarSeries(colorOf: …)` colours single bars. A series without a `color`
takes the colour the theme's palette has for its place in the chart: the
first series the first colour, the second the next. Without a `ChartTheme`,
charts take their colours from the ambient `DefaultTextStyle`, so they follow
light and dark themes; `ChartTheme` overrides them.

**Demo.** A temperature line that is red above 30° and blue below 0°, a dashed
forecast, and a dark-theme switch. The example's `MaterialChartTheme` helper
maps a Material colour scheme to a `ChartTheme`.

## A23. Navigator by composition

**What it is.** A small chart of the whole range with a draggable window bound
to the main chart.

**Why it matters.** Stock and analytics charts often have a navigator, and
users expect it. Here it is also a test of composition: if A1 and A3 are
right, no navigator class is needed.

**In plot_twist.** A second `Chart` shows the same data. The window is a
`ChartPositioned.span` between `main.x.min` and `main.x.max`, rebuilt by a
`ListenableBuilder` on `main.x`. Dragging it calls `main.x.panBy`, and
dragging its edges calls `main.x.jumpTo`.

**Demo.** Exactly that, in 90 lines.

## A24. Many small charts

**What it is.** Hundreds of sparklines in a scrolling list.

**Why it matters.**

- An app with six tabs of two to four charts each becomes slow.
- Sparklines often need a separate library, because a full chart is too heavy
  for a list row.

**In plot_twist.** A chart with no behaviors creates no gesture recognizers,
tickers or pointer listeners. `isolate: false` on the chart and the series
removes their repaint boundaries, so a row costs no compositing layers.
`Sparkline` is such a chart, made from a list of values: a line, with a fill
and dots where asked, or `Sparkline.bars`, with a colour of its own for the
values below a baseline.

**Demo.** Five hundred rows, each with sixty days of a price as a line with a
dot at its end, the changes of the last twenty days as bars, and the change.

## A25. Export

**What it is.** Render a chart to an image, including the widgets in it.

**Why it matters.**

- Users want to save a chart as an image or share it.

**In plot_twist.** A chart is ordinary Flutter rendering, so
`RepaintBoundary.toImage(pixelRatio: 3)` captures it with every widget in it.

**Demo.** A button captures the visible chart and its widgets as a 3× PNG
and displays the result.

## A26. Candlesticks

**What it is.** A built-in series of open-high-low-close candles that behaves
like every other series. Y fits the lows and highs in view, the crosshair and
tooltip read all four prices, the last candle changes while it trades, closed
days need not take room, and a long history stays cheap to pan.

**Why it matters.**

- A candlestick is the basic mark of a price chart. An app that shows markets
  needs it before anything else a chart package offers, and other Flutter
  chart packages have it built in.
- Drawing the candle is the small part. The Y range has to come from two
  columns, the lows and the highs. One mark has four values for a tooltip.
  Rows are unevenly spaced, because markets close at night and at weekends.
  The last candle changes with every trade. Twenty years of daily candles are
  5,000 rows, and an intraday history is far longer.

**In plot_twist.** `CandlestickSeries(data: …)` reads four value columns of a
`ChartData`: open, high, low and close. It is written on the
`ChartSeriesPainter` contract of A8, as the other built-in series are.

- `bounds` reports the lowest low and the highest high inside the X window,
  so `.fitVisible()` works as in A13.
- A hit has the close as its value and a `ChartCandle` with the four prices
  as its `datum`. Its `rect` is the candle, so the crosshair draws its rule
  and no dot, as it does for a bar.
- A body is `widthFactor` × `step` wide. `step` defaults to the smallest
  distance between the first rows, so a weekend without rows does not widen
  the candles. The width is measured in pixels on both sides of a candle, so
  a custom scale that gives closed days no room does not squeeze the candle
  next to the gap.
- `ChartData.setValue` changes the candle that is still trading and `addRow`
  opens the next one. The series repaints and the scales re-fit; no widget is
  rebuilt.
- When a step is narrower than a pixel, each pixel column is drawn as one
  candle made of its rows: lowest low to highest high, coloured by the first
  open and the last close. A test renders 100,000 candles and checks every
  pixel column against the data.

**Demo.** 5,000 trading days with volume bars on a second Y scale and a
last-price pill on the axis. A `LineSeries` with `column: 3, movingAverage: 20`
draws the mean of the last 20 closes. The tooltip shows it alongside the
four prices and volume. A timer trades the last candle ten times a second.
The window follows it until the user pans away. X is the number of the trading day and
the axis labels turn it into a date, so weekends take no room.
`style: CandleStyle.hollow` and `CandleStyle.ohlc` draw hollow candles and
open-high-low-close bars.

**Measured.** These runs predate the moving average overlay. On macOS in
profile mode, wheel-zooming the demo out to all 5,000 days and back in,
90% of frames built in 2.7 ms or less and rastered in
1.7 ms or less. A chart of 100,000 candles in the driver, which is not a
gallery demo, built 90% of its frames in 1.9 ms or less and rastered them in
1.5 ms or less while zooming and panning. Neither missed a frame. The app window was
in the background for this run. A10 wheel zoom measured 2.7 ms and 1.7 ms
under the same conditions.

On a Pixel 6a the demo built 90% of its frames in 15.4 ms or less and rastered
them in 8.9 ms or less, and missed 2 to 7 of 77 frames. The 100,000 candles
built in 10.0 ms or less and rastered in 6.4 ms or less, and missed up to 4
frames of 116 while zooming and of 310 while panning.

## A27. Dials, rings and a rose chart

**What it is.** The circular charts an app has outside its reports: a dial
with coloured zones whose pointer the user turns, a progress ring written
from one number, and bars that stand around a centre.

**Why it matters.**

- A gauge or a progress ring is often the only chart on a screen: a
  thermostat, a daily goal, a score. Packages that draw only these are
  downloaded more than most chart packages. An app that already has a chart
  package should not need a second one, with a second theme, for a ring.
- A dial is an input as well as a display. If the chart cannot say which
  value is under a finger, the app has to do the trigonometry itself, and
  has to decide what happens when a drag passes the gap between the two ends.
- A ring shows one number. A data table that the app has to create, keep and
  dispose of is a lot to ask for it.
- Bars around a centre (a rose chart) are how wind by direction and values by
  month or hour are read at a glance.

**In plot_twist.** All four are small pieces on the polar frame of A21, so
the legend, the tooltip, the data labels and the animations of A21 work with
them unchanged.

- `ChartPolarZones` draws one coloured arc per part of the angle scale, cut
  off at the ends of the scale. It is a layer, like a grid: it has no legend
  entry and no effect on the ranges.
- `ChartPolarDrag` reports the value of the angle scale under a drag or a
  tap. `step` snaps it. One drag cannot jump across the gap from one end of
  a dial to the other: it stays at the end it reached. With `value:` it is
  also a slider for a screen reader. The pointer stays a `ChartNeedle`, or
  any widget in a `ChartPolarPositioned`.
- `RadialBarSeries.value(72)` is a ring for one number, with no `ChartData`
  to keep. `at:` says which ring it is, and with a `duration` it moves to a
  new number instead of jumping.
- `RoseSeries` has its rows on the angle scale and its values on the radius
  scale, with the parameters of `BarSeries`: `gap`, `cornerRadius`,
  `colorOf`, and `baseColumn` for stacked bars.

**Demo.** A thermostat dial with three zones: dragging or tapping turns its
needle in steps of half a degree, and it stops at 10 and at 30. Three
activity rings, each from one number, with a legend and a tooltip. A rose
chart of rain by month with a ring grid and a tooltip, where the wettest
months have a colour of their own.

## A28. Axis labels that fit

**What it is.** Labels with no room beside each other are still shown: turned,
stood in two rows, or cut short. When there is room again, after a zoom or on
a wider screen, they lie level as before.

**Why it matters.**

- Names on a category axis are as long as they are: teams, products,
  countries. On a phone, twelve of them do not fit beside each other, and an
  axis that drops every second one leaves bars that nobody can name.
- A fixed rotation solves the narrow screen and spoils the wide one, where
  the same labels would fit level. The app would have to measure the text
  itself to know which case it is in.
- A turned label needs a deeper gutter and has to end at its tick. Where the
  gutter is sized by hand, turned labels are cut off or sit beside the wrong
  bar.
- Labels that flip between level and turned while the user pinches are worse
  than either.

**In plot_twist.** `ChartAxis(labelFit: …)` says what the axis does when two
neighbours would collide. Every choice works with `labelBuilder`, because the
axis moves and measures the widgets it is given.

- `ChartLabelFit.hide()`, the default, drops the labels that collide, as
  before.
- `.rotate()` turns all labels by `angle`, 45° unless told otherwise, and
  only while they would collide level. The end of each label nearest the axis
  sits at its tick, and the gutter of A7 grows to the turned labels.
- `.stagger()` stands the labels of a horizontal axis in `rows` rows. A label
  keeps its row while the chart is panned.
- `.shorten()` gives each label the room up to its neighbours, and the
  default label ends in an ellipsis or wraps to `maxLines`. When that room is
  less than `minWidth`, every second or third label is shown with the room
  of two or three.
- `labelRotation:` turns the labels always, by an angle in radians.
- A fit is chosen at once when labels collide, and given up only when the
  chart is idle and the labels fit with some room to spare, so it does not
  flicker during a gesture. Labels that still collide after the fit are
  dropped. `labelSpacing` is the smallest gap between two labels, measured
  along the axis.

To label every category, the band scale needs `ticks: .band(spacing: 1)`;
without it the scale itself labels one band in every 56 pixels.

**Demo.** One bar chart of twelve teams, four times: the default, which hides
the names that collide, then `.rotate()`, `.stagger()` and `.shorten()`.
Zooming in gives the bars room, and the labels of all four lie level again.

## A29. Heatmaps

**What it is.** A grid of cells, each coloured by its value: hours against
weekdays, a correlation table, or the days of a year laid out in weeks. The
colours have a legend, a cell can show its number, and the pointer reads the
cell under it.

**Why it matters.**

- A heatmap is how two categories and a value are read at once: when the
  visits come, which pairs correlate, on which days something happened.
- The drawing is the small part, as with a candlestick. The colours need a
  scale from the values, and a legend that says what a colour means. Lines
  must not appear between the cells at an odd zoom. A year of days has to be
  cut into weeks, and its tooltip has to name the day.
- A heatmap written as a table of widgets cannot be panned or zoomed, and
  builds a widget for every cell.

**In plot_twist.** `HeatmapSeries(data: …)` reads a wide `ChartData`: a row is
a position on X and each value column is a position on Y. It is written on
the `ChartSeriesPainter` contract of A8, so the axes, the legend, the
tooltip, the data labels and pan and zoom are the ones of every other chart.

- `colors` are the stops of the colour scale and `min` and `max` are its
  ends; by default they are a tint and the full shade of the series' colour,
  and the smallest and largest value. `steps: 5` paints five bands instead
  of a smooth scale. `colorOf` decides a cell's colour itself.
- The series puts one entry per band into `ChartLegend`, or five sampled
  values when the scale is smooth.
- A hit is the cell under the pointer in `ChartHitMode.nearest`, with the
  cell's `value` and the label of its column, so `ChartCrosshair.point()`
  and `ChartTooltip` work unchanged. `ChartDataLabels(position: .center)`
  writes each value on its cell in a colour that can be read on it.
- Cells of three pixels or more are snapped to whole pixels, and `gap` is
  taken off in whole pixels, so the grid stays even while it is zoomed. When
  a cell is narrower than a pixel, each pixel column shows the largest value
  of its rows.
- `ChartData.fromRows` and `fromColumns` make the data from a table of
  numbers. `ChartData.calendar` makes it from a map of days: one row per
  week and one column per weekday, with `NaN` for days outside the range.
  `ChartData.calendarDay` gives the date of a cell back.

**Demo.** Visits by weekday and hour in five bands, with the number on each
cell, a legend and a tooltip. Below it the commits of a year as a calendar,
with the months on the axis and a tooltip that names the day.

---

## A30. A chart from JSON

**What it is.** A chart that is described as data instead of written as
widgets. A language model answers a question with it, a server sends it, a
file holds it. The app draws what the description says, and when the
description is wrong it can say what is wrong with it.

**Why it matters.**

- An app that lets a model answer with user interface needs everything the
  model may show as data with a schema. A chart is what an answer about
  numbers asks for.
- The widgets of a chart package take closures, controllers and objects, and
  none of those can be written as JSON. Without a format that belongs to the
  package, every app writes its own mapping from JSON to chart widgets, and
  its own checks.
- A model makes the mistakes a compiler would catch: a misspelt property, a
  string where a number belongs, a property of another kind of chart. A
  chart that skips what it does not understand shows a wrong picture, and
  one that throws shows an error screen. Neither tells the model what to
  change.

**In plot_twist.** `JsonChart(source)` draws a description, and `ChartSpec`
reads and checks one.

- A description is one object. Its `series` say what is drawn, in fourteen
  types that cover the built-in series, and everything else has a default.
  Positions may be numbers, names or dates, and the axis follows from them.
- `ChartSpec.schema` is the JSON Schema of the format with a description of
  every property, for the model. It is built from the tables the reader
  uses, so the two agree. `ChartSpec.strictSchema` is the same format with
  every property required, for a mode that asks for that.
- `ChartSpec.check` returns every problem it finds, not the first: the path
  to the place, what was expected and what was there. A name the format
  does not have is a problem, with the name that was probably meant.
- The widget builds the public widgets of the package and nothing else: a
  `Chart` or a `PolarChart` with the series and layers of the other demos.
  It never throws for a description; it shows the problems in the place of
  the chart, or what an `errorBuilder` returns.
- It reads a description again only when the content differs, so a parent
  may decode its JSON on every build.

[charts_from_json.md](charts_from_json.md) documents the format.

**Demo.** The JSON in an editor and the chart it describes beside it. Four
descriptions can be loaded: bars with a target line, bars and a line on two
value axes, a doughnut and a dial. A fifth has three mistakes, which are
listed under the editor while the last chart stays. Any change to the text
is drawn as soon as it is a description again. **Copy main.dart** exports a
standalone Flutter app for the current valid description.

## A31. Treemap

**What it is.** A rectangle cut into tiles, each as large as its value, with
the tiles of a group together under its name. It shows how a whole is shared
out when there are too many parts for a pie.

**Why it matters.**

- A pie is hard to read beyond a handful of slices. A treemap shows dozens of
  parts, and the groups they are in, in the same room.
- Market maps, disk usage and budgets are drawn as treemaps. A treemap
  package for Flutter had about 12,000 downloads a month on pub.dev in
  December 2026.
- A tile needs a label that fits it and a colour that can say something of
  its own, such as a change. A small group needs a way to be looked at
  closely.

**In plot_twist.** `TreemapSeries` lays the rows of a `ChartData` out as a
squarified treemap, with groups inside groups from `groups`.

- The tiles of a group share a colour of the palette. With a `colorColumn`
  a tile is coloured by a value of its row instead, as a heatmap cell is, in
  steps if asked. A `ChartLegend` shows the groups or the colours.
- A tile writes its name and its value, as many lines as fit. A line that is
  too wide is cut short, and a tile too small for a line has none. The text
  is white or dark, whichever reads better on the tile.
- The treemap covers the values from 0 to 1 on both scales of the chart, so
  `ChartPanZoom` and the scale controllers zoom into it. The
  `ChartTreemapTile` of a hit has the bounds of the tile and of its groups in
  data units, ready for `animateTo`.
- `ChartCrosshair.point` and `ChartTooltip` answer for the tile under the
  pointer, as they do for the other series.

**Demo.** A made-up market of 23 companies in six sectors. The size of a tile
is what the company is worth and its colour how its price moved today, in six
steps from red to green. A tap zooms into the sector of the tile, and a
double tap shows the whole market again.

## A32. Timeline

**What it is.** Bars that lie on a time axis, each from a start to an end:
the tasks of a project plan, shifts, bookings, the stages of a process.

**Why it matters.**

- A project plan is the common case: tasks in lanes, a line for today, and
  the dates of a task on demand. Packages for Gantt charts had about 6,000
  downloads a month together on pub.dev in December 2026.
- The bar of a task needs its name at its start, and a short bar has to cut
  its name instead of letting it run into the next bar.
- Tasks that follow each other in one lane share a row, so a pointer has to
  find the bar it is on, not only the nearest row.

**In plot_twist.** A timeline is a `BarSeries` with
`direction: Axis.horizontal` on a time scale, with the starts in
`baseColumn`.

- Rows with the same x share a row of the chart, and a hit is the bar under
  the pointer.
- `roundBase` rounds the start of a bar as well as its end.
- `ChartDataLabels` with `ChartDataLabelPosition.insideBase` writes a name
  at the start of each bar, and `ChartLabelOverflow.ellipsis` cuts it to fit.
- `ChartReferenceLine.x` marks a day, and `ChartPanZoom` moves along the
  time axis.
- Use a custom painter for arrows between tasks and the draggable handles
  from A17 for editing dates.

**Demo.** A plan of 16 tasks in six lanes over three months. The tasks are
coloured by whether they are done, in progress or planned on the day the plan
stands at, which a dashed line marks. Drag or pinch along the time axis; a
task under the pointer gives its first and last day.

## A33. Locale, right to left and theme

**What it is.** A chart that follows the language of its app: numbers with
its separators, dates with its names of months, and in a language written
from right to left, a layout that reads from the right. Its colours come
from the design of the app.

**Why it matters.**

- A German reader writes 1.400 where an American writes 1,400. An axis with
  English month names looks broken in a German app.
- Every widget of Flutter mirrors under a right-to-left `Directionality`. A
  chart that does not is the one part of an Arabic or Hebrew screen that
  reads the wrong way.
- An app has a colour scheme. A chart with colours of its own looks pasted
  in, and handing a theme over field by field is work that every app repeats.

**In plot_twist.**

- A `ChartLocale` above charts writes every number and date of them: the
  ticks of linear, log, band and time scales, the default tooltip, data
  labels, the legends of heatmaps and treemaps, and the charts of a
  `JsonChart`. It takes two functions, so the formatters of the `intl`
  package fit, and `ChartLocaleData.symbols` sets separators and names
  without a package. A `format` given to an axis or a series still wins.
- Under a right-to-left `Directionality` a `Chart` mirrors: horizontal scales
  run from the right, the docks on the left and the right change sides, and
  gestures, hit tests and widgets placed by a data value follow.
  `Chart.textDirection` sets one chart apart. A `PolarChart` keeps its circle
  and changes the sides of its docks.
- `ChartThemeData.fromColors` makes a theme from the colours of a design
  system, and `ChartThemeData.seededPalette` gives the series colours that
  start from one seed, in hues that are easy to tell apart.

**Demo.** One chart of three sources of electricity over a year, in English,
German or Arabic, written by the formatters of `intl`. In Arabic the months
run from the right, the axis stands on the right and the legend reads from
the right. Four seed colours give the series their palette.

## A34. Nearest point on an area chart

**What it is.** A tap, hover or long press selects the closest sample across
three series. The marker and tooltip follow that sample.

**Why it matters.** Several curves can have a point at the same hour. A
user who taps the lowest curve wants its value. On a dense line a single
spike can also share a pixel column with thousands of ordinary readings.

**In plot_twist.** `ChartCrosshair(mode: .nearest)` compares distances in
logical pixels on both axes. `LineSeries` looks up the original data.
For sorted rows it uses x bounds and the store's minimum and maximum values
to skip ranges that cannot contain a closer point. Unsorted rows are scanned
in full. Set `snapDistance` to limit how far a tap can reach.

**Demo.** A chart of hourly visits to three platforms. The dot reads
`ChartController.focus` and the tooltip shows the selected platform, hour
and number of visits. Choose **Source → Copy main.dart** to use it in a
Flutter project with `plot_twist`.

## A35. 100% stacked bars and areas

**What it is.** Each stack shows how the layers divide a whole. Each
positive total fills the scale from 0 to 100.

**Why it matters.** February's orders doubled across all three channels.
Their shares stayed the same. Counts reveal the growth, and percentages
make the stable mix easy to see.

**In plot_twist.** `ChartData.stacked(layers, percent: true)` calculates
each position independently. `ChartDataLabels` shows the shares and
`ChartTooltip` shows both numbers, available together as `hit.share`.

**Demo.** [Monthly orders](https://glynskyi.github.io/plot_twist/#/a35).
Switch between bars and areas, then toggle **100%** to see the counts.

## A36. Target bands

**What it is.** A horizontal strip marks a range of acceptable values.
A vertical strip marks the period when the fan was on.

**Why it matters.** A reading of 23 °C is in range for an 18–24 °C
target and one degree too warm for a 20–22 °C target. With both strips
visible you can see when the room cooled down.

**In plot_twist.** `ChartReferenceBand` draws a fill and optional edges
on the chosen scale. Its widget label follows the visible part of the strip.
Only the actual ends have borders, even when you zoom past one of them.

**Demo.** [Room temperature](https://glynskyi.github.io/plot_twist/#/a36).
Change the target, toggle **Fan hours** and tap a reading to see the
difference from the nearest limit when the temperature is out of range.

## A37. Exponential moving average

**What it is.** A single slow request affects two averages of the same
response times. The simple average (SMA) gives each reading in its window
the same weight. The exponential average (EMA) gives the most recent
reading the greatest weight and reduces its influence with each new row.

**Why it matters.** A five-minute SMA drops a spike all at once when it
leaves the window. An EMA still shows some of its effect five minutes later.
Toggling the spike reveals how much of each line comes from that one sample.

**In plot_twist.** Two `LineSeries` share one `ChartData`. Give one
`movingAverage: 5` and the other `exponentialMovingAverage: 5`. Both start
at the mean of the first five readings. Editing the 12:15 reading with
`setValue` updates both lines and the tooltip.

**Demo.** [Response times](https://glynskyi.github.io/plot_twist/#/a37).
Change the period, toggle **12:15 spike** and tap a minute to compare the
reading with both averages.

## A38. Bar width in pixels

Zooming from a week to a weekend gives each day more space. Automatic
bars grow to fill their share of it. A maximum keeps them readable on a
wide screen while still allowing them to shrink on a phone.

Set `width: const BarWidth(max: 24)` on a `BarGroup` to cap each bar at
24 logical pixels. Two bars with a gap of 4 take at most 52 pixels and
stay centred on the day. A fixed size or a minimum can make neighbouring
days overlap when the chart is narrow.

In the [bike rental demo](https://glynskyi.github.io/plot_twist/#/a38),
choose **Weekend**, switch between **Auto**, **Max 24 px** and
**Fixed 10 px**, then return to **Full week**. Tap a bar to read its
actual width from `ChartHit.rect`.

## A39. Adaptive radar labels

In the [phone comparison](https://glynskyi.github.io/plot_twist/#/a39),
both “Camera performance” and “Outdoor brightness” need room on the
right. Turn **Wrap labels** off to see the shortened versions. Switch
to **Rose** to see the same axis around a single series.

`ChartPolarAxis.angle` measures each name using the current text direction
and font scaling. With `ChartLabelFit.shorten`, it limits the paragraph
to the space available on that side and to `maxLabelWidth`. If a label
would cover another, it tries a single line before hiding it.

## A40. Histogram

The [support queue](https://glynskyi.github.io/plot_twist/#/a40) starts
with 64 calls. Choose **5 min** to see 19 callers who waited from 10 to
under 15 minutes. **10 min** combines that group with the next 12 callers.
**Add 10 calls** edits the original observations. The bars, counts and
tooltip follow the change.

`HistogramSeries` reads one value column and groups it into intervals.
`ChartData.histogram` exposes the same counts for use in another widget.
The x of each row is the midpoint. `ChartHit.bin` gives both edges, the
count and whether the upper edge is included.

---

## How the demos were checked

- **Automated.** `example/test/demos_test.dart` runs every demo with a real
  font: it builds it, hovers, drags, scrolls the wheel, disposes it, and fails
  on any exception. It also writes a screenshot of each demo to
  `example/build/screenshots/`. A18, A19, A21, A24 and A26 to A40 have a
  test of their own for what their descriptions claim.
- **In Chrome.** The web build was used to check gestures and interaction
  in demos A1 through A33.
- **Package tests.** The mechanisms behind the demos have their own tests in
  `test/`: no widget builds during a pan, axis layout, the gesture matrix
  (list, page view, wheel, trackpad, pinch, fling), tooltips, linked charts,
  data reduction, candlesticks, axis labels that fit, heatmaps, charts from
  JSON, treemaps, timelines, sparklines, locales, right-to-left layout and
  the README's code.
- **On a phone.** A10, A15 and A26 ran on a Pixel 6a for their frame times,
  driven by simulated input.

## Extending the demos

Use the public series API from A8 to draw new marks. For circular layouts,
`ChartPolar.resolve` provides the geometry. Calculate indicators, regression
lines and aggregates in the app and pass the results to the series as
`ChartData`.

## Lessons from the research

1. The viewport and the coordinate system must be first-class, in data space
   and observable. The strongest libraries give app code the conversion
   between data and pixels. Lazy loading, syncing, auto-fit and derived
   overlays then become app code.
2. Built-in series should use the same public contract as extensions.
3. Behaviors should be an open list with their state outside the chart.
4. Widgets should be real children of a custom multi-child render object:
   placed during layout from data coordinates, built lazily, and laid out
   again instead of rebuilt during a pan.
5. The core depends only on Flutter. Apps can bring their own design system and data sources.
