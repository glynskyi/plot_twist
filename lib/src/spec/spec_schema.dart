// The properties a chart description may have, each with the JSON Schema of
// its value. The parser accepts exactly these names and `ChartSpec.schema` is
// built from the same tables, so the two cannot drift apart.
//
// The descriptions are what a language model reads to write a chart, so each
// says what the property does and which values it takes.

/// The properties of one object of a description, by name.
typedef SpecProperties = Map<String, Map<String, Object?>>;

const Map<String, Object?> _string = <String, Object?>{'type': 'string'};
const Map<String, Object?> _number = <String, Object?>{'type': 'number'};
const Map<String, Object?> _null = <String, Object?>{'type': 'null'};

const String _colorHint = 'a hex string such as "#4E79A7"';

/// The names of the series types, in the order of `SpecSeriesType`.
const List<String> specSeriesTypes = <String>[
  'line',
  'area',
  'bar',
  'scatter',
  'candlestick',
  'heatmap',
  'calendar',
  'pie',
  'radar',
  'rose',
  'gauge',
  'treemap',
  'timeline',
  'histogram',
];

/// The properties of an axis: `x`, `y` and `y2`.
const SpecProperties specAxisProperties = <String, Map<String, Object?>>{
  'type': <String, Object?>{
    'type': 'string',
    'enum': <String>['linear', 'log', 'time', 'category'],
    'description':
        'How values are spaced. Left out, it follows the data: "category" when there are '
        'categories or the x values are names, "time" when they are dates, else "linear". '
        'A y axis is "linear" or "log".',
  },
  'title': <String, Object?>{'type': 'string', 'description': 'A title written beside the axis.'},
  'min': <String, Object?>{
    'anyOf': <Object?>[_number, _string],
    'description':
        'The low end of the axis: a number, or a date string on a time axis. Left out, the '
        'axis fits the data.',
  },
  'max': <String, Object?>{
    'anyOf': <Object?>[_number, _string],
    'description': 'The high end of the axis. Left out, the axis fits the data.',
  },
  'prefix': <String, Object?>{
    'type': 'string',
    'description': 'Written before every value of the axis, such as "\$".',
  },
  'suffix': <String, Object?>{
    'type': 'string',
    'description': 'Written after every value of the axis, such as "%" or " km".',
  },
  'reversed': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the values run the other way. Default false.',
  },
  'show': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the axis and its labels are drawn. Default true.',
  },
};

/// The properties of a coloured arc of a gauge.
const SpecProperties specZoneProperties = <String, Map<String, Object?>>{
  'from': <String, Object?>{'type': 'number', 'description': 'The value the zone starts at.'},
  'to': <String, Object?>{'type': 'number', 'description': 'The value the zone ends at.'},
  'color': <String, Object?>{
    'type': 'string',
    'description': 'The colour of the zone: $_colorHint.',
  },
};

/// The properties of a reference line.
const SpecProperties specLineProperties = <String, Map<String, Object?>>{
  'y': <String, Object?>{
    'type': 'number',
    'description': 'The value a horizontal line lies at. Give either y or x.',
  },
  'x': <String, Object?>{
    'anyOf': <Object?>[_number, _string],
    'description':
        'The position a vertical line stands at: a number, a category name or a date string.',
  },
  'label': <String, Object?>{'type': 'string', 'description': 'A short text at the line.'},
  'color': <String, Object?>{
    'type': 'string',
    'description': 'The colour of the line: $_colorHint.',
  },
  'dash': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the line is dashed. Default true.',
  },
  'axis': <String, Object?>{
    'type': 'string',
    'enum': <String>['y', 'y2'],
    'description': 'The value axis a horizontal line is measured on. Default "y".',
  },
};

/// The properties of a reference band.
const SpecProperties specBandProperties = <String, Map<String, Object?>>{
  'y': <String, Object?>{
    'type': 'array',
    'items': _number,
    'description': 'Two values in increasing order, such as [18, 24]. Give either y or x.',
  },
  'x': <String, Object?>{
    'type': 'array',
    'items': <String, Object?>{
      'anyOf': <Object?>[_number, _string],
    },
    'description':
        'Two positions in order. Use numbers, dates or category names. Both categories '
        'are included. Repeat a name to shade just that category.',
  },
  'axis': <String, Object?>{
    'type': 'string',
    'enum': <String>['y', 'y2'],
    'description': 'The value axis of a band given by y. Default "y".',
  },
  'label': <String, Object?>{'type': 'string', 'description': 'A short text inside the band.'},
  'color': <String, Object?>{
    'type': 'string',
    'description': 'The fill colour, such as "#22C55E30" with the opacity last.',
  },
  'borderColor': <String, Object?>{
    'type': 'string',
    'description': 'The colour of the two edges: $_colorHint. By default the band has no edges.',
  },
  'borderWidth': <String, Object?>{
    'type': 'number',
    'description': 'Edge width in logical pixels from 0 to 24. Zero hides both edges.',
  },
  'dash': <String, Object?>{
    'type': 'boolean',
    'description': 'Set to true to draw dashed edges. Default false.',
  },
  'includeInRange': <String, Object?>{
    'type': 'boolean',
    'description': 'Include both ends in automatic ranges. Default true for y and false for x.',
  },
};

/// The properties of a series.
const SpecProperties specSeriesProperties = <String, Map<String, Object?>>{
  'type': <String, Object?>{
    'type': 'string',
    'enum': specSeriesTypes,
    'description':
        'What the series is drawn as. Lines, areas, bars, histograms, scatter plots and candlesticks can '
        'share one chart, and so can radar and rose series, and timelines. A pie, a heatmap, '
        'a calendar and a treemap are the only series of their chart. Several gauges make '
        'rings.',
  },
  'name': <String, Object?>{
    'type': 'string',
    'description': 'The name of the series in the legend and the tooltip.',
  },
  'data': <String, Object?>{
    'type': 'array',
    'items': <String, Object?>{
      'anyOf': <Object?>[
        _number,
        _null,
        <String, Object?>{
          'type': 'array',
          'items': <String, Object?>{
            'anyOf': <Object?>[
              _number,
              _string,
              _null,
              <String, Object?>{'type': 'array', 'items': _string},
            ],
          },
        },
      ],
    },
    'description':
        'The values of every type but a gauge. Either one number per position, as in '
        '[12, 15, 9], where null leaves a gap, or one row per point: [x, y], where x is a '
        'number, a category name or an ISO 8601 date such as "2026-03-01". Other rows: '
        '[x, low, high] for a bar or an area between two values, [x, y, size] for a bubble '
        'of a scatter plot, [x, open, high, low, close] for a candlestick and [date, value] '
        'for a calendar, where a day that is not listed counts as 0. A heatmap takes one '
        'list of numbers for each of its rows. A treemap takes [name, value] or [name, value, '
        'group] rows, where group is a name or a list of names, outermost first; a tile is as '
        'large as its value. A timeline takes [lane, start, end] or [lane, start, end, label] '
        'rows: a bar on the lane from start to end, which are both dates or both numbers. '
        'A histogram counts a flat list of numeric observations on a linear x axis, ignoring nulls.',
  },
  'value': <String, Object?>{'type': 'number', 'description': 'The number a gauge shows.'},
  'color': <String, Object?>{
    'type': 'string',
    'description':
        'The colour of the series: $_colorHint. Left out, the series takes the next colour '
        'of the palette.',
  },
  'axis': <String, Object?>{
    'type': 'string',
    'enum': <String>['y', 'y2'],
    'description': 'The value axis the series is measured on. Default "y".',
  },
  'labels': <String, Object?>{
    'type': 'boolean',
    'description':
        'Whether each value is written at its mark; a pie writes the share of each slice. '
        'Default false.',
  },
  'curve': <String, Object?>{
    'type': 'string',
    'enum': <String>['linear', 'smooth', 'step'],
    'description': 'How a line or an area joins its points. Default "linear".',
  },
  'width': <String, Object?>{
    'type': 'number',
    'description': 'The width of a line in logical pixels. Default 2.',
  },
  'dash': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether a line is dashed. Default false.',
  },
  'points': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether a line has a dot on each point. Default false.',
  },
  'bins': <String, Object?>{
    'type': 'integer',
    'description':
        'Histogram only. Number of equal intervals from 1 to 10000. Omit binWidth. '
        'Omit both properties to choose a count automatically.',
  },
  'binWidth': <String, Object?>{
    'type': 'number',
    'description':
        'Histogram only. Positive width in data units. Edges fall at multiples of this width. '
        'Omit bins. Width increases if needed to fit at most 10000 intervals.',
  },
  'movingAverage': <String, Object?>{
    'type': 'integer',
    'description':
        'For a line, plot the mean of this many consecutive values in x order, including '
        'the current one. Use 1 to the number of rows. A null restarts the count. '
        'Omit exponentialMovingAverage on this line.',
  },
  'exponentialMovingAverage': <String, Object?>{
    'type': 'integer',
    'description':
        'For a line, use a period of 1 to the number of rows. Start with the mean of that '
        'many values in x order, then give each new value weight 2 / (period + 1). '
        'A null restarts the average. Omit movingAverage on this line.',
  },
  'style': <String, Object?>{
    'type': 'string',
    'enum': <String>['filled', 'hollow', 'ohlc'],
    'description': 'How a candlestick is drawn. Default "filled".',
  },
  'upColor': <String, Object?>{
    'type': 'string',
    'description': 'The colour of a candlestick that closes at or above its open.',
  },
  'downColor': <String, Object?>{
    'type': 'string',
    'description': 'The colour of a candlestick that closes below its open.',
  },
  'rows': <String, Object?>{
    'type': 'array',
    'items': _string,
    'description': 'The names of the rows of a heatmap, one for each list in data.',
  },
  'steps': <String, Object?>{
    'type': 'integer',
    'description':
        'Shows the values of a heatmap, a calendar or a treemap in this many bands of colour, '
        'which the legend lists, instead of a smooth scale. From 2 to 12.',
  },
  'min': <String, Object?>{
    'type': 'number',
    'description':
        'The value the first colour of a heatmap, a calendar or a treemap stands for. Defaults '
        'to the lowest value.',
  },
  'max': <String, Object?>{
    'type': 'number',
    'description':
        'The value the last colour of a heatmap, a calendar or a treemap stands for. Defaults '
        'to the highest value.',
  },
  'colors': <String, Object?>{
    'type': 'array',
    'items': _string,
    'description':
        'The colours of a heatmap, a calendar or a treemap from its lowest to its highest '
        'value, as hex strings. A treemap with groups takes a colour for each group instead, '
        'unless it has colors, steps, min or max.',
  },
  'weekStart': <String, Object?>{
    'type': 'string',
    'enum': <String>['monday', 'sunday'],
    'description': 'The first day of a week of a calendar. Default "monday".',
  },
  'hole': <String, Object?>{
    'type': 'number',
    'description':
        'The hole of a doughnut, as a fraction of the radius from 0 to 0.9. Default 0, '
        'which is a pie.',
  },
  'fill': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the shape of a radar series is filled. Default true.',
  },
  'zones': <String, Object?>{
    'type': 'array',
    'items': <String, Object?>{
      'type': 'object',
      'properties': specZoneProperties,
      'required': <String>['from', 'to', 'color'],
      'additionalProperties': false,
    },
    'description': 'Coloured arcs along the scale of a gauge, such as green, amber and red.',
  },
  'needle': <String, Object?>{
    'type': 'boolean',
    'description':
        'Whether a gauge points at its value with a needle instead of filling a ring. '
        'Defaults to true for a gauge with zones.',
  },
};

Map<String, Object?> _axis(String description) => <String, Object?>{
  'type': 'object',
  'properties': specAxisProperties,
  'additionalProperties': false,
  'description': description,
};

/// The properties of a chart description itself.
final SpecProperties specRootProperties = <String, Map<String, Object?>>{
  'version': <String, Object?>{'type': 'integer', 'description': 'The version of this format: 1.'},
  'title': <String, Object?>{'type': 'string', 'description': 'A title written above the chart.'},
  'description': <String, Object?>{
    'type': 'string',
    'description':
        'What the chart shows, in a sentence, for people who use a screen reader. Defaults '
        'to the title.',
  },
  'categories': <String, Object?>{
    'type': 'array',
    'items': _string,
    'description':
        'The names of the positions along x: the bars of a bar chart, the slices of a pie, '
        'the corners of a radar chart, the columns of a heatmap, the tiles of a treemap whose '
        'data is plain numbers. A series then gives one value for each name, in this order. '
        'For a timeline, the lanes from top to bottom.',
  },
  'x': _axis(
    'The axis the positions lie along: the horizontal one, unless the bars are horizontal. '
    'The dates or numbers along a timeline.',
  ),
  'y': _axis(
    'The value axis. Its prefix and suffix are written with every value, in a pie, a '
    'treemap and a gauge too. Its min and max are also the ends of a gauge and of a radar '
    'or rose chart. In a timeline it is the axis of the lanes, with a title and show only.',
  ),
  'y2': _axis('A second value axis on the right, for the series whose axis is "y2".'),
  'series': <String, Object?>{
    'type': 'array',
    'items': <String, Object?>{
      'type': 'object',
      'properties': specSeriesProperties,
      'required': <String>['type'],
      'additionalProperties': false,
    },
    'description': 'What the chart draws, from back to front. At least one series.',
  },
  'stacked': <String, Object?>{
    'anyOf': <Object?>[
      <String, Object?>{'type': 'boolean'},
      <String, Object?>{
        'type': 'string',
        'enum': <String>['percent'],
      },
    ],
    'description':
        'Use true to stack bars, areas or rose series of the same type and axis. '
        'Use "percent" for a 100% stack of non-negative values at each position. '
        'Missing values and rows with zero total contribute 0%. Default false.',
  },
  'horizontal': <String, Object?>{
    'type': 'boolean',
    'description':
        'Whether the bars lie: the positions then run from top to bottom and the values to '
        'the right. For a chart of bars only. Default false.',
  },
  'barWidth': <String, Object?>{
    'type': 'number',
    'description':
        'Fixed thickness of each bar or timeline task in logical pixels, greater than zero. '
        'Leave out minBarWidth and maxBarWidth when using barWidth.',
  },
  'minBarWidth': <String, Object?>{
    'type': 'number',
    'description':
        'Lower limit on the automatic thickness of each bar or timeline task, in logical '
        'pixels. Use a positive number. Close rows may overlap.',
  },
  'maxBarWidth': <String, Object?>{
    'type': 'number',
    'description':
        'Upper limit on the automatic thickness of each bar or timeline task, in logical '
        'pixels. Use a positive number at least as large as minBarWidth.',
  },
  'maxLabelWidth': <String, Object?>{
    'type': 'number',
    'description':
        'Radar and rose charts only. Positive width limit for category names in logical pixels.',
  },
  'maxLabelLines': <String, Object?>{
    'type': 'integer',
    'description':
        'Radar and rose charts only. Wrap category labels onto 1 to 20 lines and shorten with an ellipsis.',
  },
  'legend': <String, Object?>{
    'type': 'string',
    'enum': <String>['top', 'bottom', 'left', 'right', 'none'],
    'description':
        'Where the legend is. Left out, it is below the chart when there are several named '
        'series, slices, groups of a treemap or bands of colour.',
  },
  'tooltip': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the values under the pointer are shown. Default true.',
  },
  'zoom': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the user can pan and zoom along x. Default false.',
  },
  'grid': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether grid lines are drawn. Default true.',
  },
  'animate': <String, Object?>{
    'type': 'boolean',
    'description': 'Whether the series are drawn in when the chart appears. Default true.',
  },
  'colors': <String, Object?>{
    'type': 'array',
    'items': _string,
    'description':
        'The colours of the series, or of the slices of a pie, in order, as hex strings '
        'such as "#4E79A7". Left out, the chart uses the palette of the app.',
  },
  'referenceLines': <String, Object?>{
    'type': 'array',
    'items': <String, Object?>{
      'type': 'object',
      'properties': specLineProperties,
      'additionalProperties': false,
    },
    'description': 'Lines across the plot at one value each, such as a target or a limit.',
  },
  'referenceBands': <String, Object?>{
    'type': 'array',
    'items': <String, Object?>{
      'type': 'object',
      'properties': specBandProperties,
      'additionalProperties': false,
    },
    'description': 'Shade intervals such as target ranges or weekends behind the series.',
  },
};

Object? _frozen(Object? value) => switch (value) {
  final Map<String, Object?> map => Map<String, Object?>.unmodifiable(<String, Object?>{
    for (final MapEntry<String, Object?> entry in map.entries) entry.key: _frozen(entry.value),
  }),
  final List<Object?> list => List<Object?>.unmodifiable(list.map(_frozen)),
  _ => value,
};

/// The JSON Schema of a chart description, as an unmodifiable map.
Map<String, Object?> buildSpecSchema() =>
    _frozen(<String, Object?>{
          'type': 'object',
          'description':
              'A chart. "series" says what is drawn; everything else has a default. Lines, '
              'areas, bars, scatter plots and candlesticks have x and y axes. A pie, a radar '
              'chart, a rose chart and a gauge are drawn on a circle. A treemap cuts a '
              'rectangle into tiles, and a timeline lays bars from a start to an end on lanes.',
          'properties': specRootProperties,
          'required': <String>['series'],
          'additionalProperties': false,
        })!
        as Map<String, Object?>;

// A property that may be left out, written for a schema in which every
// property is required: it takes null instead. The description stays beside
// `anyOf`, where a reader of the schema looks for it.
Map<String, Object?> _nullable(Map<String, Object?> schema) {
  final Map<String, Object?> rest = <String, Object?>{...schema}..remove('description');
  final Object? options = rest['anyOf'];
  return <String, Object?>{
    'anyOf': <Object?>[
      if (rest.length == 1 && options is List<Object?>) ...options else rest,
      _null,
    ],
    'description': ?schema['description'],
  };
}

Object? _strict(Object? schema) {
  if (schema is List<Object?>) return schema.map(_strict).toList();
  if (schema is! Map<String, Object?>) return schema;
  final Object? properties = schema['properties'];
  if (properties is! Map<String, Object?>) {
    return <String, Object?>{
      for (final MapEntry<String, Object?> entry in schema.entries) entry.key: _strict(entry.value),
    };
  }
  final Set<Object?> required = <Object?>{...?schema['required'] as List<Object?>?};
  return <String, Object?>{
    for (final MapEntry<String, Object?> entry in schema.entries)
      if (entry.key != 'properties' && entry.key != 'required') entry.key: entry.value,
    'properties': <String, Object?>{
      for (final MapEntry<String, Object?> property in properties.entries)
        property.key: required.contains(property.key)
            ? _strict(property.value)
            : _nullable(_strict(property.value)! as Map<String, Object?>),
    },
    'required': properties.keys.toList(),
  };
}

/// The schema of [buildSpecSchema] for a mode that holds a model to it
/// exactly: every property is required, and one that may be left out takes
/// null.
Map<String, Object?> buildStrictSpecSchema() =>
    _frozen(_strict(buildSpecSchema()))! as Map<String, Object?>;
