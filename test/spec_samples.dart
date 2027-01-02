/// Chart descriptions the tests of `ChartSpec` and `JsonChart` share. Between
/// them they use every property of the format, which `chart_spec_test.dart`
/// checks.
const Map<String, String> specSamples = <String, String>{
  'bars': r'''
{
  "version": 1,
  "title": "Revenue by quarter",
  "description": "Revenue grew in every quarter of 2026 and passed the target in Q4.",
  "categories": ["Q1", "Q2", "Q3", "Q4"],
  "y": {"title": "Revenue", "prefix": "$", "suffix": "m"},
  "legend": "top",
  "colors": ["#4E79A7", "#F28E2B"],
  "series": [
    {"type": "bar", "name": "2025", "data": [9, 11, 12, 15]},
    {"type": "bar", "name": "2026", "data": [12, 15, 14, 19], "labels": true}
  ],
  "referenceLines": [{"y": 16, "label": "Target", "color": "#59A14F", "dash": false}]
}''',
  'sized bars': '''
{
  "categories": ["Mon", "Tue", "Wed"],
  "barWidth": 14,
  "series": [
    {"type": "bar", "name": "Orders", "data": [12, 14, 17]},
    {"type": "line", "name": "Target", "data": [16, 16, 16]},
    {"type": "bar", "name": "Shipped", "data": [10, 11, 15]}
  ]
}''',
  'bands': '''
{
  "title": "Room temperature",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri"],
  "series": [{"type": "line", "data": [19, 16, 23, 26, 22]}],
  "referenceBands": [
    {"y": [18, 24], "axis": "y", "color": "#22C55E30", "label": "Comfort zone",
     "borderColor": "#008059", "borderWidth": 1.5, "dash": true, "includeInRange": true},
    {"x": ["Tue", "Tue"], "color": "#4E79A722"}
  ]
}''',
  'combo': '''
{
  "title": "Rain and temperature",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
  "y": {"title": "Temperature", "suffix": "°"},
  "y2": {"suffix": " mm", "min": 0, "max": 10},
  "series": [
    {"type": "bar", "name": "Rain", "axis": "y2", "color": "#4E79A788", "data": [2, 0, 5, 8, 1, 0, 3]},
    {"type": "bar", "name": "Min to max", "color": "#E1575955",
     "data": [["Mon", 11, 19], ["Tue", 12, 21], ["Wed", 9, 17], ["Thu", 8, 15], ["Fri", 10, 18],
              ["Sat", 12, 22], ["Sun", 13, 23]]},
    {"type": "line", "name": "Mean", "color": "#E15759", "curve": "smooth", "points": true,
     "data": [15, 16.5, 13, 11.5, 14, 17, 18]}
  ],
  "referenceLines": [{"y": 6, "axis": "y2", "label": "Heavy rain"}]
}''',
  'time': '''
{
  "title": "Visitors",
  "x": {"type": "time", "title": "Day", "min": "2026-03-01", "max": "2026-03-09"},
  "zoom": true,
  "series": [
    {"type": "area", "name": "Visitors", "curve": "smooth",
     "data": [["2026-03-01", 120], ["2026-03-02", 180], ["2026-03-03", 160], ["2026-03-04", 240],
              ["2026-03-05", 210], ["2026-03-06", 300], ["2026-03-07", 280], ["2026-03-08", 350]]}
  ],
  "referenceLines": [{"x": "2026-03-05", "label": "Launch"}]
}''',
  'stacked': '''
{
  "title": "Sales by channel",
  "categories": ["Q1", "Q2", "Q3", "Q4"],
  "stacked": true,
  "horizontal": true,
  "series": [
    {"type": "bar", "name": "Online", "data": [5, 7, 8, 11], "labels": true},
    {"type": "bar", "name": "Retail", "data": [4, 4, 5, 6], "labels": true},
    {"type": "bar", "name": "Partners", "data": [1, 2, 2, 3], "labels": true}
  ]
}''',
  'percent': '''
{
  "title": "Share of orders",
  "categories": ["Jan", "Feb", "Mar"],
  "stacked": "percent",
  "horizontal": true,
  "y": {"suffix": " orders"},
  "series": [
    {"type": "bar", "name": "Online", "data": [30, 60, 10], "labels": true},
    {"type": "bar", "name": "Retail", "data": [20, 40, 30], "labels": true}
  ]
}''',
  'areas': '''
{
  "title": "Energy mix",
  "stacked": true,
  "y": {"suffix": " TWh"},
  "series": [
    {"type": "area", "name": "Solar", "data": [[2020, 3], [2021, 5], [2022, 8], [2023, 12], [2024, 17]]},
    {"type": "area", "name": "Wind", "data": [[2020, 10], [2021, 12], [2022, 13], [2023, 16], [2024, 18]]},
    {"type": "area", "name": "Hydro", "data": [[2020, 20], [2021, 19], [2022, 21], [2023, 20], [2024, 22]]}
  ]
}''',
  'lines': '''
{
  "title": "Forecast",
  "grid": false,
  "animate": false,
  "tooltip": false,
  "legend": "none",
  "x": {"type": "linear", "show": false},
  "y": {"type": "log", "reversed": true},
  "series": [
    {"type": "line", "name": "Measured", "width": 3, "data": [1, 3, 10, 30, 100]},
    {"type": "line", "name": "Forecast", "dash": true, "curve": "step", "data": [[4, 100], [5, 300], [6, 1000]]}
  ]
}''',
  'moving average': '''
{
  "title": "Orders",
  "categories": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"],
  "series": [
    {"type": "bar", "name": "Daily orders", "data": [12, 9, 15, 21, 12, 18, 30]},
    {"type": "line", "name": "3-day mean", "movingAverage": 3, "points": true,
     "data": [12, 9, 15, 21, 12, 18, 30]}
  ]
}''',
  'exponential moving average': '''
{
  "series": [
    {"type": "line", "name": "EMA 3", "exponentialMovingAverage": 3,
     "data": [[4, 20], [1, 2], [3, 6], [2, 4], [5, null], [7, 6], [6, 9], [8, 3]]}
  ]
}''',
  'scatter': '''
{
  "title": "Height and weight",
  "x": {"title": "Height", "suffix": " cm"},
  "y": {"suffix": " kg"},
  "series": [
    {"type": "scatter", "name": "Group A",
     "data": [[160, 55, 3], [165, 62, 8], [170, 68, 5], [175, 72, 12], [180, 80, 6]]},
    {"type": "scatter", "name": "Group B", "data": [[158, 60], [168, 70], [172, 77], [178, 84], [185, 92]]}
  ]
}''',
  'candles': r'''
{
  "title": "ACME",
  "y": {"prefix": "$"},
  "series": [
    {"type": "candlestick", "name": "ACME", "style": "hollow", "upColor": "#26A69A", "downColor": "#EF5350",
     "data": [["2026-03-02", 10, 12, 9.5, 11.5], ["2026-03-03", 11.5, 12.5, 11, 11.2],
              ["2026-03-04", 11.2, 11.8, 10.2, 10.5], ["2026-03-05", 10.5, 11.9, 10.4, 11.7],
              ["2026-03-06", 11.7, 13.2, 11.5, 13], ["2026-03-09", 13, 13.4, 12.1, 12.4],
              ["2026-03-10", 12.4, 12.9, 11.8, 12.8], ["2026-03-11", 12.8, 14, 12.6, 13.8]]}
  ]
}''',
  'pie': '''
{
  "title": "Spending",
  "y": {"prefix": "€"},
  "series": [
    {"type": "pie", "hole": 0.6, "labels": true,
     "data": [["Rent", 1200], ["Food", 640], ["Travel", 310], ["Savings", 520], ["Fun", 230]]}
  ]
}''',
  'histogram': '''
{
  "title": "Wait times",
  "x": {"suffix": " min"},
  "series": [{"type": "histogram", "name": "Calls", "binWidth": 5,
              "labels": true, "data": [10, 2, 15, 5, 6, null, 3, 5]}]
}''',
  'histogram bins': '''
{
  "series": [{"type": "histogram", "bins": 3, "data": [1, 2, 3, 5, 6, 9]}]
}''',
  'wrapped radar': '''
{
  "maxLabelWidth": 88,
  "maxLabelLines": 2,
  "categories": ["Battery life", "Charging speed", "Camera quality", "Screen brightness"],
  "series": [{"type": "radar", "data": [8, 6, 7, 4]}]
}''',
  'radar': '''
{
  "title": "Two models",
  "categories": ["Speed", "Range", "Comfort", "Price", "Safety"],
  "y": {"min": 0, "max": 10},
  "series": [
    {"type": "radar", "name": "Model A", "data": [8, 6, 7, 4, 9]},
    {"type": "radar", "name": "Model B", "fill": false, "data": [5, 9, 6, 8, 6]}
  ]
}''',
  'rose': '''
{
  "title": "Rain by month",
  "y": {"suffix": " mm"},
  "categories": ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
  "series": [{"type": "rose", "name": "Rain", "data": [78, 62, 55, 41, 48, 36, 30, 42, 58, 84, 96, 90]}]
}''',
  'gauge': '''
{
  "title": "CPU load",
  "y": {"suffix": "%"},
  "series": [{"type": "gauge", "name": "Load", "value": 72}]
}''',
  'dial': '''
{
  "y": {"min": 10, "max": 30, "suffix": " °C"},
  "series": [
    {"type": "gauge", "name": "Target", "value": 21, "needle": true,
     "zones": [{"from": 10, "to": 18, "color": "#4E79A7"}, {"from": 18, "to": 24, "color": "#59A14F"},
               {"from": 24, "to": 30, "color": "#E15759"}]}
  ]
}''',
  'rings': '''
{
  "title": "Today",
  "y": {"suffix": "%"},
  "series": [
    {"type": "gauge", "name": "Stand", "value": 45},
    {"type": "gauge", "name": "Exercise", "value": 64},
    {"type": "gauge", "name": "Move", "value": 82}
  ]
}''',
  'heatmap': '''
{
  "title": "Visits",
  "categories": ["6:00", "9:00", "12:00", "15:00", "18:00", "21:00"],
  "series": [
    {"type": "heatmap", "name": "Visits", "rows": ["Mon", "Tue", "Wed", "Thu", "Fri"], "steps": 4,
     "min": 0, "max": 80, "colors": ["#EEF3F9", "#4E79A7"], "labels": true,
     "data": [[4, 30, 62, 40, 55, 12], [6, 34, 70, 44, 60, 15], [5, 28, 66, 38, 58, 14],
              [7, 36, 74, 47, 64, 18], [9, 25, 50, 35, 80, 40]]}
  ]
}''',
  'calendar': '''
{
  "title": "Commits",
  "series": [
    {"type": "calendar", "name": "Commits", "steps": 4, "color": "#2E7D32", "weekStart": "sunday",
     "data": [["2026-01-05", 3], ["2026-01-06", 5], ["2026-01-07", 1], ["2026-01-12", 8],
              ["2026-01-14", 2], ["2026-01-20", 6], ["2026-01-27", 4], ["2026-02-02", 7],
              ["2026-02-03", 2], ["2026-02-10", 8], ["2026-02-18", 3], ["2026-02-24", 5],
              ["2026-03-03", 6], ["2026-03-11", 1], ["2026-03-17", 8], ["2026-03-25", 4],
              ["2026-03-31", 2]]}
  ]
}''',
  'treemap': '''
{
  "title": "Population",
  "y": {"suffix": "m"},
  "series": [
    {"type": "treemap", "name": "Population",
     "data": [["Germany", 84, "Europe"], ["France", 68, "Europe"], ["Italy", 59, "Europe"],
              ["Spain", 48, "Europe"], ["Japan", 124, "Asia"], ["Vietnam", 100, "Asia"],
              ["Thailand", 72, "Asia"], ["Brazil", 216, ["Americas", "South"]],
              ["Argentina", 46, ["Americas", "South"]], ["Mexico", 129, ["Americas", "North"]],
              ["Canada", 40, ["Americas", "North"]]]}
  ]
}''',
  'timeline': '''
{
  "title": "Release plan",
  "minBarWidth": 6,
  "maxBarWidth": 20,
  "categories": ["Design", "Build", "Test", "Launch"],
  "series": [
    {"type": "timeline", "name": "Done",
     "data": [["Design", "2026-03-02", "2026-03-09", "Sketches"], ["Design", "2026-03-10", "2026-03-13", "Review"],
              ["Build", "2026-03-09", "2026-03-20", "Backend"]]},
    {"type": "timeline", "name": "Planned",
     "data": [["Build", "2026-03-20", "2026-04-01", "App"], ["Test", "2026-03-25", "2026-04-08", "Beta"],
              ["Launch", "2026-04-08", "2026-04-10", "Release"]]}
  ]
}''',
};

/// [value] with every property it leaves out written as null: what an answer
/// to [schema], the strict schema of the format, looks like.
Object? spelledOut(Object? value, Map<String, Object?> schema) {
  final List<Object?>? anyOf = schema['anyOf'] as List<Object?>?;
  if (anyOf != null) {
    for (final Map<String, Object?> option in anyOf.cast<Map<String, Object?>>()) {
      final bool sameKind =
          (value is Map<String, Object?> && option['type'] == 'object') ||
          (value is List<Object?> && option['type'] == 'array');
      if (sameKind) return spelledOut(value, option);
    }
    return value;
  }
  if (value is Map<String, Object?> && schema['type'] == 'object') {
    final Map<String, Object?> properties = schema['properties']! as Map<String, Object?>;
    return <String, Object?>{
      for (final MapEntry<String, Object?> property in properties.entries)
        property.key: spelledOut(value[property.key], property.value! as Map<String, Object?>),
    };
  }
  if (value is List<Object?> && schema['type'] == 'array') {
    final Map<String, Object?> items = schema['items']! as Map<String, Object?>;
    return <Object?>[for (final Object? item in value) spelledOut(item, items)];
  }
  return value;
}
