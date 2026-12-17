import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plot_twist/plot_twist.dart';

import 'spec_samples.dart';

// Draws the descriptions of spec_samples.dart with a real font, three in a
// row, and writes the picture to build/json_charts.png for a look. The
// picture in doc/screenshots/ is that file.

const List<String> _shown = <String>[
  'bars', 'combo', 'stacked', //
  'time', 'areas', 'scatter', //
  'candles', 'pie', 'radar', //
  'rose', 'gauge', 'dial', //
  'rings', 'heatmap', 'calendar', //
];

void main() {
  testWidgets('fifteen descriptions make fifteen charts', (WidgetTester tester) async {
    final String fonts =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final FontLoader roboto = FontLoader('Roboto');
    for (final String weight in <String>['Regular', 'Medium', 'Bold']) {
      final File file = File('$fonts/Roboto-$weight.ttf');
      // Without the fonts of the SDK the charts are still drawn, in the test font.
      if (file.existsSync()) {
        roboto.addFont(Future<ByteData>.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await roboto.load();

    const Size size = Size(1000, 1300);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GlobalKey shot = GlobalKey();
    final ChartThemeData theme = ChartThemeData.fallback(
      textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 11),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: shot,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: ChartTheme(
              data: theme,
              child: Column(
                children: <Widget>[
                  for (int first = 0; first < _shown.length; first += 3)
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          for (final String name in _shown.skip(first).take(3))
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: JsonChart(specSamples[name]),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.byType(Chart), findsNWidgets(_shown.length));
    expect(find.textContaining('cannot be shown'), findsNothing);

    final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(shot));
    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: 1.2);
      final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/json_charts.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
      image.dispose();
    });
  });
}
