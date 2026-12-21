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
