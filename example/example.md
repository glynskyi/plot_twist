# Interactive line chart in Flutter

Run `flutter pub add plot_twist`, paste the example into `lib/main.dart` and
run `flutter run`. The chart starts with eight daily closing prices. Pinch or
scroll to zoom, drag to pan and double-tap to return to the full range. Tap a
price, or hover over it with a mouse, to read its date and value.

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

`TimeScale` uses milliseconds since the Unix epoch. `FitVisibleRange` adjusts
the Y axis to the prices in view. For streaming data, keep `prices` in state
and append each sample with `prices.add(time.chartValue, value)`.

## More examples

[Open all 40 demos](https://glynskyi.github.io/plot_twist/) in the browser.
Each demo has a source button and fits in a single Dart file.

- [Area chart with a nearest-point tooltip](https://glynskyi.github.io/plot_twist/#/a34) · **Source → Copy main.dart**
- [100% stacked bars and areas](https://glynskyi.github.io/plot_twist/#/a35) · Switch between orders and percentages.
- [Target bands](https://glynskyi.github.io/plot_twist/#/a36) · Compare temperatures with a target and highlight the hours the fan ran.
- [Exponential moving average](https://glynskyi.github.io/plot_twist/#/a37) · Toggle a slow request and compare the EMA and SMA over three, five or nine minutes.
- [Bar width in pixels](https://glynskyi.github.io/plot_twist/#/a38) · Zoom from a week to a weekend and compare automatic, capped and fixed widths.
- [Adaptive radar labels](https://glynskyi.github.io/plot_twist/#/a39) · Wrap long names around a radar or rose chart.
- [Histogram](https://glynskyi.github.io/plot_twist/#/a40) · Explore wait times by changing the interval and adding calls.
- [Line and bar chart with two Y axes](https://glynskyi.github.io/plot_twist/#/a11)
- [Live time series](https://glynskyi.github.io/plot_twist/#/a15)
- [Pie chart, gauge and radar chart](https://glynskyi.github.io/plot_twist/#/a21)
- [Live candles with volume and a moving average](https://glynskyi.github.io/plot_twist/#/a26)
- [Calendar heatmap](https://glynskyi.github.io/plot_twist/#/a29)
- [Interactive JSON editor](https://glynskyi.github.io/plot_twist/#/a30) · **Copy main.dart**
- [Treemap](https://glynskyi.github.io/plot_twist/#/a31)
- [Gantt chart](https://glynskyi.github.io/plot_twist/#/a32)

From a checkout of [the repository](https://github.com/glynskyi/plot_twist),
run the standalone example or the full gallery.

```sh
cd example
flutter run -t quick_start.dart
flutter run -d chrome
```
