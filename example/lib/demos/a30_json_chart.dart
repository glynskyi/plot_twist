import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';

import '../shared/copy_code.dart';

/// A30 — A chart from JSON. The text on the left is all there is: a
/// `JsonChart` draws the chart it describes, with the series and layers you
/// would write by hand. A language model or a server can write such a
/// description; `ChartSpec.schema` is the JSON Schema to give a model, and
/// `ChartSpec.check` returns what is wrong with an answer as lines the model
/// can act on. Change the text, or pick "With mistakes": the last chart that
/// could be drawn stays while the problems are listed.
class JsonChartDemo extends StatefulWidget {
  const JsonChartDemo({super.key});

  @override
  State<JsonChartDemo> createState() => _JsonChartDemoState();
}

class _JsonChartDemoState extends State<JsonChartDemo> {
  static const Map<String, String> presets = <String, String>{
    'Bars': r'''{
  "title": "Revenue by quarter",
  "categories": ["Q1", "Q2", "Q3", "Q4"],
  "y": {"prefix": "$", "suffix": "m"},
  "series": [
    {"type": "bar", "name": "2025", "data": [9, 11, 12, 15]},
    {"type": "bar", "name": "2026", "data": [12, 15, 14, 19]}
  ],
  "referenceLines": [{"y": 16, "label": "Target"}]
}''',
    'Two axes': '''{
  "title": "Weather this week",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri"],
  "y": {"suffix": "°"},
  "y2": {"suffix": " mm", "max": 20},
  "series": [
    {"type": "bar", "name": "Rain", "axis": "y2",
     "data": [0, 2, 9, 4, 0]},
    {"type": "line", "name": "High", "curve": "smooth",
     "data": [14, 15, 12, 13, 17]}
  ]
}''',
    'Doughnut': '''{
  "title": "Where the month went",
  "y": {"prefix": "€"},
  "series": [
    {"type": "pie", "hole": 0.6, "labels": true,
     "data": [["Rent", 1200], ["Food", 640], ["Travel", 310],
              ["Savings", 520]]}
  ]
}''',
    'Dial': '''{
  "title": "Server room",
  "y": {"min": 10, "max": 40, "suffix": " °C"},
  "series": [
    {"type": "gauge", "name": "Temperature", "value": 27,
     "zones": [{"from": 10, "to": 18, "color": "#4E79A7"},
               {"from": 18, "to": 30, "color": "#59A14F"},
               {"from": 30, "to": 40, "color": "#E15759"}]}
  ]
}''',
    'With mistakes': '''{
  "title": "Revenue by quarter",
  "categorys": ["Q1", "Q2", "Q3", "Q4"],
  "series": [
    {"type": "bars", "name": "2025", "data": [9, 11, 12, 15]},
    {"type": "line", "name": "2026", "data": [12, "15", 14]}
  ]
}''',
  };

  late final TextEditingController text = TextEditingController(text: presets.values.first);

  // The last description that could be drawn. The chart keeps showing it
  // while the text is being changed, or written by a model piece by piece.
  late String drawn = text.text;
  List<ChartSpecError> errors = const <ChartSpecError>[];

  void _read([String? preset]) => setState(() {
    if (preset != null) text.text = preset;
    errors = ChartSpec.check(text.text);
    if (errors.isEmpty) drawn = text.text;
  });

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth <= 720 || box.maxHeight < 440;
      final input = TextField(
        controller: text,
        onChanged: (_) => _read(),
        maxLines: null,
        expands: true,
        textAlignVertical: .top,
        style: const TextStyle(fontFamily: 'monospace', fontSize: 11, height: 1.5),
        decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
      );
      final editor = Column(
        crossAxisAlignment: .stretch,
        spacing: 8,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in presets.entries)
                ActionChip(label: Text(preset.key), onPressed: () => _read(preset.value)),
              CopyCode(errors.isEmpty ? () => mainForJson(drawn) : null, key: ValueKey(text.text)),
            ],
          ),
          if (compact) SizedBox(height: 180, child: input) else Expanded(child: input),
          // Each error includes its path so the JSON author can correct it.
          Text(
            errors.isEmpty ? 'ChartSpec.check found no problems.' : errors.take(4).join('\n'),
            style: errors.isEmpty ? null : TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      );
      final chart = JsonChart(drawn);
      if (compact) {
        final preview = SizedBox(height: 280, child: chart);
        return ListView(children: [editor, preview]);
      }
      final left = Expanded(flex: 6, child: editor);
      final right = Expanded(flex: 5, child: chart);
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(spacing: 12, children: [left, right]),
      );
    },
  );
}
