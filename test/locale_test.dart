import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

const ChartLocaleData _german = ChartLocaleData.symbols(
  decimal: ',',
  group: '.',
  months: <String>[
    'Jan', 'Feb', 'März', 'Apr', 'Mai', 'Juni', 'Juli', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez', //
  ],
  weekdays: <String>['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
  dayFirst: true,
);

// The formatters of the README, for a locale of the `intl` package.
ChartLocaleData _intl(String tag) => ChartLocaleData(
  number: (double value, int decimals) =>
      NumberFormat.decimalPatternDigits(locale: tag, decimalDigits: decimals).format(value),
  date: (DateTime time, String pattern) => DateFormat(pattern, tag).format(time),
);

List<String> _texts(WidgetTester tester) => <String>[
  for (final Element e in find.byType(Text).evaluate()) (e.widget as Text).data ?? '',
];

void main() {
  group('ChartLocaleData', () {
    test('the default writes numbers with a point and dates in English', () {
      const ChartLocaleData locale = ChartLocaleData();
      expect(locale.number(1234.5, 1), '1234.5');
      expect(locale.number(-0.04, 1), '0.0', reason: 'no sign on a zero');
      final DateTime t = DateTime(2026, 3, 9, 15, 4, 5, 67);
      expect(locale.date(t, ChartLocaleData.year), '2026');
      expect(locale.date(t, ChartLocaleData.month), 'Mar');
      expect(locale.date(t, ChartLocaleData.monthYear), 'Mar 2026');
      expect(locale.date(t, ChartLocaleData.monthDay), 'Mar 9');
      expect(locale.date(t, ChartLocaleData.fullDate), 'Mar 9, 2026');
      expect(locale.date(t, ChartLocaleData.weekdayDate), 'Mon, Mar 9, 2026');
      expect(locale.date(t, ChartLocaleData.time), '15:04');
      expect(locale.date(t, ChartLocaleData.timeSeconds), '15:04:05');
      expect(locale.date(t, ChartLocaleData.seconds), '05.067');
      expect(locale.date(t, 'another'), '2026-03-09');
    });

    test('formatNumber picks the decimals, and never writes a negative zero', () {
      const ChartLocaleData locale = ChartLocaleData();
      expect(locale.formatNumber(2.5, step: 2.5), '2.5');
      expect(locale.formatNumber(5, step: 2.5), '5.0');
      expect(locale.formatNumber(0.25, step: 0.25), '0.25');
      expect(locale.formatNumber(3), '3');
      expect(locale.formatNumber(3.14159), '3.14');
      expect(locale.formatNumber(0.5), '0.500');
      expect(locale.formatNumber(123.456), '123.5');
      expect(locale.formatNumber(-0.0001, step: 0.5), '0.0');
      expect(locale.formatNumber(-0.4, decimals: 0), '0');
      expect(locale.formatNumber(double.nan), '');
      expect(locale.formatNumber(double.infinity), '');
      // The same texts as before there was a locale.
      for (final double v in <double>[0, 1, -1, 0.1, 12.5, 1e6, -3.75, 99.99, 1e-4]) {
        expect(ChartTicks.formatNumber(v), locale.formatNumber(v));
        expect(ChartTicks.formatNumber(v, step: 0.5), locale.formatNumber(v, step: 0.5));
      }
    });

    test('the default groups the digits of a long number, and leaves a year alone', () {
      const ChartLocaleData locale = ChartLocaleData();
      expect(locale.formatNumber(2026), '2026');
      expect(locale.formatNumber(9999), '9999');
      expect(locale.formatNumber(10000), '10,000');
      expect(locale.formatNumber(-1234567.25), '-1,234,567.3');
      expect(locale.formatNumber(123456, decimals: 2), '123,456.00');
      expect(locale.number(1e21, 0), '1e+21', reason: 'too long for digits');
      expect(ChartTicks.formatNumber(250000), '250,000');
      // Beside longer numbers four digits are grouped as well.
      expect(locale.formatNumber(5000, among: 20000), '5,000');
      expect(locale.formatNumber(5000, among: -20000), '5,000');
      expect(locale.formatNumber(5000, among: 9000), '5000');
      expect(locale.formatNumber(500, among: 20000), '500');
      // An app has rules of its own.
      const ChartLocaleData plain = ChartLocaleData.symbols();
      expect(plain.formatNumber(5000, among: 20000), '5000');
      expect(plain.formatNumber(1234567), '1234567');
      expect(_intl('en').formatNumber(5000), '5,000');
      expect(
        ChartLocaleData(
          number: (double value, int decimals) => '<${value.round()}>',
        ).formatNumber(5000, among: 20000),
        '<5000>',
      );
    });

    test('a small number is not written as zero', () {
      const ChartLocaleData locale = ChartLocaleData();
      expect(locale.formatNumber(0.05), '0.050');
      expect(locale.formatNumber(0.0123), '0.012');
      expect(locale.formatNumber(0.004), '0.0040');
      expect(locale.formatNumber(0.0004), '0.00040');
      expect(locale.formatNumber(-0.0000025), '-0.0000025');
      expect(locale.formatNumber(1e-17), '0.000', reason: 'the error of a calculation');
    });

    test('symbols leave a number that is too long for digits as it is', () {
      expect(_german.number(1e21, 0), '1e+21');
      expect(_german.number(double.infinity, 0), 'Infinity');
    });

    test('symbols give a language without the intl package', () {
      expect(_german.number(1234567.891, 2), '1.234.567,89');
      expect(_german.number(-1234.5, 1), '-1.234,5');
      expect(_german.number(999, 0), '999');
      expect(_german.number(1000, 0), '1.000');
      expect(_german.number(-0.04, 1), '0,0');
      expect(_german.number(0.5, 3), '0,500');
      expect(_german.number(1e25, 0), isNot(contains('.')), reason: 'an exponent is left alone');
      expect(const ChartLocaleData.symbols(decimal: ',').number(1234.5, 1), '1234,5');
      expect(const ChartLocaleData.symbols(group: ' ').number(12345, 0), '12 345');
      final DateTime t = DateTime(2026, 3, 9, 15, 4, 5);
      expect(_german.date(t, ChartLocaleData.month), 'März');
      expect(_german.date(t, ChartLocaleData.monthDay), '9 März');
      expect(_german.date(t, ChartLocaleData.monthYear), 'März 2026');
      expect(_german.date(t, ChartLocaleData.fullDate), '9 März 2026');
      expect(_german.date(t, ChartLocaleData.weekdayDate), 'Mo 9 März 2026');
      expect(_german.date(t, ChartLocaleData.time), '15:04');
    });

    test('two are equal when their formatters are', () {
      String number(double value, int decimals) => '$value';
      expect(const ChartLocaleData(), const ChartLocaleData());
      expect(ChartLocaleData(number: number), ChartLocaleData(number: number));
      expect(ChartLocaleData(number: number), isNot(const ChartLocaleData()));
      expect(
        const ChartLocaleData.symbols(decimal: ','),
        const ChartLocaleData.symbols(decimal: ','),
      );
      expect(
        const ChartLocaleData.symbols(decimal: ','),
        isNot(const ChartLocaleData.symbols(decimal: ',', group: '.')),
      );
      expect(const ChartLocaleData.symbols(), isNot(const ChartLocaleData()));
      expect(
        ChartLocaleData.symbols(months: List<String>.of(_monthsOf(_german))),
        ChartLocaleData.symbols(months: _monthsOf(_german)),
      );
    });

    test('the formatters of the intl package understand every pattern', () async {
      await initializeDateFormatting('de');
      await initializeDateFormatting('en_US');
      final ChartLocaleData de = _intl('de');
      final ChartLocaleData us = _intl('en_US');
      expect(de.number(1234.5, 1), '1.234,5');
      expect(us.number(1234.5, 2), '1,234.50');
      expect(de.formatNumber(-0.0001, step: 0.5), '0,0');
      final DateTime t = DateTime(2026, 3, 9, 15, 4, 5, 67);
      expect(de.date(t, ChartLocaleData.year), '2026');
      expect(de.date(t, ChartLocaleData.month), 'Mär');
      expect(de.date(t, ChartLocaleData.monthYear), 'März 2026');
      expect(de.date(t, ChartLocaleData.monthDay), '9. März');
      expect(de.date(t, ChartLocaleData.fullDate), '9. März 2026');
      expect(de.date(t, ChartLocaleData.weekdayDate), 'Mo., 9. März 2026');
      expect(de.date(t, ChartLocaleData.time), '15:04');
      expect(de.date(t, ChartLocaleData.timeSeconds), '15:04:05');
      expect(de.date(t, ChartLocaleData.seconds), '05.067');
      expect(us.date(t, ChartLocaleData.monthDay), 'Mar 9');
      expect(us.date(t, ChartLocaleData.fullDate), 'Mar 9, 2026');
      expect(us.date(t, ChartLocaleData.time), matches(RegExp(r'^3:04\sPM$')));
    });
  });

  group('Ticks', () {
    ChartTickContext context(double min, double max, {ChartLocaleData? locale}) => ChartTickContext(
      min: min,
      max: max,
      extent: 400,
      direction: Axis.horizontal,
      locale: locale ?? const ChartLocaleData(),
    );

    test('linear, fixed and logarithmic ticks write numbers as the locale does', () {
      expect(
        const LinearTicks().generate(context(0, 2, locale: _german)).map((ChartTick t) => t.label),
        <String>['0,0', '0,5', '1,0', '1,5', '2,0'],
      );
      expect(const LinearTicks().generate(context(0, 20000, locale: _german)).last.label, '20.000');
      expect(
        const FixedTicks(<double>[
          0.25,
          1500,
        ]).generate(context(0, 2000, locale: _german)).map((ChartTick t) => t.label),
        <String>['0,250', '1.500'],
      );
      expect(
        const LogTicks()
            .generate(context(0.01, 10000, locale: _german))
            .map((ChartTick t) => t.label),
        <String>['0,01', '1', '100', '10.000'],
      );
      expect(
        const BandTicks()
            .generate(context(-0.5, 2.5, locale: _german))
            .map((ChartTick t) => t.label),
        <String>['0', '1', '2'],
      );
    });

    test('all labels of an axis that reaches 10,000 are grouped', () {
      List<String> labels(
        double max, {
        ChartLocaleData locale = const ChartLocaleData(),
      }) => <String>[
        for (final ChartTick tick in const LinearTicks(spacing: 80).generate(
          ChartTickContext(min: 0, max: max, extent: 400, direction: Axis.vertical, locale: locale),
        ))
          tick.label,
      ];
      expect(labels(20000), <String>['0', '5,000', '10,000', '15,000', '20,000']);
      expect(labels(8000), <String>['0', '2000', '4000', '6000', '8000']);
      expect(labels(20000, locale: _german), <String>['0', '5.000', '10.000', '15.000', '20.000']);
    });

    test('a format of the ticks goes before the locale', () {
      String own(double v) => '<$v>';
      expect(
        LinearTicks(format: own).generate(context(0, 2, locale: _german)).first.label,
        '<0.0>',
      );
      expect(
        TimeTicks(
          utc: true,
          format: (DateTime t, ChartTimeUnit unit, bool boundary) => 'x',
        ).generate(context(0, 86400e3 * 30, locale: _german)).first.label,
        'x',
      );
    });

    test('time ticks ask the locale for the pattern of their step', () {
      final List<String> asked = <String>[];
      final ChartLocaleData spy = ChartLocaleData(
        date: (DateTime time, String pattern) {
          asked.add(pattern);
          return pattern;
        },
      );
      double at(int y, [int mo = 1, int d = 1, int h = 0, int mi = 0, int s = 0, int ms = 0]) =>
          DateTime.utc(y, mo, d, h, mi, s, ms).millisecondsSinceEpoch.toDouble();
      Set<String> patterns(double from, double to) {
        asked.clear();
        const TimeTicks(utc: true).generate(context(from, to, locale: spy));
        return asked.toSet();
      }

      expect(patterns(at(2000), at(2040)), <String>{ChartLocaleData.year});
      expect(patterns(at(2025, 11), at(2026, 3)), <String>{
        ChartLocaleData.month,
        ChartLocaleData.year,
      });
      expect(patterns(at(2025, 12, 29), at(2026, 1, 3)), <String>{
        ChartLocaleData.monthDay,
        ChartLocaleData.monthYear,
      });
      expect(patterns(at(2026, 1, 1, 20), at(2026, 1, 2, 4)), <String>{
        ChartLocaleData.time,
        ChartLocaleData.monthDay,
      });
      expect(patterns(at(2026, 1, 1, 0, 0, 0), at(2026, 1, 1, 0, 0, 4)), <String>{
        ChartLocaleData.timeSeconds,
      });
      expect(patterns(at(2026, 1, 1, 0, 0, 0, 0), at(2026, 1, 1, 0, 0, 0, 40)), <String>{
        ChartLocaleData.seconds,
      });
      // The default texts are the ones of the static default format.
      final List<ChartTick> ticks = const TimeTicks(
        utc: true,
      ).generate(context(at(2025, 12, 29), at(2026, 1, 3)));
      // Two days apart at 400 px; the first of January is written with its year.
      expect(ticks.map((ChartTick t) => t.label), <String>['Dec 30', 'Jan 2026', 'Jan 3']);
      expect(
        TimeTicks.defaultFormat(DateTime.utc(2026, 1, 1), ChartTimeUnit.day, true),
        'Jan 2026',
      );
    });
  });

  group('Without a ChartLocale the digits of long numbers are grouped', () {
    testWidgets('in data labels, as on the axis the values are read from', (
      WidgetTester tester,
    ) async {
      // Painted texts cannot be read back, so the pictures are compared.
      Future<List<int>> picture(double top, {String Function(ChartHit mark)? format}) async {
        final int Function(int x, int y) pixel = await renderPixels(
          tester,
          Chart(
            x: const ChartScale.band(),
            y: LinearScale(range: FixedRange(0, top)),
            children: <Widget>[
              BarSeries(data: ChartData.fromValues(<double>[5000, 6000])),
              ChartDataLabels(format: format),
            ],
          ),
        );
        return <int>[
          for (int y = 0; y < 300; y++)
            for (int x = 0; x < 400; x++) pixel(x, y),
        ];
      }

      String grouped(ChartHit mark) => '${mark.value ~/ 1000},000';
      String plain(ChartHit mark) => '${mark.value.round()}';
      expect(await picture(12000), await picture(12000, format: grouped));
      expect(await picture(9000), await picture(9000, format: plain));
      expect(await picture(9000), isNot(await picture(9000, format: grouped)));
    });

    testWidgets('in the legends of a heatmap and a treemap', (WidgetTester tester) async {
      Future<List<String>> legend(Widget series) async {
        await tester.pumpWidget(
          host(
            Chart(
              x: const ChartScale.band(),
              y: const ChartScale.band(),
              top: const <Widget>[ChartLegend()],
              children: <Widget>[series],
            ),
          ),
        );
        await tester.pumpAndSettle();
        return _texts(tester);
      }

      ChartData cells(double most) => ChartData.fromRows(<List<double>>[
        <double>[0, most / 4],
        <double>[most / 2, most],
      ]);
      expect(
        await legend(HeatmapSeries(data: cells(20000))),
        containsAll(<String>['0', '5,000', '10,000', '15,000', '20,000']),
      );
      expect(
        await legend(HeatmapSeries(data: cells(8000))),
        containsAll(<String>['0', '2000', '4000', '6000', '8000']),
      );
      expect(
        await legend(
          TreemapSeries(
            data: ChartData.fromValues(<double>[4000, 20000]),
            labels: const <String>['North', 'South'],
          ),
        ),
        containsAll(<String>['4,000', '12,000', '20,000']),
      );
    });
  });

  group('A ChartLocale above a chart', () {
    testWidgets('writes the labels of its axes', (WidgetTester tester) async {
      final ChartData data = ChartData.fromXY(
        <double>[
          for (int d = 1; d <= 5; d++) DateTime.utc(2026, 3, d).millisecondsSinceEpoch.toDouble(),
        ],
        <double>[0, 1200.5, 800, 2500, 1900],
      );
      Widget chart() => Chart(
        x: const ChartScale.time(utc: true),
        left: const <Widget>[ChartAxis()],
        bottom: const <Widget>[ChartAxis()],
        children: <Widget>[LineSeries(data: data)],
      );
      await tester.pumpWidget(host(chart()));
      expect(_texts(tester), containsAll(<String>['2000', 'Mar 2']));

      await tester.pumpWidget(host(ChartLocale(data: _german, child: chart())));
      expect(_texts(tester), containsAll(<String>['2.000', '2 März']));
      expect(_texts(tester), isNot(contains('2000')));

      // Back to the default when the locale goes.
      await tester.pumpWidget(host(chart()));
      expect(_texts(tester), containsAll(<String>['2000', 'Mar 2']));
    });

    testWidgets('writes the value of the default tooltip and the entries of a legend', (
      WidgetTester tester,
    ) async {
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      final ChartData bars = ChartData.fromValues(<double>[1234.5, 2000.25]);
      await tester.pumpWidget(
        host(
          ChartLocale(
            data: _german,
            child: Chart(
              controller: controller,
              x: const ChartScale.band(),
              children: <Widget>[
                BarSeries(data: bars, label: 'Sales'),
                const ChartCrosshair(),
                const ChartTooltip(),
              ],
            ),
          ),
        ),
      );
      controller.focus.value = const ChartFocus(x: 0);
      await tester.pumpAndSettle();
      expect(find.text('1.234,5'), findsOneWidget);

      final ChartData cells = ChartData.fromRows(<List<double>>[
        <double>[0, 2500],
        <double>[5000, 10000],
      ]);
      await tester.pumpWidget(
        host(
          ChartLocale(
            data: _german,
            child: Chart(
              x: const ChartScale.band(),
              y: const ChartScale.band(),
              top: const <Widget>[ChartLegend()],
              children: <Widget>[HeatmapSeries(data: cells)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_texts(tester), containsAll(<String>['0', '2.500', '5.000', '7.500', '10.000']));
    });

    testWidgets('writes data labels and the values in the tiles of a treemap', (
      WidgetTester tester,
    ) async {
      // Painted texts cannot be read back, so the locale keeps what it wrote.
      final List<String> written = <String>[];
      final ChartLocaleData spy = ChartLocaleData(
        number: (double value, int decimals) {
          final String text = _german.number(value, decimals);
          written.add(text);
          return text;
        },
      );
      final ChartData sales = ChartData.fromValues(<double>[1250.5, 3000]);
      await tester.pumpWidget(
        host(
          ChartLocale(
            data: spy,
            child: Chart(
              x: const ChartScale.band(),
              y: const LinearScale(range: FixedRange(0, 4000)),
              children: <Widget>[
                BarSeries(data: sales),
                const ChartDataLabels(),
              ],
            ),
          ),
        ),
      );
      expect(written, containsAll(<String>['1.250,5', '3.000']));

      written.clear();
      await tester.pumpWidget(
        host(
          ChartLocale(
            data: spy,
            child: Chart(
              top: const <Widget>[ChartLegend()],
              children: <Widget>[
                TreemapSeries(
                  data: ChartData.fromValues(<double>[1500.25, 900]),
                  labels: const <String>['North', 'South'],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // A value of a hundred or more is written with one decimal.
      expect(written, containsAll(<String>['1.500,3', '900']));
      // The legend of a treemap coloured by value.
      expect(_texts(tester), containsAll(<String>['900', '1.050', '1.500']));
    });

    testWidgets('writes the texts of a JsonChart; without one they are as before', (
      WidgetTester tester,
    ) async {
      const String description = '''
{
  "x": {"type": "time"},
  "series": [{"type": "line", "name": "Sales", "data": [["2026-03-02", 1200.5], ["2026-03-03", 900]]}]
}''';
      final ChartController controller = ChartController();
      addTearDown(controller.dispose);
      Widget chart() => JsonChart(description, controller: controller);
      await tester.pumpWidget(host(ChartLocale(data: _german, child: chart())));
      await tester.pumpAndSettle();
      controller.focus.value = ChartFocus(
        x: DateTime(2026, 3, 2).millisecondsSinceEpoch.toDouble(),
      );
      await tester.pumpAndSettle();
      expect(_texts(tester), containsAll(<String>['2 März 2026', '1.200,5']));

      await tester.pumpWidget(host(chart()));
      await tester.pumpAndSettle();
      controller.focus.value = ChartFocus(
        x: DateTime(2026, 3, 2).millisecondsSinceEpoch.toDouble(),
      );
      await tester.pumpAndSettle();
      expect(_texts(tester), containsAll(<String>['2026-03-02', '1200.5']));
    });

    testWidgets('a new locale writes the labels again', (WidgetTester tester) async {
      final ChartData data = ChartData.fromValues(<double>[0, 1.5, 3]);
      Widget chart(ChartLocaleData locale) => host(
        ChartLocale(
          data: locale,
          child: Chart(
            left: const <Widget>[ChartAxis()],
            children: <Widget>[LineSeries(data: data)],
          ),
        ),
      );
      await tester.pumpWidget(chart(const ChartLocaleData()));
      expect(_texts(tester), contains('1.5'));
      await tester.pumpWidget(chart(const ChartLocaleData.symbols(decimal: ',')));
      expect(_texts(tester), contains('1,5'));
      expect(_texts(tester), isNot(contains('1.5')));
    });
  });
}

List<String> _monthsOf(ChartLocaleData locale) => <String>[
  for (int m = 1; m <= 12; m++) locale.date(DateTime(2026, m), ChartLocaleData.month),
];
