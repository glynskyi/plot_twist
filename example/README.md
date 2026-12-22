# plot_twist gallery

One small demo for each of the 34 aspects that plot_twist was designed
against. Each demo is one file in `lib/demos/`, written with the package's
public API only. Select **Source** to view and copy a demo. To start a new
app, run `flutter pub add plot_twist` and replace `lib/main.dart` with the
code from [the area chart](https://glynskyi.github.io/plot_twist/#/a34)
or the output of [the JSON editor](https://glynskyi.github.io/plot_twist/#/a30).

[../doc/aspects.md](../doc/aspects.md) explains what each demo proves.

## Run it

The gallery project uses `material_ui` and requires Flutter 3.47 or later.
From `example/`, choose one of the commands below. You can also copy the
[standalone line chart](quick_start.dart) into any app with `plot_twist`
and Flutter 3.41 or later.

```sh
flutter run -t quick_start.dart                # line chart
flutter run -t lib/demos/a34_nearest_point.dart # area chart
flutter run -d chrome                          # gallery
```

## Test it

```sh
flutter test
```

The tests build every demo, hover, drag and scroll over it, and write a
screenshot of each to `build/screenshots/`. They also check that every demo
stays under 120 lines and imports nothing private.

To capture the square pub.dev screenshot from the area chart, run
`ONLY=thumbnail tool/make_media.sh` from `example/`.

## Measure it

```sh
flutter drive --profile -d macos \
  --target=test_driver/perf.dart --driver=test_driver/perf_test.dart
```

This zooms and pans the million-point demo, runs the live demo, zooms the
candlestick demo, and zooms and pans a chart of 100,000 candles. It then
prints frame build and raster times and writes them to
`build/perf_summary.json`.
