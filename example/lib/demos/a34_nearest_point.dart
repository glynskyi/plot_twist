import 'package:flutter/widgets.dart';
import 'package:plot_twist/plot_twist.dart';

/// Copy this file into lib/main.dart after running `flutter pub add plot_twist`.
void main() {
  const app = SafeArea(child: NearestPointDemo());
  runApp(const Directionality(textDirection: .ltr, child: app));
}

/// A34 — Three traffic sources. Hover, tap or drag after a long press to
/// inspect the closest sample in screen pixels, even between two curves.
class NearestPointDemo extends StatefulWidget {
  const NearestPointDemo({super.key});

  @override
  State<NearestPointDemo> createState() => _NearestPointDemoState();
}

class _NearestPointDemoState extends State<NearestPointDemo> {
  final visits = ChartData.fromColumns([
    [358, 466, 647, 588, 468, 502, 593, 557, 670, 758, 615, 481, 548, 680, 631, 688, 850],
    [268, 349, 319, 257, 297, 349, 468, 440, 368, 413, 489, 371, 309, 364, 492, 530, 449],
    [84, 123, 225, 171, 130, 198, 199, 250, 283, 181, 175, 234, 154, 181, 313, 245, 316],
  ]);
  final controller = ChartController()
    ..focus.value = const ChartFocus(x: 9, y: 758, mode: .nearest);

  @override
  void dispose() {
    controller.dispose();
    visits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final u = (constraints.biggest.shortestSide / 400).clamp(0.6, 1.5);
      Widget wave(int column, String label, int line, int fill, double start) {
        final light = Color(line), dark = Color(fill);
        return LineSeries(
          data: visits,
          column: column,
          label: label,
          color: light,
          curve: .smooth,
          width: 7 * u,
          fillGradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [light, dark, Color.lerp(dark, const Color(0xFF130C43), 0.45)!],
            stops: [start, start + (1 - start) * 0.56, 1],
          ),
        );
      }

      const ink = Color(0xFF0C1133);
      final dot = Container(
        width: 30 * u,
        height: 30 * u,
        decoration: BoxDecoration(
          shape: .circle,
          color: const Color(0xFFFFFFFF),
          border: Border.all(color: const Color(0xFF0C1030), width: 5 * u),
          boxShadow: [BoxShadow(color: const Color(0x99FFFFFF), blurRadius: 16 * u)],
        ),
      );
      return ColoredBox(
        color: const Color(0xFF0D1036),
        child: Chart(
          controller: controller,
          semanticLabel: 'Hourly visits from the web, iOS and Android',
          x: const .linear(range: .fixed(0, 16)),
          y: const .linear(range: .fixed(0, 1000)),
          children: [
            const ChartGrid(color: Color(0x38A3C6FF)),
            wave(0, 'Web', 0xFF43FFE2, 0xFF0048C8, 0.19),
            wave(1, 'iOS', 0xFFDBA8FF, 0xFF661AFF, 0.47),
            wave(2, 'Android', 0xFFFFC167, 0xFFFF226C, 0.71),
            ChartCrosshair(
              mode: .nearest,
              tap: true,
              color: const Color(0xBCFFFFFF),
              dash: [7 * u, 5 * u],
              width: 2.5 * u,
              showPoints: false,
            ),
            ValueListenableBuilder<ChartFocus?>(
              valueListenable: controller.focus,
              builder: (_, focus, child) => ChartStack(
                children: [
                  if (focus case ChartFocus(:final x, y: final y?))
                    ChartPositioned(x: .value(x), y: .value(y), overflow: .clip, child: dot),
                ],
              ),
            ),
            ChartTooltip(
              offset: Offset(0, -26 * u),
              builder: (_, hits) {
                final hit = hits.first;
                final hour = hit.index.toString().padLeft(2, '0');
                const font = TextStyle(inherit: false, fontFamily: 'Roboto', fontWeight: .bold);
                final style = font.copyWith(color: ink, fontSize: 34 * u, height: 1);
                final secondary = style.copyWith(fontSize: 16 * u, color: const Color(0xFF555B78));
                return Container(
                  padding: EdgeInsets.symmetric(horizontal: 17 * u, vertical: 9 * u),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFFFF),
                    borderRadius: BorderRadius.circular(32 * u),
                    boxShadow: const [BoxShadow(color: Color(0x49070D36), blurRadius: 16)],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12 * u,
                    children: [
                      Text('${hit.series?.label}\n$hour:00', style: secondary),
                      Text('${hit.y.toInt()}', style: style),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      );
    },
  );
}
