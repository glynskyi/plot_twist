import 'dart:math' as math;

import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

/// A language of the demo: its name, its `intl` locale, which way it reads,
/// and the words of the chart in it.
typedef Language = (String name, String tag, TextDirection direction, String title, List<String>);

/// A33 — Locale, right to left and a theme from colours. A `ChartLocale`
/// above the chart writes every number and date of it — axes, tooltips,
/// legends — here with the formatters of the `intl` package. Under a
/// right-to-left `Directionality` the chart mirrors: time runs from the
/// right, the axis moves to the right side and the legend reads from the
/// right. `ChartThemeData.fromColors` makes the theme from the colour scheme
/// of the app, and the series take their colours from one seed colour.
class LocaleDemo extends StatefulWidget {
  const LocaleDemo({super.key});

  @override
  State<LocaleDemo> createState() => _LocaleDemoState();
}

class _LocaleDemoState extends State<LocaleDemo> {
  static const List<Language> languages = <Language>[
    ('English', 'en_US', .ltr, 'Electricity, MWh', <String>['Solar', 'Wind', 'Hydro']),
    ('Deutsch', 'de', .ltr, 'Strom, MWh', <String>['Sonne', 'Wind', 'Wasser']),
    ('العربية', 'ar_EG', .rtl, 'الكهرباء، ميغاواط ساعة', <String>['الشمس', 'الرياح', 'المياه']),
  ];
  static const List<Color> seeds = <Color>[
    Color(0xFF2F6FDE), Color(0xFF1E9E6A), Color(0xFFE0712B), Color(0xFF9B4FCF), //
  ];

  // The dates and month names of each language load once.
  final Future<void> ready = Future.wait(<Future<void>>[
    for (final Language l in languages) initializeDateFormatting(l.$2),
  ]);
  // A month of each source over 2026: the sun in summer, the wind in winter.
  final ChartData data = ChartData.from<int>(
    List<int>.generate(12, (int m) => m),
    x: (int m) => DateTime.utc(2026, m + 1).chartValue,
    y: (int m) => 250 + 1150 * math.pow(math.sin(math.pi * (m + 0.8) / 12), 2).toDouble(),
    more: <double Function(int)>[
      (int m) => 700 + 800 * math.pow(math.cos(math.pi * (m + 0.3) / 12), 2).toDouble(),
      (int m) => 520 + 380 * math.sin(math.pi * (m + 2) / 12),
    ],
  );
  Language language = languages.first;
  Color seed = seeds.first;

  static ChartLocaleData localeOf(String tag) => ChartLocaleData(
    number: (double value, int decimals) =>
        NumberFormat.decimalPatternDigits(locale: tag, decimalDigits: decimals).format(value),
    date: (DateTime time, String pattern) => DateFormat(pattern, tag).format(time),
  );

  @override
  void dispose() {
    data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            SegmentedButton<Language>(
              segments: <ButtonSegment<Language>>[
                for (final Language l in languages)
                  ButtonSegment<Language>(value: l, label: Text(l.$1)),
              ],
              selected: <Language>{language},
              onSelectionChanged: (Set<Language> s) => setState(() => language = s.first),
            ),
            for (final Color c in seeds)
              IconButton(
                tooltip: 'Seed colour',
                onPressed: () => setState(() => seed = c),
                icon: Icon(c == seed ? Icons.radio_button_checked : Icons.circle, color: c),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: FutureBuilder<void>(
            future: ready,
            builder: (BuildContext context, AsyncSnapshot<void> loaded) =>
                loaded.connectionState == .done ? chart(Theme.of(context)) : const SizedBox(),
          ),
        ),
      ],
    );
  }

  Widget chart(ThemeData theme) {
    final ColorScheme scheme = theme.colorScheme;
    return Directionality(
      textDirection: language.$3,
      child: ChartLocale(
        data: localeOf(language.$2),
        child: ChartTheme(
          data: ChartThemeData.fromColors(
            foreground: scheme.onSurface,
            labelColor: scheme.onSurfaceVariant,
            axisColor: scheme.outline,
            gridColor: scheme.outlineVariant,
            seed: seed,
            tooltipColor: scheme.inverseSurface,
            tooltipForeground: scheme.onInverseSurface,
            textStyle: theme.textTheme.bodySmall,
          ),
          child: Chart(
            x: const ChartScale.time(utc: true),
            y: const LinearScale(range: FitDataRange(includeZero: true, padding: 0.05)),
            top: <Widget>[Text(language.$4, style: theme.textTheme.titleSmall)],
            left: const <Widget>[ChartAxis()],
            bottom: const <Widget>[
              ChartAxis(),
              ChartLegend(alignment: .center),
            ],
            children: <Widget>[
              const ChartGrid(),
              for (int i = 0; i < 3; i++)
                LineSeries(data: data, column: i, label: language.$5[i], curve: .smooth),
              const ChartCrosshair(),
              const ChartTooltip(),
            ],
          ),
        ),
      ),
    );
  }
}
