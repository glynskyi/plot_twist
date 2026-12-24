import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'test_utils.dart';

List<double> _values(ChartTicks ticks, double min, double max, {double extent = 400}) => ticks
    .generate(ChartTickContext(min: min, max: max, extent: extent, direction: Axis.horizontal))
    .map((ChartTick t) => t.value)
    .toList();

// Logarithmic ticks whose base is not checked by a constructor.
class _UncheckedLogTicks extends LogTicks {
  const _UncheckedLogTicks(this._base);

  final double _base;

  @override
  double get base => _base;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ticks', () {
    test('linear ticks are nice numbers inside the window', () {
      expect(_values(const LinearTicks(), 0, 100), <double>[0, 25, 50, 75, 100]);
      expect(_values(const LinearTicks(), 3, 97), <double>[25, 50, 75]);
      expect(_values(const LinearTicks(), 0, 1), <double>[0, 0.25, 0.5, 0.75, 1]);
      expect(_values(const LinearTicks(), -0.3, 0.3, extent: 600).contains(0), isTrue);
    });

    test('linear tick labels carry just enough decimals', () {
      final List<ChartTick> ticks = const LinearTicks().generate(
        const ChartTickContext(min: 0, max: 1, extent: 400, direction: Axis.horizontal),
      );
      expect(ticks.map((ChartTick t) => t.label), <String>['0.00', '0.25', '0.50', '0.75', '1.00']);
    });

    test('log ticks sit on powers of the base', () {
      expect(_values(const LogTicks(), 1, 10000, extent: 600), <double>[1, 10, 100, 1000, 10000]);
      // Crowded decades are thinned out.
      expect(_values(const LogTicks(), 1, 10000, extent: 300), <double>[1, 100, 10000]);
      expect(_values(const LogTicks(), 1, 10, extent: 600), <double>[1, 2, 5, 10]);
      // Room for every mantissa.
      expect(_values(const LogTicks(), 1, 10, extent: 1000), <double>[
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
      ]);
      // Small values come out as the exact decimals, with labels to match.
      final List<ChartTick> small = const LogTicks().generate(
        const ChartTickContext(min: 0.001, max: 0.01, extent: 1000, direction: Axis.horizontal),
      );
      expect(small.map((ChartTick t) => t.label), contains('0.003'));
      expect(small.map((ChartTick t) => t.value), contains(0.003));
      // Narrower than the decade structure: linear steps instead of one lonely tick.
      expect(_values(const LogTicks(), 65, 190, extent: 1200), <double>[
        70,
        80,
        90,
        100,
        110,
        120,
        130,
        140,
        150,
        160,
        170,
        180,
        190,
      ]);
    });

    test('band ticks are whole numbers with category labels', () {
      final List<ChartTick> ticks = const BandTicks(labels: <String>['a', 'b', 'c']).generate(
        const ChartTickContext(min: -0.5, max: 2.5, extent: 300, direction: Axis.horizontal),
      );
      expect(ticks.map((ChartTick t) => t.label), <String>['a', 'b', 'c']);
    });

    test('time ticks change unit with the zoom level', () {
      final double start = DateTime.utc(2026, 1, 1).millisecondsSinceEpoch.toDouble();
      const TimeTicks ticks = TimeTicks(utc: true);
      final List<ChartTick> year = ticks.generate(
        ChartTickContext(
          min: start,
          max: start + 365 * 86400e3,
          extent: 800,
          direction: Axis.horizontal,
        ),
      );
      expect(year.first.label, '2026');
      expect(year[1].label, 'Apr');
      final List<ChartTick> day = ticks.generate(
        ChartTickContext(min: start, max: start + 86400e3, extent: 800, direction: Axis.horizontal),
      );
      expect(day.first.label, 'Jan 1');
      expect(day[1].label, '03:00');
    });

    // Ticks of [ticks] for a window of [days] days from [from], on an axis
    // wide enough for eight of them.
    List<DateTime> timeTicks(TimeTicks ticks, DateTime from, double days) => ticks
        .generate(
          ChartTickContext(
            min: from.millisecondsSinceEpoch.toDouble(),
            max: from.millisecondsSinceEpoch + days * 86400e3,
            extent: 800,
            direction: Axis.horizontal,
          ),
        )
        .map(
          (ChartTick t) => DateTime.fromMillisecondsSinceEpoch(t.value.round(), isUtc: ticks.utc),
        )
        .toList();

    test('weekly ticks fall on Mondays and do not move while panning', () {
      const TimeTicks ticks = TimeTicks(utc: true, spacing: 100);
      final DateTime start = DateTime.utc(2026, 3, 11); // a Wednesday
      for (final (double days, int step) in <(double, int)>[(56, 7), (112, 14)]) {
        final List<DateTime> first = timeTicks(ticks, start, days);
        expect(first.length, greaterThan(5));
        for (int i = 0; i < first.length; i++) {
          expect(first[i].weekday, DateTime.monday, reason: '${first[i]}');
          expect(first[i].hour, 0);
          if (i > 0) expect(first[i].difference(first[i - 1]).inDays, step);
        }
        // A window one day later shows the same ticks, as far as it reaches.
        final List<DateTime> later = timeTicks(ticks, start.add(const Duration(days: 1)), days);
        expect(later.toSet().intersection(first.toSet()).length, greaterThanOrEqualTo(5));
        expect(later.where((DateTime t) => t.weekday != DateTime.monday), isEmpty);
      }
      // Before 1970 as well.
      expect(timeTicks(ticks, DateTime.utc(1969, 6, 4), 56).first, DateTime.utc(1969, 6, 9));
    });

    // Local time has daylight saving here when the offset differs between
    // winter and summer. Without it the two tests below could not fail.
    final bool daylightSaving =
        DateTime(2026, 1, 15).timeZoneOffset != DateTime(2026, 7, 15).timeZoneOffset;
    final String? noDaylightSaving = daylightSaving
        ? null
        : 'the local time zone (${DateTime.now().timeZoneName}) has no daylight saving time';

    test('local ticks of several days sit at local midnight all year', () {
      const TimeTicks ticks = TimeTicks(spacing: 100);
      for (final (double days, int step) in <(double, int)>[(16, 2), (56, 7), (112, 14)]) {
        for (int month = 1; month <= 12; month++) {
          final List<DateTime> shown = timeTicks(ticks, DateTime(2026, month, 3, 7), days);
          expect(shown.length, greaterThan(5));
          for (int i = 0; i < shown.length; i++) {
            final DateTime t = shown[i];
            expect((t.hour, t.minute), (0, 0), reason: '$step-day ticks from month $month: $t');
            if (step >= 7) expect(t.weekday, DateTime.monday, reason: '$t');
            if (i > 0) {
              expect(
                DateTime.utc(t.year, t.month, t.day)
                    .difference(
                      DateTime.utc(shown[i - 1].year, shown[i - 1].month, shown[i - 1].day),
                    )
                    .inDays,
                step,
              );
            }
          }
        }
      }
    }, skip: noDaylightSaving);

    test('local ticks of several hours stay on the clock grid on every day of the year', () {
      const TimeTicks ticks = TimeTicks(spacing: 100);
      for (final (double days, int step) in <(double, int)>[(1, 3), (2, 6), (4, 12)]) {
        for (int day = 0; day < 365; day++) {
          final List<DateTime> shown = timeTicks(ticks, DateTime(2026, 1, 1 + day, 1, 20), days);
          expect(shown.length, greaterThanOrEqualTo(6), reason: 'day $day');
          for (int i = 0; i < shown.length; i++) {
            final DateTime t = shown[i];
            expect(t.hour % step, 0, reason: '$step-hour ticks from day $day: $t');
            expect(t.minute, 0);
            if (i > 0) expect(t.isAfter(shown[i - 1]), isTrue, reason: 'day $day: $t');
          }
        }
      }
    }, skip: noDaylightSaving);

    test('a date axis as wide as a phone has two labels wherever it is panned', () {
      final double start = DateTime.utc(2026, 1, 3, 5, 7, 11, 13).millisecondsSinceEpoch.toDouble();
      for (final TimeTicks ticks in const <TimeTicks>[TimeTicks(utc: true), TimeTicks()]) {
        for (double extent = 290; extent <= 430; extent += 14) {
          // From a hundredth of a second to three thousand years.
          for (double span = 10; span < 1e14; span *= 1.17) {
            for (int i = 0; i < 24; i++) {
              // Away from the night in October when the clocks go back.
              final double min = start + (span > 1e10 ? span : math.min(span, 8e9)) * i / 24;
              final int count = ticks
                  .generate(
                    ChartTickContext(
                      min: min,
                      max: min + span,
                      extent: extent,
                      direction: Axis.horizontal,
                    ),
                  )
                  .length;
              // At most one for every two thirds of the usual 84 pixels.
              expect(
                count,
                inInclusiveRange(2, (extent / 56).floor() + 1),
                reason: '$extent px, $span ms, moved by $i / 24 of it, UTC: ${ticks.utc}',
              );
            }
          }
        }
      }
    });

    test('panning a date axis does not change the step between its ticks', () {
      const TimeTicks ticks = TimeTicks(utc: true);
      final math.Random random = math.Random(3);
      final double start = DateTime.utc(2026).millisecondsSinceEpoch.toDouble();
      for (int round = 0; round < 2000; round++) {
        final double span = 1e2 * math.pow(10, random.nextDouble() * 10);
        final double extent = 260 + 900 * random.nextDouble();
        final double from = start + span * random.nextDouble();
        final double shift = span * random.nextDouble();
        List<double> shown(double min) => _values(ticks, min, min + span, extent: extent);
        // Where the two windows overlap they have the same ticks.
        expect(
          shown(from).where((double v) => v >= from + shift),
          shown(from + shift).where((double v) => v <= from + span),
          reason: '$extent px, $span ms from $from, moved by $shift',
        );
      }
    });

    test('a week on a phone is labelled every other day', () {
      // The quick start: eight days in a plot 300 pixels wide used to have one
      // label, the Monday in them.
      final double start = DateTime.utc(2026).millisecondsSinceEpoch.toDouble();
      final List<ChartTick> ticks = const TimeTicks(utc: true).generate(
        ChartTickContext(
          min: start,
          max: start + 7 * 86400e3,
          extent: 300,
          direction: Axis.horizontal,
        ),
      );
      expect(ticks.length, greaterThanOrEqualTo(3));
      expect(ticks[1].value - ticks[0].value, 2 * 86400e3);
    });

    test('a window further out than dates go has ticks as far as they go', () {
      for (final TimeTicks ticks in const <TimeTicks>[TimeTicks(utc: true), TimeTicks()]) {
        for (final double centre in <double>[0, 1.7e12, 8e15, 8.64e15, 1e16, 1e20]) {
          for (final double side in <double>[-1, 1]) {
            for (double span = 1e3; span < 1e300; span *= 31) {
              final double min = side * centre - span / 2;
              final double max = side * centre + span / 2;
              if (!(max > min)) continue;
              final List<ChartTick> shown = ticks.generate(
                ChartTickContext(min: min, max: max, extent: 400, direction: Axis.horizontal),
              );
              final String reason = '$span ms around ${side * centre}';
              expect(shown.length, lessThan(12), reason: reason);
              for (int i = 0; i < shown.length; i++) {
                expect(shown[i].value, inInclusiveRange(min, max), reason: reason);
                expect(shown[i].label, isNotEmpty, reason: reason);
                if (i > 0) expect(shown[i].value, greaterThan(shown[i - 1].value), reason: reason);
              }
            }
          }
        }
        // Ten thousand years have labels, not only the last hundred of them.
        expect(_values(ticks, 1.7e12 - 1.5e14, 1.7e12 + 1.5e14).length, inInclusiveRange(3, 6));
      }
      expect(TimeScale.dateOf(1e18, utc: true), DateTime.utc(275760, 9, 13));
      expect(TimeScale.dateOf(-1e18, utc: true).year, -271821);
    });

    test('numbers too large for an int have nice ticks', () {
      for (int power = -300; power <= 300; power++) {
        // Read rather than computed, for the double closest to it.
        expect(
          ChartTicks.niceStep(double.parse('3e$power')) / double.parse('5e$power'),
          moreOrLessEquals(1, epsilon: 1e-12),
          reason: '3e$power',
        );
      }
      expect(_values(const LinearTicks(), 0, 6.02214076e23), <Matcher>[
        for (int i = 0; i <= 3; i++) moreOrLessEquals(i * 2e23, epsilon: 1e10),
      ]);
      expect(_values(const LinearTicks(), -1e300, 1e300).length, inInclusiveRange(3, 9));
    });

    test('a window of more bands than can be counted ends', () {
      for (double half = 1e3; half < 1e300; half *= 1e3) {
        final List<double> shown = _values(const BandTicks(), -half, half);
        expect(shown.length, lessThan(12), reason: '$half');
      }
      expect(_values(const BandTicks(), double.negativeInfinity, double.infinity), isEmpty);
      expect(_values(const BandTicks(), double.nan, 1), isEmpty);
    });

    test('a logarithmic window wider than a double reaches has no ticks', () {
      const LogTicks ticks = LogTicks(minor: true);
      for (final (double min, double max) in <(double, double)>[
        (1, double.infinity),
        (0, 1e10),
        (0, double.infinity),
      ]) {
        final ChartTickContext context = ChartTickContext(
          min: min,
          max: max,
          extent: 400,
          direction: Axis.horizontal,
        );
        expect(ticks.generate(context), isEmpty);
        expect(ticks.generateMinor(context, const <ChartTick>[]), isEmpty);
      }
      expect(_values(ticks, 1e-300, 1e300).length, inInclusiveRange(3, 9));
    });
  });

  group('scale configuration', () {
    test('ticks set on a scale inherit what the scale knows', () {
      // UTC, when the scale is in UTC.
      const TimeScale time = TimeScale(utc: true, ticks: TimeTicks(spacing: 120));
      final TimeTicks timeTicks = time.effectiveTicks as TimeTicks;
      expect(timeTicks.utc, isTrue);
      expect(timeTicks.spacing, 120);
      expect(
        (const TimeScale(ticks: TimeTicks(utc: true)).effectiveTicks as TimeTicks).utc,
        isTrue,
      );
      expect((const TimeScale(ticks: TimeTicks()).effectiveTicks as TimeTicks).utc, isFalse);
      final double midnight = DateTime.utc(2026, 3, 1).millisecondsSinceEpoch.toDouble();
      for (final double value in _values(time.effectiveTicks, midnight, midnight + 4 * 86400e3)) {
        final DateTime t = DateTime.fromMillisecondsSinceEpoch(value.round(), isUtc: true);
        expect((t.hour, t.minute), (0, 0), reason: '$t');
      }

      // The base of a logarithmic scale.
      const LogScale binary = LogScale(base: 2, ticks: LogTicks(spacing: 50));
      final LogTicks logTicks = binary.effectiveTicks as LogTicks;
      expect(logTicks.base, 2);
      expect(logTicks.spacing, 50);
      expect(_values(binary.effectiveTicks, 1, 64), <double>[1, 2, 4, 8, 16, 32, 64]);
      // Ticks with a base of their own keep it.
      expect((const LogScale(ticks: LogTicks(base: 2)).effectiveTicks as LogTicks).base, 2);

      // The labels of a band scale.
      const BandScale bands = BandScale(labels: <String>['a', 'b', 'c'], ticks: BandTicks());
      expect(
        bands.effectiveTicks
            .generate(
              const ChartTickContext(min: -0.5, max: 2.5, extent: 400, direction: Axis.horizontal),
            )
            .map((ChartTick t) => t.label),
        <String>['a', 'b', 'c'],
      );
      const BandScale named = BandScale(
        labels: <String>['a', 'b'],
        ticks: BandTicks(labels: <String>['x', 'y']),
      );
      expect((named.effectiveTicks as BandTicks).labels, <String>['x', 'y']);

      // Ticks of another kind, and scales without ticks, are left alone.
      const ChartTicks fixed = FixedTicks(<double>[1, 2]);
      expect(const TimeScale(utc: true, ticks: fixed).effectiveTicks, same(fixed));
      expect(const TimeScale(utc: true).effectiveTicks, const TimeTicks(utc: true));
    });

    test('configuration that cannot work is caught when it is written', () {
      // Read at run time, so that the constructors run instead of the
      // compiler rejecting the constants.
      final double zero = double.parse('0');
      expect(() => FixedRange(zero + 10, zero), throwsAssertionError);
      expect(() => FollowRange(span: zero), throwsAssertionError);
      expect(() => FollowRange(span: zero - 5), throwsAssertionError);
      expect(() => LogScale(base: zero + 1), throwsAssertionError);
      expect(() => LogScale(base: zero), throwsAssertionError);
      expect(() => ChartLimits(min: zero + 10, max: zero), throwsAssertionError);
      expect(() => ChartLimits(minSpan: zero + 10, maxSpan: zero + 5), throwsAssertionError);
      expect(() => ChartLimits(minSpan: zero - 1), throwsAssertionError);
      // What is allowed.
      expect(FixedRange(zero + 5, zero + 5).min, 5);
      expect(LogScale(base: zero + 2).base, 2);
      expect(ChartLimits(min: zero, max: zero + 10, minSpan: zero + 1, maxSpan: zero + 5).max, 10);
    });

    test('a window of one value is shown with room around it', () {
      final ChartScaleController controller = ChartScaleController();
      addTearDown(controller.dispose);
      controller.configure(const LinearScale(range: FixedRange(5, 5)));
      expect(controller.min, lessThan(5));
      expect(controller.max, greaterThan(5));
      expect(controller.range.center, 5);
    });

    test('logarithmic ticks with a base that is no base produce no ticks', () {
      const ChartTickContext context = ChartTickContext(
        min: 1,
        max: 1000,
        extent: 400,
        direction: Axis.horizontal,
      );
      final double one = double.parse('1');
      for (final double base in <double>[one, 0, -2, double.nan]) {
        // Built without the scale's check, as a release build would.
        final List<ChartTick> ticks = _UncheckedLogTicks(base).generate(context);
        expect(ticks, isEmpty, reason: 'base $base');
      }
    });
  });

  group('scale controller', () {
    test('zoom keeps the anchor value fixed', () {
      final ChartScaleController c = ChartScaleController()
        ..configure(const LinearScale(range: FixedRange(0, 100)));
      c.zoomBy(2, anchor: 25);
      expect(c.range, const ChartRange(12.5, 62.5));
      c.dispose();
    });

    test('pan and zoom are linear in scale space on a log scale', () {
      final ChartScaleController c = ChartScaleController()
        ..configure(const LogScale(range: FixedRange(1, 10000)));
      c.panBy(1); // one decade
      expect(c.min, moreOrLessEquals(10, epsilon: 1e-9));
      expect(c.max, moreOrLessEquals(100000, epsilon: 1e-6));
      c.zoomBy(2, anchor: 1000);
      expect(c.max / c.min, moreOrLessEquals(100, epsilon: 1e-6));
      c.dispose();
    });

    test('limits clamp panning and zooming', () {
      final ChartScaleController c = ChartScaleController()
        ..configure(
          const LinearScale(
            range: FixedRange(0, 100),
            limits: ChartLimits(min: 0, max: 200, minSpan: 10),
          ),
        );
      c.panBy(-50);
      expect(c.range, const ChartRange(0, 100));
      expect(c.canPanBy(-1), isFalse);
      expect(c.canPanBy(1), isTrue);
      c.panBy(500);
      expect(c.range, const ChartRange(100, 200));
      c.zoomBy(1000);
      expect(c.max - c.min, 10);
      expect(c.canZoomBy(2), isFalse);
      c.zoomBy(0.001);
      expect(c.range, const ChartRange(0, 200));
      expect(c.panRoom, (0.0, 0.0));
      c.dispose();
    });

    test('a changed policy returns the scale to automatic; an equal one does not', () {
      final ChartScaleController c = ChartScaleController()
        ..configure(const LinearScale(range: FixedRange(0, 100)));
      c.jumpTo(10, 20);
      c.configure(const LinearScale(range: FixedRange(0, 100)));
      expect(c.isAuto, isFalse);
      c.configure(const LinearScale(range: FixedRange(0, 50)));
      expect(c.isAuto, isTrue);
      expect(c.range, const ChartRange(0, 50));
      // Switching the transform keeps the same data values in view.
      c.jumpTo(10, 1000);
      c.configure(const LogScale(range: FixedRange(0, 50)));
      expect(c.min, moreOrLessEquals(10, epsilon: 1e-9));
      expect(c.max, moreOrLessEquals(1000, epsilon: 1e-9));
      c.dispose();
    });
  });

  group('chart data', () {
    test('rows can be added at both ends with stable ordinals', () {
      final ChartData d = ChartData()
        ..add(10, 1)
        ..add(11, 2);
      expect(d.firstOrdinal, 0);
      d.prependAll(<double>[7, 8, 9], <double>[5, 6, 7]);
      expect(d.length, 5);
      expect(d.x(0), 7);
      expect(d.x(4), 11);
      expect(d.firstOrdinal, -3);
      expect(d.isSorted, isTrue);
      d.removeFirst(2);
      expect(d.x(0), 9);
      expect(d.firstOrdinal, -1);
      d.add(5, 0);
      expect(d.isSorted, isFalse);
    });

    test('a sliding window keeps its storage bounded', () {
      // Live data: append a sample, evict the oldest. Evicted rows must not be
      // carried into every new allocation, or a chart that runs for hours
      // allocates ever larger arrays.
      final ChartData d = ChartData();
      for (int i = 0; i < 1000; i++) {
        d.add(i.toDouble(), 0);
      }
      for (int i = 1000; i < 200000; i++) {
        d
          ..add(i.toDouble(), 0)
          ..removeFirst(1);
      }
      expect(d.length, 1000);
      expect(d.x(0), 199000);
      expect(d.firstOrdinal, 199000);
      expect(d.debugCapacity, lessThan(4 * 1000));
      d.prependAll(<double>[198998, 198999], <double>[0, 0]);
      expect(d.x(0), 198998);
      expect(d.firstOrdinal, 198998);
    });

    test('range queries and interpolation', () {
      final ChartData d = ChartData.fromXY(
        <double>[0, 10, 20, 30],
        <double>[0, 100, double.nan, 300],
      );
      expect(d.indexRange(5, 25, overscan: 0), (1, 3));
      expect(d.indexRange(5, 25), (0, 4));
      expect(d.interpolate(5), 50);
      expect(d.interpolate(15), isNull, reason: 'next to a gap');
      expect(d.interpolate(40), isNull);
      expect(d.nearestIndex(26), 3);
      expect(d.valueExtent(), const ChartRange(0, 300));
    });

    test('the min/max index agrees with a brute-force scan', () {
      final math.Random random = math.Random(7);
      final ChartData d = ChartData();
      final List<double> ys = <double>[];
      void check() {
        for (int k = 0; k < 200; k++) {
          final int a = random.nextInt(d.length);
          // Half of the ranges are short, like the rows of one pixel column.
          final int longest = k.isEven ? d.length - a : math.min(300, d.length - a);
          final int b = a + random.nextInt(longest) + 1;
          double lo = double.infinity;
          double hi = double.negativeInfinity;
          for (int i = a; i < b; i++) {
            if (ys[i] < lo) lo = ys[i];
            if (ys[i] > hi) hi = ys[i];
          }
          expect(d.minMax(a, b), (lo, hi), reason: 'rows [$a, $b)');
          final (int minIndex, int maxIndex) = d.argMinMax(a, b);
          if (lo > hi) {
            expect((minIndex, maxIndex), (-1, -1), reason: 'no value in rows [$a, $b)');
            continue;
          }
          expect(ys[minIndex], lo);
          expect(ys[maxIndex], hi);
          expect(minIndex >= a && minIndex < b && maxIndex >= a && maxIndex < b, isTrue);
        }
      }

      for (int i = 0; i < 60000; i++) {
        final double v = i % 97 == 0 ? double.nan : random.nextDouble() * 1000 - 500;
        ys.add(v);
        d.add(i.toDouble(), v);
      }
      check();
      // Appending keeps the index up to date incrementally.
      for (int i = 60000; i < 75000; i++) {
        final double v = random.nextDouble() * 5000;
        ys.add(v);
        d.add(i.toDouble(), v);
      }
      check();
      // Prepending rebuilds it.
      d.prependAll(<double>[-2, -1], <double>[9999, -9999]);
      ys.insertAll(0, <double>[9999, -9999]);
      check();
      // Changing values in place updates it, whatever the new value: larger,
      // smaller, missing or infinite, and also in the last, partial block.
      expect(d.length % 32, isNot(0));
      for (int k = 0; k < 2000; k++) {
        final int i = k % 10 == 0 ? d.length - 1 - random.nextInt(20) : random.nextInt(d.length);
        final double v = switch (random.nextInt(8)) {
          0 => double.nan,
          1 => double.infinity,
          2 => -1e6 - random.nextDouble(),
          3 => 1e6 + random.nextDouble(),
          _ => random.nextDouble() * 1000 - 500,
        };
        d.setValue(i, v);
        ys[i] = v.isFinite ? v : double.nan;
        if (k % 250 == 249) check();
      }
      check();
    });

    test('changing a value of one column leaves the index of the others', () {
      final ChartData d = ChartData(valueColumns: 2);
      d.addRows(List<double>.generate(5000, (int i) => i.toDouble()), <List<double>>[
        List<double>.generate(5000, (int i) => (i % 100).toDouble()),
        List<double>.generate(5000, (int i) => -(i % 100).toDouble()),
      ]);
      expect(d.valueExtent(), const ChartRange(0, 99));
      expect(d.valueExtent(column: 1), const ChartRange(-99, 0));
      d.setValue(4321, 500, column: 1);
      expect(d.valueExtent(), const ChartRange(0, 99));
      expect(d.valueExtent(column: 1), const ChartRange(-99, 500));
      expect(d.minMax(4000, 4300, column: 1), (-99.0, 0.0));
      d.setValue(4321, -40, column: 1);
      expect(d.valueExtent(column: 1), const ChartRange(-99, 0));
      // The row just appended after a change is still part of its block.
      d.addRow(5000, <double>[1000, -1000]);
      expect(d.valueExtent(), const ChartRange(0, 1000));
      expect(d.valueExtent(column: 1), const ChartRange(-1000, 0));
    });

    test('infinite values are missing data for extents, with or without the index', () {
      // Short enough to be scanned.
      final ChartData small = ChartData.fromValues(<double>[
        3,
        double.infinity,
        -2,
        double.negativeInfinity,
        7,
      ]);
      expect(small.valueExtent(), const ChartRange(-2, 7));
      expect(small.argMinMax(0, 5), (2, 4));
      expect(
        ChartData.fromValues(<double>[double.infinity, double.negativeInfinity]).valueExtent(),
        isNull,
      );

      // Long enough for the index.
      final ChartData large = ChartData.generate(10000, (int i) {
        if (i % 1000 == 500) return (i.toDouble(), double.infinity);
        if (i % 1000 == 700) return (i.toDouble(), double.negativeInfinity);
        return (i.toDouble(), (i % 100).toDouble());
      });
      expect(large.valueExtent(), const ChartRange(0, 99));
      expect(large.minMax(10, 9990), (0.0, 99.0));
      final (int minIndex, int maxIndex) = large.argMinMax(450, 9000);
      expect(large.y(minIndex), 0);
      expect(large.y(maxIndex), 99);
      // Rows appended later go through the index as well.
      large.add(10000, double.infinity);
      large.add(10001, 250);
      expect(large.valueExtent(), const ChartRange(0, 250));
    });

    test('extents can be limited to the values inside a window', () {
      final ChartData d = ChartData.fromXY(
        <double>[-5, 0, 1, 10, 100],
        <double>[0, -3, 5, double.nan, 500],
      );
      const ChartRange positive = ChartRange(double.minPositive, double.infinity);
      expect(d.valueExtent(), const ChartRange(-3, 500));
      expect(d.valueExtent(within: positive), const ChartRange(5, 500));
      expect(d.valueExtent(within: positive, start: 0, end: 2), isNull);
      expect(d.valueExtent(within: const ChartRange(-10, 1)), const ChartRange(-3, 0));
      expect(d.xExtentWithin(positive), const ChartRange(1, 100));
      expect(d.xExtentWithin(const ChartRange(200, 300)), isNull);

      final ChartData unsorted = ChartData.fromXY(<double>[10, -1, 3, 0], <double>[1, 2, 3, 4]);
      expect(unsorted.isSorted, isFalse);
      expect(unsorted.xExtentWithin(positive), const ChartRange(3, 10));
    });

    test('stacked layers carry their base', () {
      final List<ChartData> layers = ChartData.stacked(<ChartData>[
        ChartData.fromValues(<double>[1, 2]),
        ChartData.fromValues(<double>[10, 20]),
      ]);
      expect(layers[1].value(1, 0), 22);
      expect(layers[1].value(1, 1), 2);
    });
  });

  group('decimation', () {
    testWidgets('a decimated line covers the same pixels as the full line', (
      WidgetTester tester,
    ) async {
      final math.Random random = math.Random(3);
      double y = 0;
      final ChartData data = ChartData.generate(200000, (int i) {
        y += random.nextDouble() - 0.5;
        return (i.toDouble(), y);
      });
      Future<Uint8List> render(bool decimate) async {
        await tester.pumpWidget(
          host(
            RepaintBoundary(
              key: ValueKey<bool>(decimate),
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Chart(
                  children: <Widget>[
                    LineSeries(
                      data: data,
                      decimate: decimate,
                      color: const Color(0xFF000000),
                      width: 1,
                      isolate: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final RenderRepaintBoundary boundary = tester.renderObject(
          find.byKey(ValueKey<bool>(decimate)),
        );
        late Uint8List bytes;
        await tester.runAsync(() async {
          final ui.Image image = await boundary.toImage();
          bytes = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
        });
        return bytes;
      }

      final Uint8List full = await render(false);
      final Uint8List reduced = await render(true);
      expect(reduced.length, full.length);

      // Ground truth: the highest and lowest data pixel in every column.
      const int width = 400;
      const int height = 300;
      final ChartRange range = data.valueExtent()!;
      final List<double> top = List<double>.filled(width, double.infinity);
      final List<double> bottom = List<double>.filled(width, double.negativeInfinity);
      for (int i = 0; i < data.length; i++) {
        final int column = math.min(width - 1, (data.x(i) / (data.length - 1) * width).floor());
        final double pixel = height - (data.y(i) - range.min) / range.span * height;
        if (pixel < top[column]) top[column] = pixel;
        if (pixel > bottom[column]) bottom[column] = pixel;
      }

      void check(Uint8List image, String name) {
        for (int x = 2; x < width - 2; x++) {
          int inkTop = -1;
          int inkBottom = -1;
          for (int y = 0; y < height; y++) {
            if (image[(y * width + x) * 4] < 200) {
              if (inkTop < 0) inkTop = y;
              inkBottom = y;
            }
          }
          expect(inkTop, greaterThanOrEqualTo(0), reason: '$name: column $x has no ink');
          // No extreme is lost...
          expect(inkTop, lessThanOrEqualTo(top[x] + 1.5), reason: '$name: peak lost in column $x');
          expect(
            inkBottom + 1,
            greaterThanOrEqualTo(bottom[x] - 1.5),
            reason: '$name: trough lost in column $x',
          );
          // ...and none is invented: ink stays within what this column and
          // its neighbours (the stroke is a pixel wide) actually contain.
          final double highest = math.min(top[x - 1], math.min(top[x], top[x + 1]));
          final double lowest = math.max(bottom[x - 1], math.max(bottom[x], bottom[x + 1]));
          expect(inkTop, greaterThanOrEqualTo(highest - 1.5), reason: '$name: column $x');
          expect(inkBottom, lessThanOrEqualTo(lowest + 1.5), reason: '$name: column $x');
        }
      }

      check(full, 'full');
      check(reduced, 'decimated');

      // Overall the two renderings are the same picture.
      int difference = 0;
      for (int i = 0; i < full.length; i += 4) {
        difference += (full[i] - reduced[i]).abs();
      }
      expect(difference / (width * height) / 255, lessThan(0.01));
    });

    testWidgets('each half pixel is reduced over exactly its own rows', (
      WidgetTester tester,
    ) async {
      const int rows = 100000;
      final math.Random random = math.Random(5);
      double burst = 0;
      final Map<String, double Function(int i)> spacings = <String, double Function(int i)>{
        'even': (int i) => i.toDouble(),
        // Dense runs between long gaps, so the row counts of neighbouring
        // half pixels have nothing to do with each other.
        'bursts': (int i) => burst += random.nextInt(2000) == 0 ? 5000 : random.nextDouble(),
        'many rows at one x': (int i) => (i ~/ 700) * 700,
      };
      for (final MapEntry<String, double Function(int i)> spacing in spacings.entries) {
        final _RangeLog data = _RangeLog()
          ..addAll(
            List<double>.generate(rows, spacing.value),
            List<double>.generate(rows, (int i) => math.sin(i / 500)),
          );
        final double first = data.x(0);
        final double span = data.x(rows - 1) - first;
        for (final (double from, double to) in <(double, double)>[
          (0, 1),
          (0.21, 0.64),
          (-0.3, 1.2),
        ]) {
          for (final bool reversed in <bool>[false, true]) {
            final String reason = '${spacing.key}, $from to $to, reversed: $reversed';
            final ChartController chart = ChartController();
            data.ranges.clear();
            await tester.pumpWidget(
              host(
                Chart(
                  key: UniqueKey(),
                  controller: chart,
                  x: ChartScale.linear(
                    range: ChartRangePolicy.fixed(first + span * from, first + span * to),
                    reversed: reversed,
                  ),
                  y: const ChartScale.linear(range: ChartRangePolicy.fixed(-1, 1)),
                  children: <Widget>[LineSeries(data: data)],
                ),
              ),
            );

            // The rows of every half pixel, counted from the zero of the
            // scale and found one by one.
            final ChartScaleView xs = chart.view!.scale(kChartX);
            final List<(int, int)> expected = <(int, int)>[];
            final double half = 0.5 / xs.pixelsPerUnit;
            final int k0 = (xs.scaledMin / half).floor();
            final int k1 = (xs.scaledMax / half).floor();
            int row = data.lowerBound(k0 * half);
            for (int k = k0; k <= k1; k++) {
              int next = row;
              while (next < rows && data.x(next) < (k + 1) * half) {
                next++;
              }
              // Up to four rows are drawn as they are.
              if (next - row > 4) expected.add((row, next));
              row = next;
            }
            expect(expected, isNotEmpty, reason: reason);
            expect(data.ranges, expected, reason: reason);
            await tester.pumpWidget(const SizedBox());
            chart.dispose();
          }
        }
        data.dispose();
      }
    });

    testWidgets('a pan reads the rows that come into view and draws what a new chart would', (
      WidgetTester tester,
    ) async {
      const int rows = 200000;
      final math.Random random = math.Random(9);
      double y = 0;
      double walk() => y += random.nextDouble() - 0.5;
      final _RangeLog data = _RangeLog()
        ..addAll(
          List<double>.generate(rows, (int i) => i.toDouble()),
          List<double>.generate(rows, (int i) => i % 9000 < 400 ? double.nan : walk()),
        );
      final ChartController chart = ChartController();
      const Key shot = Key('shot');
      // A new widget, and so a new painter, whenever this is called.
      Future<void> pump(ChartController controller) => tester.pumpWidget(
        host(
          RepaintBoundary(
            key: shot,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: Chart(
                key: ObjectKey(controller),
                controller: controller,
                y: const ChartScale.linear(range: ChartRangePolicy.fitVisible()),
                children: <Widget>[
                  LineSeries(data: data, color: const Color(0xFF000000), width: 1),
                ],
              ),
            ),
          ),
        ),
      );
      Future<Uint8List> pixels() async {
        final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(shot));
        late Uint8List bytes;
        await tester.runAsync(() async {
          final ui.Image image = await boundary.toImage(pixelRatio: 3);
          bytes = (await image.toByteData())!.buffer.asUint8List();
          image.dispose();
        });
        return bytes;
      }

      Future<void> expectLikeNew(String reason) async {
        final Uint8List kept = await pixels();
        final ChartController other = ChartController();
        await pump(other);
        other.x.jumpTo(chart.x.range.min, chart.x.range.max);
        await tester.pump();
        expect(listEquals(await pixels(), kept), isTrue, reason: reason);
        await pump(chart);
        await tester.pump();
        other.dispose();
      }

      await pump(chart);
      chart.x.jumpTo(60000, 100000);
      await tester.pump();
      // 400 pixels are 800 half pixels, less those inside the gaps.
      data.ranges.clear();
      chart.x.jumpTo(60000, 100001);
      await tester.pump();
      expect(data.ranges.length, greaterThan(700), reason: 'a zoom reduces every half pixel again');
      chart.x.jumpTo(60000, 100000);
      await tester.pump();

      // One pixel is 100 rows. By whole and by part pixels, mostly one way and
      // then mostly the other, so that what both ends were given stays in view
      // until it is compared. Two of the pans go further than the window.
      for (final List<double> pans in const <List<double>>[
        <double>[90000, -4000, 37, 300, 1234.5, 520, 9000.25, 21, 260, 730],
        <double>[-70000, 4000, -37, -300, -1234.5, -520, -9000.25, -21, -260, -730],
      ]) {
        for (final double by in pans) {
          data.ranges.clear();
          chart.x.panBy(by);
          // A rebuild in the middle of a pan keeps what there is.
          if (by.abs() == 37) await pump(chart);
          await tester.pump();
          if (by.abs() < 40000) {
            // Two half pixels to a pixel, and one cut by the edge of the
            // plot. The extent of the window is asked for as well.
            expect(data.ranges.length, lessThan(by.abs() / 50 + 4), reason: 'pan by $by');
          }
        }
        await expectLikeNew('after panning by $pans');
      }

      // Changed data is read again.
      chart.x.jumpTo(60000, 100000);
      await tester.pump();
      data.setValue(80000, 400);
      await tester.pump();
      await expectLikeNew('after a value has changed');
      data.removeFirst(30000);
      await tester.pump();
      await expectLikeNew('after rows have been removed');
      data.addAll(<double>[200000], <double>[-400]);
      chart.x.jumpTo(170000, 200000);
      await tester.pump();
      await expectLikeNew('after a row has been added');
      await tester.pumpWidget(const SizedBox());
      chart.dispose();
      data.dispose();
    });
  });

  test('built-in series, layers and behaviors use only the public API', () {
    final RegExp import = RegExp(r'''^import\s+'([^']+)';''', multiLine: true);
    for (final String folder in <String>['series', 'layers', 'behaviors']) {
      for (final FileSystemEntity entity in Directory('lib/src/$folder').listSync()) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        for (final RegExpMatch match in import.allMatches(entity.readAsStringSync())) {
          final String uri = match.group(1)!;
          final bool allowed =
              uri.startsWith('dart:') ||
              uri.startsWith('package:flutter/') ||
              uri == '../../plot_twist.dart';
          expect(allowed, isTrue, reason: '${entity.path} imports $uri');
        }
      }
    }
  });

  test('the public library exports no render object and no parent data', () {
    final String barrel = File('lib/plot_twist.dart').readAsStringSync();
    final RegExp export = RegExp(r"export\s+'([^']+)'([^;]*);");
    final RegExp declared = RegExp(r'^(?:abstract )?class (\w+)', multiLine: true);
    for (final RegExpMatch match in export.allMatches(barrel)) {
      final String source = File('lib/${match.group(1)}').readAsStringSync();
      final String combinators = match.group(2)!;
      for (final RegExpMatch type in declared.allMatches(source)) {
        final String name = type.group(1)!;
        if (!name.startsWith('Render') && !name.endsWith('ParentData')) continue;
        expect(
          RegExp('hide[^;]*\\b$name\\b').hasMatch(combinators),
          isTrue,
          reason: '${match.group(1)} exports $name',
        );
      }
    }
  });

  test('a controller makes scales on demand until a chart has given it its scales', () {
    final ChartController c = ChartController();
    addTearDown(c.dispose);
    final ChartScaleController early = c.scale('volume');
    c.configure(const <Object, ChartScale>{kChartX: LinearScale(), 'price': LinearScale()});
    expect(c.scale('volume'), same(early));
    expect(c.scale('price'), isNotNull);
    expect(() => c.scale('prcie'), throwsAssertionError);
  });

  testWidgets('a series on a scale the chart does not have fails with its name', (
    WidgetTester tester,
  ) async {
    final List<Object> errors = <Object>[];
    final void Function(FlutterErrorDetails)? handler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) => errors.add(details.exception);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Chart(
          children: <Widget>[
            LineSeries(data: ChartData.fromValues(<double>[1, 2]), yScale: 'rigth'),
          ],
        ),
      ),
    );
    FlutterError.onError = handler;
    expect(errors.whereType<AssertionError>().first.toString(), contains('"rigth"'));
  });

  test('the package does not depend on Material or Cupertino', () {
    for (final FileSystemEntity entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final String source = entity.readAsStringSync();
      expect(source.contains('package:flutter/material.dart'), isFalse, reason: entity.path);
      expect(source.contains('package:flutter/cupertino.dart'), isFalse, reason: entity.path);
      expect(source.contains('package:material_ui'), isFalse, reason: entity.path);
    }
  });
}

// Data that keeps the row ranges whose extremes it was asked for.
class _RangeLog extends ChartData {
  final List<(int, int)> ranges = <(int, int)>[];

  @override
  (double min, double max) minMax(int start, int end, {int column = 0}) {
    ranges.add((start, end));
    return super.minMax(start, end, column: column);
  }
}
