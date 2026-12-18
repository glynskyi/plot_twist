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

// The rows of the picture: the name of each sample, and how many of the
// three places of its row it takes.
const List<List<(String, int)>> _rows = <List<(String, int)>>[
  <(String, int)>[('bars', 1), ('combo', 1), ('stacked', 1)],
  <(String, int)>[('time', 1), ('areas', 1), ('scatter', 1)],
  <(String, int)>[('candles', 1), ('pie', 1), ('radar', 1)],
  <(String, int)>[('rose', 1), ('gauge', 1), ('dial', 1)],
  <(String, int)>[('rings', 1), ('heatmap', 1), ('calendar', 1)],
  // A timeline is wide.
  <(String, int)>[('treemap', 1), ('timeline', 2)],
];

void main() {
  testWidgets('seventeen descriptions make seventeen charts', (WidgetTester tester) async {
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

    final Size size = Size(1000, 260.0 * _rows.length);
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
                  for (final List<(String, int)> row in _rows)
                    Expanded(
                      child: Row(
                        children: <Widget>[
                          for (final (String name, int places) in row)
                            Expanded(
                              flex: places,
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
    final int count = _rows.fold(0, (int sum, List<(String, int)> row) => sum + row.length);
    expect(count, 17);
    expect(find.byType(Chart), findsNWidgets(count));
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
