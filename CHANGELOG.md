## 1.7.0

- [Wrap radar and rose chart labels](https://glynskyi.github.io/plot_twist/#/a39)
  with `ChartPolarAxis.angle(maxLabelWidth: 96, labelFit: ChartLabelFit.shorten(maxLines: 2))`.
  Labels follow the available space, text direction and font scaling.
  Existing charts keep their single-line layout.
- [Draw a histogram](https://glynskyi.github.io/plot_twist/#/a40) from raw
  samples with `HistogramSeries(data: waits, binWidth: 5)`. Choose a width,
  a number of bins or automatic intervals. The default tooltip shows the
  interval and frequency. Custom builders can read `ChartHit.bin`.
- Use `ChartData.histogram` to share live counts with other widgets.
  Dispose the result when done to stop listening to the source.
- JSON accepts `maxLabelWidth` and `maxLabelLines` on radar and rose
  charts. A `histogram` series accepts `bins` or `binWidth`.

## 1.6.0

- [Set bar widths in logical pixels](https://glynskyi.github.io/plot_twist/#/a38)
  on `BarSeries` and `BarGroup`. Use `width: const BarWidth.fixed(12)` for a
  constant size through zooms and resizes, or `width: const BarWidth(max: 24)`
  to cap the automatic width. Set `min` for a lower limit.
- Groups stay centred on the row. Each bar or stack takes the configured
  width, with the gap counted separately. Horizontal bars and timeline
  tasks use the same setting for their height.
- JSON charts with bars or timelines accept `barWidth` for a fixed size or
  `minBarWidth` and `maxBarWidth` for limits. Existing charts keep their
  automatic sizing.

## 1.5.0

- Add a live [exponential moving average](https://glynskyi.github.io/plot_twist/#/a37)
  with `LineSeries(data: readings, exponentialMovingAverage: 7)`. It starts
  with the mean of seven consecutive readings. Each new reading contributes
  25% and the previous EMA contributes 75%. A gap restarts the calculation.
- Read or share the results with
  `ChartData.exponentialMovingAverage(readings, window: 7)`. The read-only
  store follows edits and new rows. Dispose it when done.
- A JSON `line` accepts `"exponentialMovingAverage": 7`. Use a separate line
  with `"movingAverage": 7` to compare the two averages on the same data.

## 1.4.0

- Add [target bands](https://glynskyi.github.io/plot_twist/#/a36).
  Use `ChartReferenceBand.y(18, 24)` for a target range or
  `ChartReferenceBand.x(start, end)` for a period of time. Set the fill,
  add solid or dashed edges and put a widget in the visible part of the band.
- Choose a named scale with `scale` and set `includeInRange: true` to fit
  both ends. Bands follow pan and zoom and leave series colours, legend
  entries and tooltip values alone.
- JSON charts with x and y axes accept `referenceBands`. Give each band
  a pair of values, dates or category names. A pair of identical category
  names highlights one whole category.

## 1.3.0

- Add [100% stacked bars and areas](https://glynskyi.github.io/plot_twist/#/a35).
  Use `ChartData.stacked(layers, percent: true)` and pass `baseColumn: 1`
  to each series. Each position with a positive total reaches 100.
  Values must be non-negative. Gaps contribute zero and a zero total
  leaves the stack empty. Ordinary and diverging stacks work as before.
- `ChartDataLabels` shows each layer's share. The default tooltip shows
  both the original value and the percentage, such as `30 (60%)`.
  Custom builders can read `hit.share` or `layer.shareAt(index)`.
- JSON accepts `"stacked": "percent"` for bars, areas and rose series.
  Stacks are normalized separately by type and axis. `ChartSpec.check`
  points out negative values at their original positions.

## 1.2.0

- Add a live simple moving average with `LineSeries(data: readings, movingAverage: 7)`.
  Each point averages seven consecutive readings including the current one.
  A gap restarts the count. The line, tooltip and automatic ranges follow
  changes to the same data. The [live candlestick demo](https://glynskyi.github.io/plot_twist/#/a26)
  uses `column: 3, movingAverage: 20` to follow the last 20 closes.
- Use `ChartData.movingAverage(readings, window: 7)` to read or share the
  averages outside the line. The result is a read-only store that listens to
  the source until disposed.
- A JSON `line` accepts `"movingAverage": 7`. It averages rows in x order.
  `ChartSpec.check` reports invalid windows at their place in the description.
- Development and CI now use Flutter 3.50.4. The package still supports
  Flutter 3.41 and Dart 3.11.

## 1.1.1

- `ChartSpec` now uses [ktx](https://pub.dev/packages/ktx) to group series
  into stacks and sort rows. `JsonChart` reuses those groups. Rows already
  in x order keep their value columns without an extra copy.
- Flutter and Dart requirements, the public API and the JSON format are
  unchanged. Pub installs `ktx` automatically.

## 1.1.0

The first chart needs less code: a tap shows a value, the tooltip says where
it is, and bars stand side by side without offsets. Your Dart code works as
is. Some defaults look or behave differently; each has a way back.

### New

- A tap on a chart with a `ChartCrosshair` shows the value until the next
  tap. On a touch screen that took a long press or `tap: true`. The crosshair
  takes a tap of a finger or a stylus only if nothing else wants it: a button
  on a marker, a card around the chart and a double tap that resets the zoom
  work as before. `tap: false` turns it off. `tap: true` takes every tap, as
  it did.
- The default tooltip begins with the date or the category of the data. A
  series without a point there says which one it shows: "South: 9 (Feb)".
  `ChartTooltip(title:)` writes a line of your own, or none when it returns
  null, and `ChartTooltip.defaultTitle` gives the text to a `builder`.
- `BarGroup` puts series side by side. It works out the offsets, and a hidden
  series gives its place to the others. Stacks can stand beside each other.
- `ChartFreeTapGestureRecognizer`, `ChartDoubleTapGestureRecognizer` and
  `ChartPointerHub.shieldTap` for behaviors of your own, and
  `ChartHit.valueScale` and `ChartHit.argumentScale`.

### Changed

- Numbers have commas between the thousands from 10,000 on: "12,500". Four
  digits stay as they are, so a year is "2026", but beside longer numbers they
  are grouped too: "5,000" on an axis that reaches 10,000.
  `ChartLocale(data: ChartLocaleData.symbols(), child: …)` writes numbers
  without separators.
- The default tooltip lists the series in their order in the chart, not the
  closest one first. A value on a time scale is written as a date, and one on
  a band scale by its label. A long line wraps in a narrow plot.
- A tooltip is hidden while its data is outside the plot, and comes back with
  it. It stayed at the edge.

### Fixed

- A small number is no longer written as zero: 0.0004 was "0.000".
- The tooltip of a `JsonChart` wrote the value of a series without a point at
  the pointer under the date or category of the others. It now says where the
  value is from.
- On a phone, a visible tooltip of a `JsonChart` attached itself to the scroll
  controller of the page, which can break a scroll bar.

## 1.0.2

Fixes for pan and zoom, date axes and tooltips. Your Dart code works as is.
One default is new: panning and zooming out stop near the data.

- A scale without `limits` keeps the data in reach. One swipe could move all
  of it out of view. Now a pan stops when half of the axis is empty, and
  zooming out stops at ten times the data. This holds for gestures and for
  `panBy` and `zoomBy`; `jumpTo` and `animateTo` can still show any window.
  `ChartLimits.data()` keeps the window inside the data, and a plain
  `ChartLimits()` lets the user go anywhere, as before.
- Fixed zooming far out. A date axis threw an exception, a band axis froze
  the app, and a log axis and a heatmap could throw as well.
- The default tooltip shows the size of each layer of a stack instead of the
  running total. In a `builder` of your own the size is
  `hit.value - hit.base!`.
- A date axis with little room, as on a phone, has at least two labels where
  they fit. It could end up with one.
- The first and the last dot of a line or a scatter plot are drawn whole
  instead of cut at the edge of the plot. The dots of a scatter plot slide
  out of it instead of vanishing at the edge.
- `ChartTooltip`, the dots of `ChartCrosshair`, `ChartPositioned.resolve` and
  `ChartLayoutBuilder` follow live data on axes that stand still.
- `ChartHitMode.nearest` picks one layer of lying or radial stacked bars. It
  listed the next layer too.
- Fixed the ticks of a linear axis at numbers of 10²⁰ and more, and an
  animation that `ChartAppear` did not dispose.
- The documentation says how to read a value on a touch screen, and which
  colours of the default palette look the same to colour-blind people.

## 1.0.1

- Fixed `LineSeries` picking the wrong point or missing a spike with
  `ChartHitMode.nearest`. The crosshair and tooltip use the original samples
  even on dense lines, respect the full snap distance and handle unsorted
  data. The default `nearestX` behaviour is unchanged.
- Try the [interactive area chart](https://glynskyi.github.io/plot_twist/#/a34)
  from the pub.dev thumbnail. Its source runs as a standalone Flutter app.
- The [JSON editor](https://glynskyi.github.io/plot_twist/#/a30) can now
  export a working `main.dart` for the chart you design. Each gallery demo
  also has a button to copy its source. On small screens the editor scrolls
  to make room for validation errors and the preview.
- The package description mentions animation. The topics are `chart`, `graph`,
  `data-visualization`, `stock` and `donut-chart`.

## 1.0.0

First stable release of plot_twist. Apps using 0.7.0 can change their
dependency to `plot_twist: ^1.0.0` without changing their Dart code. The
public entry point remains `package:plot_twist/plot_twist.dart`. The minimum
versions are Flutter 3.41 and Dart 3.11.

- Run a complete interactive time series chart from
  [the quick start](example/quick_start.dart) with sample data, pan and zoom,
  a crosshair and a tooltip.
- Find a chart by task in the [recipe guide](doc/README.md), with live
  examples and Dart source for all 33 demos.
- Added constructor documentation for linked axes, range policies, series,
  pointer handling and chart views. Updated the migration guides and the
  package preview on pub.dev.

## 0.7.0

Treemaps, timelines and sparklines. Charts write numbers and dates in the
language of the app, mirror in right-to-left languages, and take a theme
from the colours of a design system.

### New

- `TreemapSeries`: cuts the plot into a tile for each row of a `ChartData`,
  as large as its value, in a squarified layout. With `groups` the tiles of
  a group lie together under its name, and groups can be inside groups. The
  tiles of a group share a colour of the palette; with a `colorColumn`, or
  without groups, a tile is coloured by a value through `colors`, `min`,
  `max` and `steps`, as a heatmap cell is, or by `colorOf`. A tile writes
  its name and its value, as many lines as fit and cut short where a line is
  too wide; `tileLabel` and `format` change the text. A `ChartLegend` lists
  the groups or the colours. The treemap covers the values from 0 to 1 on
  both scales, so `ChartPanZoom` and the scale controllers zoom into it, and
  `ChartCrosshair.point` with a `ChartTooltip` answers for the tile under
  the pointer. The `datum` of a hit is a `ChartTreemapTile`, with the bounds
  of the tile and of its groups in data units.
- `Sparkline(values)` and `Sparkline.bars(values)`: a small chart of a list
  of values, without axes, for a cell of a table or a row of a list. A line
  can be filled and have dots on its last value, its extremes or every
  value (`SparklinePoints`); bars below the `baseline` can have a
  `negativeColor`. It fills the box it is given, or 80 by 24 without one,
  and has no gesture recognizer, ticker or layer of its own.
- Timelines: `BarSeries(roundBase: true)` rounds the base of each bar as
  well as its end, for bars that run from a start to an end. Rows that share
  an x share a row of the chart, and a hit is now the bar under the pointer,
  or the nearest of them, instead of any one of the rows.
- `ChartDataLabelPosition.insideBase`: a label inside its bar at the end the
  bar grows from, which is the start of a bar of a timeline. It stays on the
  plot while what is left of the bar has room for it.
- `ChartDataLabels.overflow` with `ChartLabelOverflow.ellipsis`: a label
  longer than its bar is cut short and ends in an ellipsis instead of being
  left out. The default, `ChartLabelOverflow.hide`, leaves it out as before.
- `ChartLocale` and `ChartLocaleData`: a `ChartLocale` above charts writes
  every number and date of them: the ticks of linear, log, band and time
  scales, the default tooltip, data labels, the legends of heatmaps and
  treemaps, the value a `ChartPolarDrag` gives a screen reader and the
  charts of a `JsonChart`.
  `ChartLocaleData(number:, date:)` takes two functions, so the formatters
  of the `intl` package fit in; a date is asked for with a skeleton such as
  `yMMMd`, which `DateFormat` understands. `ChartLocaleData.symbols` sets
  the decimal and group separators and the names of the months and weekdays
  without a package. A `format` given to an axis, ticks or a series still
  wins. `ChartTickContext.locale` and `ChartTickContext.formatNumber` give
  custom ticks the locale.
- Right to left: under a right-to-left `Directionality` a `Chart` mirrors.
  Horizontal scales run from the right, the side slots on the left and the
  right change sides, and gestures, hit tests, tooltips and widgets placed
  by a data value follow; a widget placed by pixels stays where it is.
  `Chart.textDirection` and `PolarChart.textDirection` set one chart apart.
  A `PolarChart` keeps its circle and changes the sides of its docks. A
  `Sparkline` and a `TreemapSeries` are mirrored too.
- `ChartThemeData.fromColors`: a theme made of the colours of a design
  system, such as a Material colour scheme. Only `foreground` is needed; the
  colours of labels, axes, the grid, the crosshair and the tooltip can be
  given, and a `seed` gives the series their colours.
- `ChartThemeData.seededPalette(seed)`: colours for series that start from
  one colour, with hues around the colour wheel at its strength, worked out
  in the OKLCH colour space. A dark `brightness` makes them lighter.
- Charts from JSON: `treemap` and `timeline` series. A treemap takes
  `[name, value]` or `[name, value, group]` rows, where a group is a name or
  a list of names from the outermost in, and is coloured by its groups or,
  with `colors`, `steps`, `min` or `max`, by value. A timeline takes
  `[lane, start, end]` or `[lane, start, end, label]` rows of dates or
  numbers; its tooltip gives the start, the end and how long it lasts.
  `ChartSpec.check` explains the new mistakes, such as an end before its
  start.
- `ChartPainter.dashPath(clip:)`: a contour many screens long is dashed
  only where it reaches into the clip.

### Changed

- A chart under a right-to-left `Directionality` is mirrored, where it used
  to be laid out from the left. Pass `textDirection: TextDirection.ltr` to
  keep a chart as it was.
- The dot of the default tooltip, and of the tooltip of a `JsonChart`,
  keeps its gap to the name in a right-to-left app.

### Fixed

- A dashed `LineSeries` whose points are far outside the plot, such as on a
  fixed range a long way from its values, no longer freezes the app while
  it is cut into dashes. It is dashed only inside the plot.
- `ChartSpec` and `JsonChart` read a description written in Dart with typed
  lists, such as `'data': <double>[1, 2, 3]`, where they used to throw.
- `ChartTicks.formatNumber` writes a number as `ChartLocaleData` does by
  default, which is what it wrote before.

### Gallery

- A31, "Treemap", is new: a made-up market whose tiles are sized by worth,
  grouped by sector and coloured by the change of the day. A tap zooms into
  a sector and a double tap shows all of it again.
- A32, "Timeline", is new: a project plan of tasks in lanes, coloured by
  whether they are done, with a line for today and the dates of a task under
  the pointer.
- A33, "Locale, right to left and theme", is new: one chart in English,
  German or Arabic with the formatters of `intl`, which reads from the right
  in Arabic, and a palette from one of four seed colours.
- A24 is made of `Sparkline`s: a line and bars on each of its 500 rows.
- The gallery makes its chart theme with `ChartThemeData.fromColors`.

## 0.6.0

A chart can be drawn from a description in JSON, as a language model or a
server writes it, with a JSON Schema of the format and a check that says
what is wrong with a description.

### New

- `JsonChart(source)`: draws the chart a description says. `source` is a
  JSON string, the map it decodes to or a `ChartSpec`. The widget builds a
  `Chart` or a `PolarChart` with the built-in series, axes, a legend, a
  tooltip, a title and an appear animation, in the colours of the
  `ChartTheme` around it. It never throws for a description: one that
  cannot be drawn shows its problems in place of the chart, or what
  `errorBuilder` returns. A description is read again only when its content
  differs, so a parent may decode its JSON on every build.
- The format is one object. Its `series` are of the types `line`, `area`,
  `bar`, `scatter`, `candlestick`, `heatmap`, `calendar`, `pie`, `radar`,
  `rose` and `gauge`, and everything else has a default: `categories`, the
  axes `x`, `y` and `y2` with `type`, `title`, `min`, `max`, `prefix`,
  `suffix`, `reversed` and `show`, and `title`, `description`, `stacked`,
  `horizontal`, `legend`, `tooltip`, `zoom`, `grid`, `animate`, `colors` and
  `referenceLines`. Positions along x are numbers, names or dates, and the
  axis follows from them. `doc/charts_from_json.md` documents it with an
  example of each chart.
- `ChartSpec.check(source)`: everything that is wrong with a description, as
  a list of `ChartSpecError`, each with the `path` to its place and a
  `message` that says what was expected:
  `series[1].data[1]: expected a number or null, got the string "15"`. A
  property the format does not have is a problem, with the name that was
  probably meant: `categorys: unknown property; did you mean "categories"?`
  A string may be wrapped in a Markdown code fence, and a property that is
  `null` counts as left out. A number beyond 1e21 and a date outside the
  years 1 to 9999 are problems too.
- `ChartSpec.parse(source)` and `ChartSpec.tryParse(source)`: read a
  description once, to pass to a `JsonChart` later. `parse` throws a
  `ChartSpecException`, a `FormatException` with the list of `errors`.
- `ChartSpec.schema`: the JSON Schema of the format as a map, with a
  description of every property, to give a language model as the schema of
  a tool. Only `series` is required. `ChartSpec.strictSchema` is the same
  format with every property required and `null` for one that is left out,
  for a mode that holds a model to the schema.

### Changed

- A label of a `ChartLegend` that is wider than the legend ends in an
  ellipsis instead of being drawn past its edge. A legend in a slot narrower
  than its dot draws nothing.
- The default tooltip shortens a name that is wider than the plot. The value
  stays whole.

### Gallery

- A30, "A chart from JSON", is new: the JSON in an editor with the chart it
  describes beside it, four descriptions to load, and one with three
  mistakes, which are listed while the last chart stays.

## 0.5.2

No code changes.

- The topics are `chart`, `visualization`, `graph`, `diagram` and
  `candlestick`. `charts` is gone: pub.dev reads it as `chart`.
- The README, the guides and `doc/aspects.md` drop the notes about iPhones
  and touch.

## 0.5.1

No code changes. The README's grid of chart types has a fourth row: a rose
chart, a dial with zones and a needle you drag, and the heatmaps of a week and
of a year. Each is a short clip that opens its demo in the gallery.

## 0.5.0

Axis labels with no room beside each other can be turned, stood in rows or
cut short instead of hidden, and a heatmap is a built-in series, with a
calendar of days as one of its shapes.

### New

- `ChartAxis(labelFit: …)`: what an axis does with labels that would run
  into each other. `ChartLabelFit.hide()`, the default, hides them as before.
  `.rotate()` turns all labels by `angle` (an eighth of a turn unless told
  otherwise) while they collide, and lays them level again when they have
  room. `.stagger()` stands the labels of a horizontal axis in `rows` rows,
  and a label keeps its row while the chart is panned. `.shorten()` gives
  each label the room up to its neighbours: the default label ends in an
  ellipsis or wraps onto `maxLines` lines, and when that room is less than
  `minWidth`, every second or third label is shown with the room of two or
  three. A fit is taken at once and given up only when the labels fit with
  room to spare and no gesture is running, so labels do not flip back and
  forth during a zoom. All four work with `labelBuilder`.
- `ChartAxis(labelRotation: …)`: labels that are always turned, by an angle
  in radians. The end of a label nearest the line of the axis stands at its
  tick, the gutter is as thick as the turned labels need, and a turned label
  is hit where it is drawn.
- `HeatmapSeries`: a grid of cells coloured by their values. A row of a wide
  `ChartData` is a position on X and each value column a position on Y.
  `colors` are the stops of the colour scale, `min` and `max` its ends, and
  `steps` paints bands instead of a smooth scale; `colorOf` decides a cell's
  colour itself. `gap` and `cornerRadius` shape the cells. The series lists
  its colours in `ChartLegend`, answers `ChartCrosshair.point()` and
  `ChartTooltip` with the cell under the pointer, and gives
  `ChartDataLabels(position: .center)` the value of each cell. Cells keep
  whole pixels while the chart is panned and zoomed, and columns narrower
  than a pixel show the largest value that falls on each pixel.
- `ChartData.fromRows` and `ChartData.fromColumns`: a `ChartData` from a
  table of numbers, with X counting from `start` in steps of `step`.
- `ChartData.calendar`: a `ChartData` from a map of days, with one row per
  week and one column per weekday, for a calendar heatmap. `from`, `to` and
  `firstDayOfWeek` set the range and the first column, and days outside the
  range are `NaN`, which a heatmap leaves empty. `ChartData.calendarDay`
  gives the date of a cell, and `ChartData.millisecondsPerWeek` is the
  `step` of such a heatmap on a time scale.
- `ChartHit(value: …)`: a hit can carry a value that is neither its x nor
  its y, as a cell of a heatmap does. `ChartHit.value` returns it.
- `ChartTicks.band(…)`: `BandTicks` by its short name, so a band scale that
  labels every band is `ticks: .band(spacing: 1)`.

### Changed

- `ChartAxis.labelSpacing` is measured along the axis. For level labels
  that is the distance it has always been.
- A label of an axis that reaches outside the axis, as a turned one can,
  still receives pointer events.

### Gallery

- A28, "Axis labels that fit", is new: one bar chart of twelve teams four
  times, with the default and the three fits, which all lie level again when
  the chart is zoomed in.
- A29, "Heatmaps", is new: visits by weekday and hour in five bands with a
  legend and a tooltip, and the commits of a year as a calendar.

## 0.4.0

A pie can have its labels beside it on leader lines, a gauge can be a dial
with coloured zones that the user turns, a progress ring is written from one
number, and bars can stand around the centre in a rose chart.

### New

- `ChartDataLabels(leader: ChartLabelLeader())`: with `position: outside`,
  the labels of a pie stand left and right of the circle, each joined to its
  slice by a line that leaves the rim, bends and runs level. Labels on one
  side are pushed apart so that none covers another. Where a side has more
  labels than room, the narrowest slices lose theirs. `length`, `run`,
  `width` and `color` style the line, which takes the colour of its slice by
  default. Give the chart a `margin` wide enough for the labels.
- `ChartPolarZones`: one coloured arc per `ChartPolarZone(from, to, color)`
  of the angle scale, for the zones of a gauge. `inner` and `outer` are
  fractions of the radius, and `gap` and `cornerRadius` shape the arcs. It
  is a layer: it has no legend entry and does not affect the ranges.
- `ChartPolarDrag`: reports the value of the angle scale under a drag or a
  tap, through `onChanged`, `onChangeStart` and `onChangeEnd`. `step` snaps
  the value. A drag that passes the gap between the two ends of a gauge
  stays at the end it reached. With `value:` it is a slider for screen
  readers, named by `semanticLabel`. `tap: false` leaves taps to the app.
- `RadialBarSeries.value(72)`: a ring for one number, with no `ChartData` to
  create and dispose of. `at:` says which ring it is on a band scale, and
  with a `duration` the ring moves to a new number instead of jumping.
- `RoseSeries`: bars that stand around the centre of a `PolarChart`, with
  their rows on the angle scale and their values on the radius scale. It has
  the parameters of `BarSeries` (`baseColumn` for stacked bars, `colorOf`,
  `widthFactor`, `step`), a `gap` in pixels and a `cornerRadius`, and works
  with the legend, the crosshair, the tooltip, the data labels, `ChartAppear`
  and `AnimatedChartData`.
- `ChartPolarView.angleValue(fraction)`: the value at a fraction of the way
  around the angle scale, the inverse of `angleFraction`.

### Changed

- `RadialBarSeries` is a `StatefulWidget`, and its `data` field is nullable:
  it is null for a ring made with `RadialBarSeries.value`. The default
  constructor takes the same arguments.
- A text of `ChartDataLabels` may have more than one line (`\n`). Only its
  first line used to be shown.

### Gallery

- A27, "Dials, rings and a rose chart", is new: a thermostat dial whose
  needle follows a drag, three progress rings from a number each, and a rose
  chart of rain by month.
- A21's doughnut has its shares beside it on leader lines.

## 0.3.2

Lines with many more points than pixels pan and zoom with less work per
frame, and the README has frame times measured on a phone.

### Changed

- A dense `LineSeries` keeps what it was reduced to while it pans, also when
  the widget rebuilds, and reduces only the rows that come into view. On a
  Pixel 6a, panning about 160,000 visible points paints in 2.9 ms per frame
  instead of 7.2 ms, and misses 2 to 6 of about 290 frames instead of 7 to 17.
  The outline of such a line can differ from 0.3.1 by a fraction of a pixel.
- `ChartData.minMax` is faster for short ranges once the data has its min/max
  index.
- `LineSeries` is a `StatefulWidget`. Its parameters are the same.

### Documentation

- The README has the frame times of six scenarios on a Pixel 6a, with the
  frames that were missed, next to those on a Mac.

## 0.3.1

No code changes. The README opens with a grid of the chart types instead of
one clip of candlesticks: line, area, bar, bars and a line, scatter,
candlestick, pie and doughnut, gauge and radar. Each is a short clip that
opens its demo in the gallery. `doc/aspects.md` gives the right total of demo
lines, 2,231, and a gallery test now checks the counts the docs give.

## 0.3.0

Pie and doughnut charts, gauges and radar charts, on a `PolarChart` that
shares its legend, tooltip, data labels and animations with the other
charts. The names that 0.2.0 replaced are removed.

### Breaking

- The names deprecated in 0.2.0 are removed: `BarSeries.width` and `radius`,
  `CandlestickSeries.width`, `ScatterSeries.radius`, `Chart.scales`, and the
  top-level `formatNumber` and `niceStep`, also on the painters of the three
  series. Use `widthFactor`, `cornerRadius`, `pointRadius`, `Chart.yScales`,
  `ChartTicks.formatNumber` and `ChartTicks.niceStep`.
- `ChartSeries`, the view of a series that the controller hands out, has a
  new member, `entries`. A class of your own that implements it needs one.

### Changed

- The default tooltip shows `ChartHit.label` and `ChartHit.color` where a
  hit has them, and the label and colour of its series otherwise. A hit of
  the built-in Cartesian series has neither, so their tooltips are unchanged.
- `ChartCrosshair` marks a point in `ChartHit.color` where a hit has one.

### Gallery

- A21 is a doughnut, a gauge and a radar chart from the built-in series. It
  used to draw a doughnut with a painter of its own.

### New

- `PolarChart`: a chart on a circle. Its `angle` scale runs around the
  centre and its `radius` scale from the centre outwards; `startAngle`,
  `sweepAngle` and `innerRadius` say where. Its children are layers, as in a
  `Chart`, and it has the same side slots. A chart that turns less than a
  whole circle is laid out so that the drawn part fills the plot.
- `PieSeries`: one slice per row, as wide as its value, in the colours of
  the palette or of `colorOf`. `gap` separates the slices by the same
  distance at every radius, `cornerRadius` rounds them and `offsetOf` pulls
  one out. On an angle scale with a fixed range the slices cover their share
  of the circle.
- `RadialBarSeries`: bars around the centre, one ring per row, for gauges
  and progress rings. `track` draws the rest of each ring, `cap` rounds the
  ends, and `baseColumn` starts a bar at a value of its own.
- `RadarSeries`: a line around the centre with a corner per row, closed and
  filled. Pointing anywhere in the circle picks the nearest category for
  every series.
- `ChartPolarGrid`: rings at the ticks of the radius scale, round or as
  polygons, and spokes at the ticks of the angle scale.
- `ChartPolarAxis.angle()` writes the labels of the angle scale around the
  circle, with optional tick marks, outside it or inside the ring;
  `ChartPolarAxis.radius()` writes those of the radius scale along a line
  from the centre.
- `ChartNeedle(value:)`: the pointer of a gauge.
- `ChartPolarPositioned`: places a widget by an angle and a radius.
- `ChartCrosshair.point()`: tracks the single data point under the pointer
  and draws no lines. It is the crosshair for a polar chart, and suits a
  scatter plot that wants a tooltip only.
- `ChartLegend` shows one item for each named slice of a pie. `onEntryTap`
  reports taps on them and `entryBuilder` builds them.
- `ChartDataLabels` labels slices and bars around a circle, in their middle,
  at their rim or outside it, and puts the labels of a radar chart away from
  the centre.
- `ChartAppear` in a polar chart: `reveal` uncovers a series around the
  centre, from the start angle, and `growY` and `growX` grow it out of the
  centre.
- [doc/coming_from_charts_flutter.md](https://github.com/glynskyi/plot_twist/blob/main/doc/coming_from_charts_flutter.md):
  the concepts of charts_flutter and its forks mapped onto plot_twist, with
  three charts written in both.

For series and painters of your own:

- `ChartPolar` and `ChartPolarView`: the frame of a polar chart, and where
  its circle and every value are in one frame. `ChartPolarScope.of(context)`
  reads the frame, and `ChartSeriesPainter.polar` tells the chart that a
  series is drawn in one.
- `ChartSector`: a part of a ring, with `contains`, `distanceTo` and
  `toPath(gap:, cornerRadius:)`.
- `ChartHit.sector`, `ChartHit.label` and `ChartHit.color`, for a mark that
  is a sector and has a name or a colour of its own.
- `ChartSeriesPainter.entries` and `ChartSeriesEntry`: the parts of a series
  that a legend lists one by one.
- `kChartAngle` and `kChartRadius`, the ids of the two scales of a polar
  chart.

## 0.2.1

No code changes. The description, the topics and the feature list at the top
of the README name what the package does in the words people search for:
real-time data, time series, large datasets, stacked and horizontal bars. The
topic `charts` replaces `data-visualization`.

## 0.2.0

Horizontal bars, stacked areas, data labels, a legend, an appear animation,
reference lines, minor ticks and candle styles. A few parameters have new
names; the old ones keep working until 0.3.0.

### Breaking

- The library no longer exports its render objects and their parent data:
  `RenderChartLayout`, `RenderChartStack`, `RenderChartAxis`,
  `RenderChartPaint`, `RenderChartLayoutBuilder`, `ChartLayoutParentData`,
  `ChartStackParentData`, `ChartAxisParentData`, `ChartPlacement` and
  `ChartAxisChildKind`. They were implementation details; the widgets that
  create them are unchanged.
- `ChartController.scale(id)` fails an assertion for a scale the chart does
  not have, once a chart uses the controller. It used to create that scale
  silently, which hid a mistyped `xScale` or `yScale`. Before a chart uses
  the controller, scales are still created on demand.

### Renamed

The old names keep working and are marked as deprecated. They are removed in
0.3.0. After this, `width` always means a stroke width in logical pixels.

| Old | New |
|---|---|
| `BarSeries.width`, `CandlestickSeries.width` | `widthFactor` |
| `BarSeries.radius` | `cornerRadius` |
| `ScatterSeries.radius` | `pointRadius` |
| `Chart.scales` | `Chart.yScales` |
| `formatNumber`, `niceStep` | `ChartTicks.formatNumber`, `ChartTicks.niceStep` |

The painters of the three series are renamed in the same way.

### Changed

- A series without a `color` takes the colour the palette of the chart theme
  has for its place in the chart: the first series the first colour, the
  second the next, whether a series is visible or not. Until now every such
  series took the first colour, so a chart with several of them changes its
  colours. Give a series a `color` to keep it.
- `ChartController.series` lists the series in paint order. A series added in
  front of others on a rebuild used to come last.
- `ChartSeries.color` of a series without a colour is its palette colour, also
  for a `ChartPaint` with a painter of your own, where it used to be null.
- `color` of `LineSeriesPainter`, `BarSeriesPainter` and `ScatterSeriesPainter`
  is optional and nullable. Null paints with `ChartPaintContext.seriesColor`.
- `ChartSeries`, the view of a series that the controller hands out, has two
  new members, `listed` and `visitMarks`.
- `ChartHitMode` has a third value, `nearestY`. A `switch` over the modes in a
  series of your own needs a case for it; a series whose rows run along x
  adds no hit there.
- The default tooltip shows `ChartHit.value`, which is `y` for everything
  except horizontal bars.

### Fixed

- A dashed `LineSeries` keeps its dashes in place while it is panned. They
  used to jump along the line whenever a row left the window.

### Gallery

- A2 picks the nearest star in both dimensions, A11 grows its series in, A14
  has minor ticks, A17 draws its threshold with `ChartReferenceLine`, A19
  lays its bars down and labels them, and A20 uses `ChartLegend`.

### New

- Horizontal bars: `BarSeries(direction: Axis.horizontal)`. The rows run
  along the vertical scale and the values along the horizontal one; stacks,
  offsets, rounded ends and per-bar colours work as for columns. Use
  `ChartCrosshair(mode: ChartHitMode.nearestY)` with it. With only y to pan,
  `ChartWheelAction.pan` scrolls the rows.
- Stacked areas: `LineSeries(baseColumn:)` fills between the line and
  another value column, and takes the layers of `ChartData.stacked` as
  `BarSeries` does. Such a series draws every visible row; it is not reduced
  to the extremes of each pixel column.
- `ChartData.stacked(layers, diverging: true)` stacks negative values
  downwards from zero, for stacks with gains and losses.
- `ChartDataLabels`: a layer that writes the value next to every visible
  data point of bars in both directions, lines, scatter plots and
  candlesticks, with `format`, `position` (outside, inside or centred),
  overlap hiding and a limit (`maxLabels`, 250) above which it draws none.
  A series of your own gets labels by overriding
  `ChartSeriesPainter.visitMarks`.
- `ChartLegend`: the colour and label of every series, for a side slot of
  the chart or anywhere else with the chart's controller. It is complete on
  the first frame, wraps, dims hidden series and reports taps
  (`onSeriesTap`), so your state keeps deciding which series is visible.
- `ChartAppear`: wrap a series or a whole chart, and its series grow, are
  uncovered or fade in when first shown (`ChartAppearEffect.growY`, `growX`,
  `reveal`, `fade`). Only the painting is animated: ranges and hits are
  final from the first frame, so the axes stand still, and a series of your
  own gets it too. It is skipped under reduced motion.
- `ChartReferenceLine.y(value)` and `.x(value)`: a line across the plot at a
  threshold, a target or an average, with an optional dash pattern and a
  label widget that follows the line. `includeInRange` widens automatic
  ranges to show it.
- Minor ticks: `LinearTicks(minorCount:)`, `LogTicks(minor:)` and
  `BandTicks(minor:)`. An axis draws a short mark at each
  (`ChartAxis.minorTickLength`), and `ChartGrid(minor: true)` a fainter line.
  They are in `ChartScaleView.minorTicks`; ticks of your own provide them by
  overriding `ChartTicks.generateMinor`.
- `CandlestickSeries(style:)`: `CandleStyle.hollow` outlines the candles that
  close at or above their open, `CandleStyle.ohlc` draws OHLC bars. Both are
  still two draw calls per frame.
- `ChartCrosshair(mode:)`: `ChartHitMode.nearest` snaps to the closest point
  in both dimensions, so a tooltip on a scatter plot shows the dot under the
  pointer. `ChartHitMode.nearestY` snaps along y, for horizontal bars. The
  mode is stored in `ChartFocus.mode`, and `ChartController.hitsFor(focus)`
  returns the data points a focus stands for. `snapDistance` limits how far
  the focus snaps.
- `ChartTooltip(yScale:)`, for a focus measured on another vertical scale.
- `dash` on `ChartGrid` and `ChartCrosshair`. For painters of your own,
  `ChartPainter.dashPath` cuts a path into dashes and
  `ChartPainter.drawDashedLine` draws a dashed straight line in one call.
- `clip` on `BarSeries`, `ScatterSeries` and `CandlestickSeries`, as on
  `LineSeries`.

For series and painters of your own:

- `ChartPaintContext.seriesColor`: the colour of the layer being painted, for
  painters of your own.
- `ChartHit.base`, `ChartHit.valueAxis`, `ChartHit.value` and
  `ChartHit.argument`. A bar's hit carries the value it starts from, so a
  tooltip can show the size of one layer of a stack.
- `ChartPaint(listed: false)`, for a helper layer that counts for automatic
  ranges but is no series to a legend. `ChartSeries.listed` reports it.
- `ChartController.seriesRepaint`: notifies at once when a series changes
  what it shows, as the `repaint` of a painter that draws what the series
  show.

## 0.1.1

Fixes. Nothing is removed or renamed.

- Log scales: a log axis no longer gets stuck on the window 1 to 10 when the
  data, a bar's baseline of 0 or `includeZero` brings in a value of zero or
  less. Such values are missing data: automatic ranges leave them out, lines
  break there, and bars and filled areas grow from the edge of the plot. The
  fitted window reaches to the next power of the base below the smallest
  value, so the smallest bar still has a length.
- Infinite values are missing data as well. One of them used to send every
  automatic range to its fallback.
- `LineSeries`: zoomed far into sparse data, a stepped line and its fill drew
  the first run at the wrong height. A smooth line changed shape at the plot
  edges while panning, was drawn straight between two rows that bracket the
  window, and did not match `valueAt`.
- `LineSeries.dash` is compared by value, so a list written in `build` no
  longer repaints the series on every rebuild.
- `TimeTicks`: steps of one and two weeks fall on Mondays instead of
  Thursdays. In local time, steps of several days stay at midnight and steps
  of 3, 6 and 12 hours stay on the clock grid across a daylight saving change.
- Ticks set on a scale or an axis to change a spacing or a format keep what
  the scale knows: UTC on a UTC `TimeScale`, the base of a `LogScale`, the
  labels of a `BandScale`.
- `ChartLoader`: a failed load is reported to the new `onError` (or through
  `FlutterError.reportError`) and tried again when the window or the data
  changes; it used to leave that side loading for good. A load that says
  there is more but adds nothing is no longer repeated without end. A change
  of `xScale` is followed.
- `ChartPanZoom` removed while a finger is down releases its scales, which
  stayed marked as interacting, also on linked charts.
- `AnimatedChartData` respects reduced motion on first show too. Removing one
  that never animated no longer fails an assertion (seen on Flutter 3.41).
- An axis gutter that grew during a gesture shrinks when the gesture ends.
- `ChartData.setValue` updates the min/max index instead of rebuilding it,
  which makes a live last candle cheap on large stores.
- `FixedRange`, `FollowRange`, `LogScale` and `ChartLimits` assert
  configurations that cannot work, such as a range the wrong way round or a
  logarithm base of 1. In release builds such values no longer throw later.

New, for custom scales and series: `ChartScale.domain`,
`ChartScale.resolveTicks`, `ChartData.valueExtent(within:)` and
`ChartData.xExtentWithin`. A series' `bounds` should leave out values outside
the window it is given in each dimension, as the built-in ones now do.

## 0.1.0

First release.

- `Chart`: one widget for every kind of chart. It has named scales, four side
  slots that take any widget, and a list of children that share one
  data-space view.
- `ChartController` and `ChartScaleController`: the visible window per scale,
  readable, settable, animatable and listenable. Scale controllers and the
  crosshair focus can be shared between charts.
- Scales: linear, logarithmic, time and band, with fit, fit-visible, fixed and
  follow range policies. Custom scales subclass `ChartScale`.
- Widgets in data space: `ChartPositioned`, `ChartLayoutBuilder`,
  `ChartAxis` with widget labels and `ChartAxisMarker`.
- Painting: `ChartPaint` with `ChartPainter` and `ChartSeriesPainter`.
- Series: `LineSeries`, `BarSeries`, `ScatterSeries` and `CandlestickSeries`.
- Behaviors: `ChartPanZoom`, `ChartCrosshair`, `ChartTooltip`, `ChartLoader`
  and `AnimatedChartData`. Custom ones use `ChartGestureDetector`.
- `ChartData`: typed columns that grow at both ends, with an index for fast
  extent queries.
- An example gallery with one demo for each of 26 aspects.
