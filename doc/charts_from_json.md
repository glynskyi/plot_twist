# Charts from JSON

[Open the editor](https://glynskyi.github.io/plot_twist/#/a30), edit a
preset and choose **Copy main.dart**. In a Flutter project, run
`flutter pub add plot_twist`, replace `lib/main.dart` with the copied code
and run `flutter run`. The editor keeps the last valid chart visible while
you fix any errors and exports only the current valid description.

A `JsonChart` draws a chart from a description in JSON. The description says
what to show: the series, and where it matters the axes, a title and a
legend. The widget builds the same `Chart` or `PolarChart` you would write by
hand.

It is for charts that are not known when the app is built: the answer of a
language model, the response of a server, a file the user opens.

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
// `answer` is the text above, or the map it decodes to.
SizedBox(height: 280, child: JsonChart(answer))
```

![Seventeen charts, each drawn from one JSON object](screenshots/json_charts.png)

Each chart in the picture is one JSON object. They are the samples of
[`test/spec_samples.dart`](../test/spec_samples.dart), and
[A30 in the gallery](https://glynskyi.github.io/plot_twist/#/a30) has an
editor beside the chart.

There are three classes:

- `JsonChart(source)` is the widget. `source` is a JSON string, the map it
  decodes to, or a `ChartSpec`.
- `ChartSpec` reads and checks a description. `ChartSpec.check(source)`
  lists what is wrong with it, `ChartSpec.parse(source)` and
  `ChartSpec.tryParse(source)` read it once so that it can be passed around,
  and `ChartSpec.schema` is the JSON Schema of the format.
- `ChartSpecError` is one problem: a `path` such as `series[1].data[3]` and a
  `message` that says what was expected there.

## With a language model

**Give the model the format.** `ChartSpec.schema` is the JSON Schema of a
description as a `Map`, with a description of every property that is
written for a model to read. Only `series` is required, so a model writes
what the chart needs and nothing else. Put the schema where the service of
your model takes the schema of the arguments of a tool:

```dart
// The key that takes the schema has another name at each service.
final Map<String, Object?> tool = <String, Object?>{
  'name': 'show_chart',
  'description': 'Shows a chart to the user.',
  'parameters': ChartSpec.schema,
};
```

**Check the answer, and send what is wrong back.** A schema describes the
shape of a description. It cannot say that a pie is the only series of its
chart or that a radar series needs a value for each category, and a model
can miss the shape too. `ChartSpec.check` returns every problem it finds,
each as a line that says where it is and what was expected:

```dart
final List<ChartSpecError> errors = ChartSpec.check(answer);
if (errors.isEmpty) {
  setState(() => chart = answer);
} else {
  // The lines go back to the model as the result of its tool call.
  reply('This chart cannot be drawn:\n${errors.join('\n')}');
}
```

This description has three mistakes:

```json
{
  "title": "Revenue by quarter",
  "categorys": ["Q1", "Q2", "Q3", "Q4"],
  "series": [
    {"type": "bars", "name": "2025", "data": [9, 11, 12, 15]},
    {"type": "line", "name": "2026", "data": [12, "15", 14]}
  ]
}
```

and these are the lines for it:

```text
categorys: unknown property; did you mean "categories"?
series[0].type: expected one of "line", "area", "bar", "scatter", "candlestick", "heatmap", "calendar", "pie", "radar", "rose", "gauge", "treemap", "timeline", "histogram", got the string "bars"
series[1].data[1]: expected a number or null, got the string "15"
```

The check is strict about names: a property the format does not have is a
problem, not something to skip, so a model that invents `"smooth": true`
hears about `curve` instead of getting a chart without it. It is lenient
about wrapping: a string may be in a Markdown code fence, and a property
that is `null` counts as left out.

**While an answer is being written**, the text is not JSON yet, and a
`JsonChart` would list that as a problem. Give it an `errorBuilder` that
shows nothing, or keep the last description that could be drawn, as the
gallery demo does:

```dart
JsonChart(
  answer,
  errorBuilder: (BuildContext context, List<ChartSpecError> errors) => const SizedBox.shrink(),
)
```

A `JsonChart` never throws for a description. Without an `errorBuilder` it
shows the first problems as text in place of the chart.

### Modes that hold a model to the schema

Some services can hold a model to a schema exactly, and set conditions for
the schema. Two of them, as their documentation read on 17 December 2026:

- [OpenAI's Structured Outputs](https://developers.openai.com/api/docs/guides/structured-outputs)
  want every property of an object listed as required, with `null` allowed
  for a value that may be left out. `ChartSpec.strictSchema` is the format
  in that shape: every property is required, and one that `schema` lets a
  model leave out takes `null`, which reads as left out. An answer to it
  names every property, so it is longer.
- [Anthropic's strict tool use](https://platform.claude.com/docs/en/build-with-claude/structured-outputs)
  allows 24 optional properties and 16 with a choice of types in a request.
  `schema` has 88 optional properties and `strictSchema` as many with a
  choice, so there the format is a tool without `strict`.

In both cases check the answer as above. The rules that span several
properties are not in any schema.

## With GenUI

In [GenUI](https://pub.dev/packages/genui) a chart is one more item of the
catalog. Its properties are a chart description:

```dart
final CatalogItem chart = CatalogItem(
  name: 'Chart',
  dataSchema: Schema.fromMap(ChartSpec.schema),
  widgetBuilder: (CatalogItemContext item) {
    // What GenUI lets a model add to any component is not part of the chart.
    final Map<String, Object?> description = <String, Object?>{
      ...item.data as Map<String, Object?>,
    }..remove('weight')..remove('accessibility');
    return SizedBox(height: 280, child: JsonChart(description));
  },
);
```

`Schema` comes from `package:json_schema_builder`. The item was compiled
against genui 0.10.4 and built through its `Catalog` in a test, without a
model. plot_twist does not depend on GenUI.

## From a server or a file

- Pass the decoded map or the text. A `JsonChart` reads its description
  again only when it is given a different one, and it compares maps by what
  they hold, so decoding in a `build` method costs a comparison and keeps
  the chart. A different description makes a new chart, which draws its
  series in again.
- A description may say `"version": 1`. One that names another version is
  refused with a message that says so, which is how an app finds out that a
  server writes a format its plot_twist does not read.
- `ChartSpec.parse` throws a `ChartSpecException`, which is a
  `FormatException` with the list of `errors`. `ChartSpec.tryParse` returns
  null instead.

## The format

A description is one object. `series` is required; everything else has a
default.

| Property | Value | |
|---|---|---|
| `series` | list of series | What the chart draws, from back to front. |
| `title` | string | Written above the chart. |
| `description` | string | What the chart shows, for a screen reader. Defaults to the title. |
| `categories` | list of strings | The names of the positions: the bars of a bar chart, the slices of a pie, the corners of a radar chart, the columns of a heatmap, the tiles of a treemap of plain numbers. A series then gives one value for each name. For a timeline, its lanes. |
| `x` | axis | The axis the positions lie along. |
| `y` | axis | The value axis. |
| `y2` | axis | A second value axis on the right, for the series whose `axis` is `"y2"`. |
| `stacked` | boolean or `"percent"` | Use `true` for ordinary stacks or `"percent"` for 100% stacked bars, areas and rose series. Default `false`. |
| `horizontal` | boolean | The bars lie. For a chart of bars only. Default false. |
| `barWidth` | positive number | Fixed thickness of each bar in logical pixels. For horizontal bars and timelines this sets the height. Use on its own, without the two limits below. |
| `minBarWidth` | positive number | Lower limit on automatic thickness. Like a fixed width, a minimum can make adjacent bars overlap in a narrow plot. |
| `maxLabelWidth` | positive number | Maximum width of a radar or rose category label in logical pixels. |
| `maxLabelLines` | integer from 1 to 20 | Wrap radar or rose labels onto this many lines. Extra text ends in an ellipsis. |
| `maxBarWidth` | positive number | Upper limit on automatic thickness. Must be at least `minBarWidth` when both are set. |
| `legend` | `"top"`, `"bottom"`, `"left"`, `"right"`, `"none"` | Left out, the legend is below the chart when there are several named series, slices, groups of a treemap or bands of colour. |
| `tooltip` | boolean | The values under the pointer are shown. Default true. |
| `zoom` | boolean | The user can pan and zoom along x. Default false. |
| `grid` | boolean | Grid lines are drawn. Default true. |
| `animate` | boolean | The series are drawn in when the chart appears. Default true. |
| `colors` | list of colours | The colours of the series, or of the slices of a pie, in order. Left out, the chart uses the palette of the `ChartTheme` around it. |
| `referenceLines` | list of lines | Lines across the plot, such as a target. |
| `referenceBands` | list of bands | Shade a target range or a time interval behind the data. |
| `version` | `1` | The version of the format. |

A colour is a hex string: `"#RGB"`, `"#RRGGBB"`, or with the opacity last,
`"#RGBA"` and `"#RRGGBBAA"`.

### Series

Every series has a `type`. All but a gauge have `data`.

| `type` | A row of `data` | Properties of its own |
|---|---|---|
| `line` | `[x, y]` | `curve`, `width`, `dash`, `points`, `movingAverage`, `exponentialMovingAverage` |
| `area` | `[x, y]` or `[x, low, high]` | `curve`, `width`, `dash`, `points` |
| `bar` | `[x, y]` or `[x, low, high]` | |
| `scatter` | `[x, y]` or `[x, y, size]` | |
| `histogram` | A list of numbers, one per observation | `bins` or `binWidth` |
| `candlestick` | `[x, open, high, low, close]` | `style`, `upColor`, `downColor` |
| `heatmap` | a list of numbers for each row of cells | `rows`, `steps`, `min`, `max`, `colors` |
| `calendar` | `[date, value]` | `weekStart`, `steps`, `min`, `max`, `colors` |
| `pie` | `[name, value]` | `hole` |
| `radar` | `[name, value]` | `fill` |
| `rose` | `[name, value]` | |
| `gauge` | none: it has a `value` | `zones`, `needle` |
| `treemap` | `[name, value]` or `[name, value, group]` | `steps`, `min`, `max`, `colors` |
| `timeline` | `[lane, start, end]` or `[lane, start, end, label]` | |

Where a row starts with an x or a name, `data` may be plain numbers instead,
one for each position: `[12, 15, 9]`. A `null` among them leaves a gap. All
values of one series are written the same way, as rows or as numbers. A
timeline always has rows.

Lines, areas, bars, histograms, scatter plots and candlesticks can share a chart, and so
can radar and rose series, and timelines with each other. A pie, a heatmap,
a calendar and a treemap are the only series of their chart. Several gauges
make rings around one centre.

A treemap cuts its plot into tiles, each as large as its value. A row's
`group` is the name of a group or a list of names from the outermost group
in, such as `["Americas", "South"]`; the tiles of a group lie together under
its name, and a row without a group is in none. A value of zero, a negative
value and `null` have no tile. Each tile shows its name and its value, with
the prefix and suffix of `y`. The tiles of groups take the colours of the
chart, one for each outermost group, which the legend lists. Without groups,
or with `colors`, `steps`, `min` or `max`, the tiles are shaded by their
values, as the cells of a heatmap are. Plain numbers take their names from
`categories`.

A timeline lays a bar on its lane from its start to its end, both dates or
both numbers; an end before the start is a problem. The label of a row is
written at the start of its bar, shortened where the bar is short, and the
tooltip says when the bar starts and ends, and for dates how long it lasts.

The other properties of a series:

| Property | Value | |
|---|---|---|
| `name` | string | The name in the legend and the tooltip. |
| `color` | colour | Left out, the series takes the next colour of the palette. Not for a pie, whose slices take `colors` of the chart, or a candlestick. |
| `axis` | `"y"`, `"y2"` | The value axis the series is measured on. |
| `labels` | boolean | Each value is written at its mark. A pie writes the share of each slice beside it. Not for a treemap, whose tiles always show their values, or a timeline, whose bars show the labels of their rows. |
| `curve` | `"linear"`, `"smooth"`, `"step"` | How a line or an area joins its points. |
| `movingAverage` | integer from 1 to the number of rows | A line plots the mean of this many consecutive rows in x order, ending at the current row. A `null` starts the count again. Available from plot_twist 1.2.0. |
| `exponentialMovingAverage` | integer from 1 to the number of rows | A line starts at the mean of this many consecutive values in x order. Each new value has weight `2 / (period + 1)`. A `null` restarts the average. Use only one average per line. Available from plot_twist 1.5.0. |
| `width` | number | The width of a line. Default 2. |
| `dash` | boolean | The line is dashed. |
| `points` | boolean | The line has a dot on each point. |
| `bins` | integer from 1 to 10000 | Number of equal intervals from the smallest to the largest observation. |
| `binWidth` | positive number | Interval width in data units. Edges fall at multiples of the width. The width increases if needed to fit at most 10000 bins. |
| `style` | `"filled"`, `"hollow"`, `"ohlc"` | How a candlestick is drawn. |
| `upColor`, `downColor` | colour | The colours of a candlestick that closes at or above its open, and below it. |
| `rows` | list of strings | The names of the rows of a heatmap. |
| `steps` | 2 to 12 | The values of a heatmap, calendar or treemap fall into this many bands of colour, which the legend lists. |
| `min`, `max` | number | The values the first and the last colour of a heatmap, calendar or treemap stand for. |
| `colors` | list of colours | The colours of a heatmap, calendar or treemap, from its lowest value to its highest. |
| `weekStart` | `"monday"`, `"sunday"` | The first day of a week of a calendar. |
| `hole` | 0 to 0.9 | The hole of a doughnut, as a fraction of the radius. |
| `fill` | boolean | The shape of a radar series is filled. Default true. |
| `value` | number | The number a gauge shows. |
| `zones` | list of `{"from", "to", "color"}` | Coloured arcs along the scale of a gauge. |
| `needle` | boolean | A gauge points at its value with a needle. A gauge with zones always does. |

A property that does not belong to the type of its series is a problem, and
the message names the types it belongs to.

### Positions along x

How x is read follows from the data, unless `x.type` says it:

- With `categories`, the positions are those names. A row may name its
  category, `["Q2", 15]`, or give its place counted from 0.
- Rows whose x values are names make categories of them, in the order they
  first appear. Among names, and on an axis whose `x.type` is `"category"`, a
  number is a name too: `[2020, 5]` is the category "2020".
- Rows whose x values are all dates make a time axis. A date is a string
  such as `"2026-03-01"` or `"2026-03-01T14:30:00Z"`. One without a zone is
  local time. On a time axis a number is milliseconds since 1970.
- Plain numbers in a chart that has a bar make categories numbered from 1.
- Anything else is a linear axis.

Rows may come in any order; a series is sorted by x.

A timeline has lanes across instead of positions. `categories` name them
from the top down, or the rows do, in the order the lanes first appear in
all its series; a number is a name. The starts and ends lie along x: dates
make a time axis, on which a number is milliseconds since 1970, and numbers
a linear one. `x.type` may say `"time"` or `"linear"`.

### Axes

`x`, `y` and `y2` are objects with the same properties.

| Property | Value | |
|---|---|---|
| `type` | `"linear"`, `"log"`, `"time"`, `"category"` | How values are spaced. A value axis is linear or log. |
| `title` | string | Written beside the axis. |
| `min`, `max` | number, or a date on a time axis | The ends of the axis. Left out, the axis fits the data; an axis under bars or areas starts at zero. Not for a category axis. |
| `prefix`, `suffix` | string | Written before and after every value: `"$"`, `"%"`, `" km"`. |
| `reversed` | boolean | The values run the other way. |
| `show` | boolean | The axis and its labels are drawn. Default true. |

The prefix and suffix of `y` are written wherever a value is: on the axis,
in the tooltip, in data labels, in the middle of a gauge and beside the
slices of a pie.

Charts on a circle read part of `y` and have no `x`:

- A gauge runs from `y.min` to `y.max`, by default from 0 to 100. One end
  alone leaves the other at its default.
- A radar or rose chart takes its ends from `y.min` and `y.max`, and fits
  the data otherwise.
- A pie reads the prefix and suffix.

A treemap reads the prefix and suffix of `y` too, and has no `x`. A
timeline reads all of `x`, and of `y`, which is the axis of its lanes, only
`title` and `show`.

### Reference lines

A line has a `y` and lies across the plot at that value, or an `x` and
stands at that position: a number, a category or a date.

| Property | Value | |
|---|---|---|
| `y` or `x` | number, or for `x` a name or a date | Where the line is. |
| `label` | string | A short text at the line. |
| `color` | colour | |
| `dash` | boolean | Default true. |
| `axis` | `"y"`, `"y2"` | The value axis a horizontal line is measured on. |

### Reference bands

Since plot_twist 1.4.0, a chart of lines, areas, bars, scatter points or
candlesticks can shade intervals behind the series. In this example the
green strip marks the target range and the blue strip covers Tuesday.

```json
{
  "title": "Room temperature",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri"],
  "y": {"suffix": " °C"},
  "series": [{"type": "line", "points": true, "data": [19, 16, 23, 26, 22]}],
  "referenceBands": [
    {"y": [18, 24], "color": "#22C55E30", "label": "Comfort zone",
     "borderColor": "#008059", "borderWidth": 1.5, "dash": true},
    {"x": ["Tue", "Tue"], "color": "#4E79A722"}
  ]
}
```

Give each band exactly one pair, `x` or `y`. Write the lower end first,
even on a reversed axis. Both ends on a log scale must be positive.
For horizontal bars, `y` still means values and `x` still means positions.

| Property | Value | Effect |
|---|---|---|
| `y` | two numbers | The lower and upper limits of the target. |
| `x` | two numbers, ISO dates or category names | A position interval. Categories include both end cells. Repeat a name to shade just that cell. |
| `axis` | `"y"` or `"y2"` | Selects the value axis for a `y` pair. |
| `color` | colour | Fill colour with optional opacity last. The default is translucent. |
| `borderColor` | colour | Draws a line at each end. The default is a plain fill. |
| `borderWidth` | number from 0 to 24 | Width of both lines in logical pixels. Setting a width draws the edges, and zero hides them. |
| `dash` | boolean | Set to true for dashed edges. |
| `label` | string | Short text in the visible part of the band. |
| `includeInRange` | boolean | Include both ends when fitting an axis. Defaults to true for `y` and false for `x`. Explicit limits still apply. |

## Examples

Daily orders with two three-day averages. On Wednesday both lines start
at 12, the mean of 12, 9 and 15. On Thursday the simple average is 15
and the exponential average is halfway between 12 and 21, or 16.5.

```json
{
  "title": "Orders",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
  "series": [
    {"type": "bar", "name": "Daily orders", "data": [12, 9, 15, 21, 12, 18, 30]},
    {"type": "line", "name": "SMA 3", "movingAverage": 3, "dash": true,
     "data": [12, 9, 15, 21, 12, 18, 30]},
    {"type": "line", "name": "EMA 3", "exponentialMovingAverage": 3, "points": true,
     "data": [12, 9, 15, 21, 12, 18, 30]}
  ]
}
```

Bars and a line on two value axes, with a bar from a low to a high value:

```json
{
  "title": "Rain and temperature",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri"],
  "y": {"title": "Temperature", "suffix": "°"},
  "y2": {"suffix": " mm", "min": 0, "max": 10},
  "series": [
    {"type": "bar", "name": "Rain", "axis": "y2", "data": [2, 0, 5, 8, 1]},
    {"type": "bar", "name": "Min to max",
     "data": [["Mon", 11, 19], ["Tue", 12, 21], ["Wed", 9, 17], ["Thu", 8, 15], ["Fri", 10, 18]]},
    {"type": "line", "name": "Mean", "curve": "smooth", "points": true,
     "data": [15, 16.5, 13, 11.5, 14]}
  ],
  "referenceLines": [{"y": 6, "axis": "y2", "label": "Heavy rain"}]
}
```

A time series that can be panned and zoomed, with a line at a day:

```json
{
  "title": "Visitors",
  "zoom": true,
  "series": [
    {"type": "area", "name": "Visitors", "curve": "smooth",
     "data": [["2026-03-01", 120], ["2026-03-02", 180], ["2026-03-03", 160],
              ["2026-03-04", 240], ["2026-03-05", 210], ["2026-03-06", 300]]}
  ],
  "referenceLines": [{"x": "2026-03-05", "label": "Launch"}]
}
```

These horizontal stacks are up to 32 logical pixels high, with values inside each layer.

```json
{
  "title": "Sales by channel",
  "maxBarWidth": 32,
  "categories": ["Q1", "Q2", "Q3", "Q4"],
  "stacked": true,
  "horizontal": true,
  "series": [
    {"type": "bar", "name": "Online", "data": [5, 7, 8, 11], "labels": true},
    {"type": "bar", "name": "Retail", "data": [4, 4, 5, 6], "labels": true}
  ]
}
```

### 100% stacked charts

Since plot_twist 1.3.0, `"stacked": "percent"` shows each layer's
percentage at each position. The example below doubles the orders from
January to February while keeping the same 60/40 split.

```json
{
  "title": "Share of orders",
  "categories": ["Jan", "Feb", "Mar"],
  "stacked": "percent",
  "horizontal": true,
  "y": {"suffix": " orders"},
  "series": [
    {"type": "bar", "name": "Online", "data": [30, 60, 10], "labels": true},
    {"type": "bar", "name": "Retail", "data": [20, 40, 30], "labels": true}
  ]
}
```

Labels show each layer's percentage. The tooltip for January shows
`30 orders (60%)` and `20 orders (40%)`. On an axis with only percentage
stacks, the default range is 0–100 and ticks include a percent sign.
The axis prefix and suffix apply to the original counts in the tooltip.
Axis limits, reference lines and reference bands use percentage points.

Bars, areas and roses are grouped by type and value axis. Each group
has its own totals, including a group of one. A positive value on its
own takes 100%. A missing position, `null` or zero contributes nothing.
A zero total leaves the stack empty. Use non-negative values and a linear
value axis. For signed bars, keep `"stacked": true`.

### More examples

A scatter plot whose third value is the size of each bubble:

```json
{
  "x": {"title": "Height", "suffix": " cm"},
  "y": {"suffix": " kg"},
  "series": [
    {"type": "scatter", "name": "Group A",
     "data": [[160, 55, 3], [165, 62, 8], [170, 68, 5], [175, 72, 12]]}
  ]
}
```

Candlesticks:

```json
{
  "y": {"prefix": "$"},
  "series": [
    {"type": "candlestick", "name": "ACME", "style": "hollow",
     "data": [["2026-03-02", 10, 12, 9.5, 11.5], ["2026-03-03", 11.5, 12.5, 11, 11.2],
              ["2026-03-04", 11.2, 11.8, 10.2, 10.5], ["2026-03-05", 10.5, 11.9, 10.4, 11.7]]}
  ]
}
```

A doughnut with the share of each slice beside it:

```json
{
  "title": "Spending",
  "y": {"prefix": "€"},
  "series": [
    {"type": "pie", "hole": 0.6, "labels": true,
     "data": [["Rent", 1200], ["Food", 640], ["Travel", 310], ["Savings", 520]]}
  ]
}
```

### Histogram

Give a histogram the original observations on a linear x axis. It ignores
`null` samples and counts each remaining number once. A shared edge belongs
to the next bin. The last bin includes the maximum. These intervals contain
2, 3 and 2 calls. Choose either `binWidth` or `bins`, or omit both for an
automatic count.

```json
{
  "title": "Wait times",
  "x": {"suffix": " min"},
  "series": [{"type": "histogram", "name": "Calls", "binWidth": 5,
              "labels": true, "data": [10, 2, 15, 5, 6, null, 3, 5]}]
}
```

### Adaptive radar labels

Allow two lines for each long name. The same settings work on a rose chart.

```json
{
  "maxLabelWidth": 88,
  "maxLabelLines": 2,
  "categories": ["Top speed", "Driving range", "Seat comfort", "Purchase price", "Safety rating"],
  "y": {"min": 0, "max": 10},
  "series": [
    {"type": "radar", "name": "Model A", "data": [8, 6, 7, 4, 9]},
    {"type": "radar", "name": "Model B", "fill": false, "data": [5, 9, 6, 8, 6]}
  ]
}
```

A rose chart:

```json
{
  "y": {"suffix": " mm"},
  "categories": ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],
  "series": [{"type": "rose", "name": "Rain", "data": [78, 62, 55, 41, 48, 36]}]
}
```

A gauge is a ring with its value in the middle:

```json
{
  "title": "CPU load",
  "y": {"suffix": "%"},
  "series": [{"type": "gauge", "name": "Load", "value": 72}]
}
```

With zones it is a dial with a needle:

```json
{
  "y": {"min": 10, "max": 30, "suffix": " °C"},
  "series": [
    {"type": "gauge", "name": "Target", "value": 21,
     "zones": [{"from": 10, "to": 18, "color": "#4E79A7"},
               {"from": 18, "to": 24, "color": "#59A14F"},
               {"from": 24, "to": 30, "color": "#E15759"}]}
  ]
}
```

Several gauges are rings:

```json
{
  "y": {"suffix": "%"},
  "series": [
    {"type": "gauge", "name": "Stand", "value": 45},
    {"type": "gauge", "name": "Exercise", "value": 64},
    {"type": "gauge", "name": "Move", "value": 82}
  ]
}
```

A heatmap has a list of numbers for each of its rows, and `categories` name
its columns:

```json
{
  "categories": ["6:00", "12:00", "18:00"],
  "series": [
    {"type": "heatmap", "name": "Visits", "rows": ["Mon", "Tue"], "steps": 4, "labels": true,
     "data": [[4, 62, 55], [6, 70, 60]]}
  ]
}
```

A calendar lays days out in weeks. A day that is not listed counts as 0:

```json
{
  "title": "Commits",
  "series": [
    {"type": "calendar", "name": "Commits", "steps": 4, "color": "#2E7D32",
     "data": [["2026-01-05", 3], ["2026-01-06", 5], ["2026-02-10", 8], ["2026-03-31", 2]]}
  ]
}
```

A treemap whose tiles lie in groups, and groups in groups:

```json
{
  "title": "Population",
  "y": {"suffix": "m"},
  "series": [
    {"type": "treemap", "name": "Population",
     "data": [["Germany", 84, "Europe"], ["France", 68, "Europe"], ["Japan", 124, "Asia"],
              ["Brazil", 216, ["Americas", "South"]], ["Mexico", 129, ["Americas", "North"]]]}
  ]
}
```

A timeline of two series on the same lanes, with a label on each bar:

```json
{
  "title": "Release plan",
  "categories": ["Design", "Build", "Test"],
  "series": [
    {"type": "timeline", "name": "Done",
     "data": [["Design", "2026-03-02", "2026-03-09", "Sketches"],
              ["Build", "2026-03-09", "2026-03-20", "Backend"]]},
    {"type": "timeline", "name": "Planned",
     "data": [["Build", "2026-03-20", "2026-04-01", "App"],
              ["Test", "2026-03-25", "2026-04-08", "Beta"]]}
  ]
}
```

## What the widget adds

A `JsonChart` puts around the series what a chart usually has, so a
description stays short:

- Axes with ticks, and labels that turn on a crowded category axis.
- A tooltip with the values under the pointer or the last tap, written with
  their prefix and suffix. A single gauge has none: its value is in its middle.
- A legend when there is more than one named series or slice, when a
  treemap has groups, or when a heatmap, a calendar or a treemap shaded by
  its values has `steps`.
- The title above the chart, and the description as its label for a screen
  reader.
- An animation that draws the series in.
- The colours and text styles of the `ChartTheme` around it, as any
  plot_twist chart takes them.

Like a chart, it fills the space it is given. A calendar is the exception
where the height is free, as in a list: its days are squares, so its height
follows from its width. Where the height decides the size of a day, or the
weeks are few, the weeks stand at the start of the chart and the rest of its
width stays empty.

Pass a `controller` to observe or move the chart from outside, as with a
`Chart`.

## Limits

- A description is data. It has no widgets as tooltips or markers, no
  callbacks and no series of your own. For those, write the chart with the
  widgets: a `JsonChart` builds nothing else.
- A new description is a new chart. Values do not move from one description
  to the next, and a zoomed chart starts at its full range again.
- Pan and zoom are along x, in a chart with x and y axes and in a timeline.
- Numbers are written as the axis writes them, with the prefix and suffix
  and with commas from 10,000 on, and numbers and dates as the `ChartLocale`
  above the chart says. A description has no number formats of its own.
- A calendar has a value for a day. Write its dates without a time.
- A number may reach 1e21 on either side of zero, and a date lies in the
  years 1 to 9999. One beyond that is a problem `ChartSpec.check` lists.

## Validation and tests

The package tests validate sample descriptions against both JSON schemas
and draw them at three sizes. `test/json_doc_test.dart` exercises the examples
and error messages in this guide.

`test/json_chart_fuzz_test.dart` mutates 3,000 sample descriptions per run.
It checks that invalid input produces diagnostics and renders each accepted
chart at one of three sizes down to 120 by 80 pixels, with pointer interaction.
