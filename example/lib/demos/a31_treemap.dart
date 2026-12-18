import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

import '../shared/ui.dart';

/// A31 — A treemap. A `TreemapSeries` cuts the plot into a tile for each
/// row, as large as its value, with the tiles of a group together under its
/// name. Here a tile is a company of a made-up market: its size is what the
/// company is worth and its colour, from the Material palette, how far its
/// price moved today. The tiles live in the data space of the chart, so a
/// pan and zoom magnifies them, and a tap zooms into the sector of the tile
/// under it.
class TreemapDemo extends StatefulWidget {
  const TreemapDemo({super.key});

  @override
  State<TreemapDemo> createState() => _TreemapDemoState();
}

class _TreemapDemoState extends State<TreemapDemo> {
  // (name, sector, worth in billions, change today in percent)
  static const List<(String, String, double, double)> stocks = <(String, String, double, double)>[
    ('Cobalt Cloud', 'Software', 410, 1.8), ('Lumen', 'Software', 260, 0.6), //
    ('Quillworks', 'Software', 120, -0.9), ('Tessera', 'Software', 85, 2.7),
    ('Brightline', 'Software', 40, -2.2), ('Vantage Chips', 'Chips', 380, 3.1),
    ('Nanoforge', 'Chips', 210, 2.2), ('Siltrace', 'Chips', 90, -0.4),
    ('Arclight', 'Chips', 55, 1.1), ('Harbor Bank', 'Banks', 230, -0.7),
    ('Union Trust', 'Banks', 150, -1.3), ('Meridian', 'Banks', 70, 0.2),
    ('Fieldstone', 'Banks', 35, -2.9), ('Verdant Health', 'Health', 240, 0.4),
    ('Calyx Labs', 'Health', 130, -1.6), ('Northwell Bio', 'Health', 60, 4.2),
    ('Pulse Devices', 'Health', 45, -0.2), ('Gridline Energy', 'Energy', 160, -2.4),
    ('Solenne', 'Energy', 75, 1.5), ('Basin Oil', 'Energy', 65, -3.4),
    ('Market Hall', 'Retail', 190, 0.9), ('Parcelway', 'Retail', 95, -1.1),
    ('Loomis & Co', 'Retail', 30, 0.3),
  ];

  // Colours of the Material palette, one for each step of a percent: deep for
  // large moves, pale for small ones, so the text on every tile reads well.
  static final List<Color> moves = <Color>[
    Colors.red.shade900, Colors.red.shade700, Colors.red.shade100, //
    Colors.green.shade100, Colors.green.shade700, Colors.green.shade900,
  ];

  final ChartController chart = ChartController();
  final ChartData data = ChartData.fromRows(<List<double>>[
    for (final (String, String, double, double) s in stocks) <double>[s.$3, s.$4],
  ]);
  String? zoomed;

  static String percent(double v) => '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)}%';

  @override
  void initState() {
    super.initState();
    // A double tap returns the scales to automatic: the whole market again.
    chart.x.addListener(() {
      if (chart.x.isAuto && zoomed != null) setState(() => zoomed = null);
    });
  }

  // A tap zooms into the sector of the tile under it.
  void _tap(TapUpDetails details) {
    final ChartView view = chart.view!;
    final Offset at = view.chartToPlot(details.localPosition);
    final List<ChartHit> hits = chart.hitTest(at, mode: ChartHitMode.nearest, maxDistance: 0);
    if (hits.isEmpty) return;
    final ChartTreemapTile tile = hits.first.datum! as ChartTreemapTile;
    final ChartDataBounds sector = tile.groupBounds.first;
    chart.x.animateTo(sector.x!.min, sector.x!.max);
    chart.y.animateTo(sector.y!.min, sector.y!.max);
    setState(() => zoomed = tile.groups.first);
  }

  @override
  void dispose() {
    chart.dispose();
    data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          zoomed == null ? 'Tap a sector to zoom into it.' : '$zoomed. Double tap to see all.',
          style: text.titleSmall,
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Chart(
            controller: chart,
            bottom: const <Widget>[ChartLegend(alignment: WrapAlignment.center)],
            children: <Widget>[
              TreemapSeries(
                data: data,
                labels: <String>[for (final (String, String, double, double) s in stocks) s.$1],
                groups: <List<String>>[
                  for (final (String, String, double, double) s in stocks) <String>[s.$2],
                ],
                colorColumn: 1,
                colors: moves,
                min: -3,
                max: 3,
                steps: 6,
                format: percent,
                tileLabel: (ChartHit tile) =>
                    '${tile.label}\n${percent(data.value(tile.index!, 1))}',
                cornerRadius: 3,
              ),
              const ChartPanZoom(panY: true, zoomY: true),
              const ChartCrosshair.point(),
              ChartTooltip(
                builder: (BuildContext context, List<ChartHit> hits) {
                  final ChartTreemapTile tile = hits.first.datum! as ChartTreemapTile;
                  final double change = data.value(tile.index, 1);
                  return Pill(
                    '${tile.label} · ${tile.groups.first}\n'
                    '\$${tile.value.round()} bn · ${percent(change)} today',
                  );
                },
              ),
              ChartGestureDetector(
                gestures: <Type, GestureRecognizerFactory>{
                  TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    TapGestureRecognizer.new,
                    (TapGestureRecognizer r) => r.onTapUp = _tap,
                  ),
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
