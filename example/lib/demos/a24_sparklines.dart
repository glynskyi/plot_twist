import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

import '../shared/fake.dart';

/// A24 — Five hundred rows of sparklines in a list. A `Sparkline` is a chart
/// with one series and nothing else: no gesture recognizers, tickers or
/// layers of its own, so a row of a list can hold two of them. Each row has
/// sixty days of a price, with a dot where it got to, and the changes of the
/// last twenty days as bars: gains up, losses down.
class SparklinesDemo extends StatefulWidget {
  const SparklinesDemo({super.key});

  @override
  State<SparklinesDemo> createState() => _SparklinesDemoState();
}

class _SparklinesDemoState extends State<SparklinesDemo> {
  static const Color green = Color(0xFF59A14F);

  // The prices of a row are made when it first scrolls into view, and kept.
  final Map<int, List<double>> prices = <int, List<double>>{};

  List<double> _prices(int index) =>
      prices[index] ??= walk(60, seed: index + 1, start: 50, volatility: 2);

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return ListView.builder(
      itemCount: 500,
      itemExtent: 44,
      itemBuilder: (BuildContext context, int index) {
        final List<double> price = _prices(index);
        final double change = price.last - price.first;
        // Decided on the rounded value, so a tiny loss reads +0.0, not -0.0.
        final bool up = change > -0.05;
        final Color color = up ? green : scheme.error;
        return Row(
          children: <Widget>[
            SizedBox(width: 90, child: Text('Ticker ${index + 1}')),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Sparkline(price, color: color, fill: true, points: SparklinePoints.last),
              ),
            ),
            const SizedBox(width: 16),
            SizedBox(
              width: 80,
              height: 24,
              child: Sparkline.bars(
                <double>[for (int i = 40; i < 60; i++) price[i] - price[i - 1]],
                color: green,
                negativeColor: scheme.error,
              ),
            ),
            SizedBox(
              width: 70,
              child: Text(
                '${up ? '+' : '-'}${change.abs().toStringAsFixed(1)}',
                textAlign: TextAlign.end,
                style: TextStyle(color: color),
              ),
            ),
          ],
        );
      },
    );
  }
}
