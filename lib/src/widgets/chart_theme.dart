import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Colours and text styles used by the built-in chart widgets.
@immutable
class ChartThemeData {
  /// Creates a chart theme.
  const ChartThemeData({
    required this.foreground,
    required this.gridColor,
    required this.axisColor,
    required this.labelStyle,
    required this.palette,
    required this.crosshairColor,
    required this.tooltipColor,
    required this.tooltipTextStyle,
  });

  /// A theme derived from a text colour, for either brightness.
  factory ChartThemeData.fallback({
    Color? foreground,
    TextStyle? textStyle,
    Brightness brightness = Brightness.light,
  }) {
    final Color fg =
        foreground ??
        (brightness == Brightness.dark ? const Color(0xFFE6E6E6) : const Color(0xFF1F1F1F));
    final bool dark = brightness == Brightness.dark;
    return ChartThemeData(
      foreground: fg,
      gridColor: fg.withValues(alpha: 0.10),
      axisColor: fg.withValues(alpha: 0.35),
      labelStyle: (textStyle ?? const TextStyle()).copyWith(
        fontSize: 11,
        height: 1.2,
        color: fg.withValues(alpha: 0.72),
      ),
      palette: defaultPalette,
      crosshairColor: fg.withValues(alpha: 0.45),
      tooltipColor: dark ? const Color(0xFFF2F2F2) : const Color(0xFF2B2B2B),
      tooltipTextStyle: (textStyle ?? const TextStyle()).copyWith(
        fontSize: 12,
        height: 1.3,
        color: dark ? const Color(0xFF1F1F1F) : const Color(0xFFFFFFFF),
      ),
    );
  }

  /// A theme made of the colours of the design system of an app.
  ///
  /// plot_twist imports no design library, so the colours are handed over
  /// one by one. From a Material theme, whichever package it comes from:
  ///
  /// ```dart
  /// ChartThemeData chartThemeOf(ThemeData theme) {
  ///   final ColorScheme scheme = theme.colorScheme;
  ///   return ChartThemeData.fromColors(
  ///     foreground: scheme.onSurface,
  ///     labelColor: scheme.onSurfaceVariant,
  ///     axisColor: scheme.outline,
  ///     gridColor: scheme.outlineVariant,
  ///     seed: scheme.primary,
  ///     tooltipColor: scheme.inverseSurface,
  ///     tooltipForeground: scheme.onInverseSurface,
  ///     textStyle: theme.textTheme.bodySmall,
  ///   );
  /// }
  /// ```
  ///
  /// Only [foreground] is needed: the colour of text on the background of
  /// the chart. What is left out is derived from it as [fallback] does.
  ///
  /// The series take their colours from [palette]. Without one, a [seed]
  /// gives the colours of [seededPalette]: the seed first, and after it
  /// other hues of the same strength. With neither, the palette is
  /// [defaultPalette].
  factory ChartThemeData.fromColors({
    required Color foreground,
    Color? labelColor,
    Color? axisColor,
    Color? gridColor,
    Color? crosshairColor,
    Color? seed,
    List<Color>? palette,
    Color? tooltipColor,
    Color? tooltipForeground,
    TextStyle? textStyle,
  }) {
    // Light text stands on a dark background.
    final Brightness brightness = foreground.computeLuminance() > 0.5
        ? Brightness.dark
        : Brightness.light;
    final ChartThemeData base = ChartThemeData.fallback(
      foreground: foreground,
      textStyle: textStyle,
      brightness: brightness,
    );
    return base.copyWith(
      gridColor: gridColor,
      axisColor: axisColor,
      crosshairColor: crosshairColor ?? axisColor,
      labelStyle: labelColor == null ? null : base.labelStyle.copyWith(color: labelColor),
      palette: palette ?? (seed == null ? null : seededPalette(seed, brightness: brightness)),
      tooltipColor: tooltipColor,
      tooltipTextStyle: tooltipForeground == null
          ? null
          : base.tooltipTextStyle.copyWith(color: tooltipForeground),
    );
  }

  /// Colours for [count] series that start from [seed]: the seed itself, and
  /// after it hues around the colour wheel with the strength of the seed.
  ///
  /// Each hue is far from the one before it, so two series next to each
  /// other are easy to tell apart, and the colours take turns in being a
  /// little lighter and a little darker. They are worked out in the OKLCH
  /// colour space, where equal steps look equal. For a [brightness] of dark
  /// the colours are lighter, to stand on a dark background. A seed without
  /// colour (a grey) still gives hues.
  static List<Color> seededPalette(
    Color seed, {
    int count = 8,
    Brightness brightness = Brightness.light,
  }) {
    assert(count > 0, 'A palette has a colour');
    final (double l, double c, double h) = _toOklch(seed);
    final bool dark = brightness == Brightness.dark;
    // Light enough to be told from the text and dark enough to be seen on
    // the background.
    final double lightness = l.clamp(dark ? 0.66 : 0.5, dark ? 0.8 : 0.68);
    final double chroma = math.max(c, 0.1);
    // The golden angle: each new hue lands in the widest gap left.
    const double step = 2.399963229728653;
    return <Color>[
      seed,
      for (int k = 1; k < count; k++)
        _fromOklch(lightness + (k.isOdd ? 0.05 : -0.05), chroma, h + k * step),
    ];
  }

  // sRGB to OKLCH (Björn Ottosson, 2020): lightness from 0 to 1, chroma from
  // 0 to about 0.4 and the hue in radians.
  static (double, double, double) _toOklch(Color color) {
    double linear(double v) =>
        v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    double root(double v) =>
        v < 0 ? -math.pow(-v, 1 / 3).toDouble() : math.pow(v, 1 / 3).toDouble();
    final double r = linear(color.r);
    final double g = linear(color.g);
    final double b = linear(color.b);
    final double l = root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final double m = root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final double s = root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    final double lightness = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
    final double a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
    final double bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
    return (lightness, math.sqrt(a * a + bb * bb), math.atan2(bb, a));
  }

  // OKLCH to sRGB. A colour the screen cannot show loses chroma until it can.
  static Color _fromOklch(double lightness, double chroma, double hue) {
    (double, double, double) rgb(double c) {
      final double a = c * math.cos(hue);
      final double b = c * math.sin(hue);
      final double l = lightness + 0.3963377774 * a + 0.2158037573 * b;
      final double m = lightness - 0.1055613458 * a - 0.0638541728 * b;
      final double s = lightness - 0.0894841775 * a - 1.2914855480 * b;
      final double l3 = l * l * l;
      final double m3 = m * m * m;
      final double s3 = s * s * s;
      return (
        4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3,
        -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3,
        -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3,
      );
    }

    bool shown((double, double, double) v) =>
        v.$1 >= -1e-4 &&
        v.$1 <= 1 + 1e-4 &&
        v.$2 >= -1e-4 &&
        v.$2 <= 1 + 1e-4 &&
        v.$3 >= -1e-4 &&
        v.$3 <= 1 + 1e-4;
    double c = chroma;
    if (!shown(rgb(c))) {
      double low = 0;
      double high = chroma;
      for (int i = 0; i < 16; i++) {
        final double mid = (low + high) / 2;
        if (shown(rgb(mid))) {
          low = mid;
        } else {
          high = mid;
        }
      }
      c = low;
    }
    double encoded(double v) {
      final double x = v.clamp(0.0, 1.0);
      return x <= 0.0031308 ? x * 12.92 : 1.055 * math.pow(x, 1 / 2.4) - 0.055;
    }

    final (double r, double g, double b) = rgb(c);
    return Color.from(alpha: 1, red: encoded(r), green: encoded(g), blue: encoded(b));
  }

  /// The colours that series without one of their own take in turn.
  ///
  /// Each is easy to tell from the next one, also with a red-green colour
  /// blindness. That does not hold for every pair: the third and the fifth,
  /// red and green, look the same with deuteranopia. Where it matters which
  /// series is which, write their names next to them or pass a [palette] of
  /// your own.
  static const List<Color> defaultPalette = <Color>[
    Color(0xFF4E79A7),
    Color(0xFFF28E2B),
    Color(0xFFE15759),
    Color(0xFF76B7B2),
    Color(0xFF59A14F),
    Color(0xFFEDC948),
    Color(0xFFB07AA1),
    Color(0xFFFF9DA7),
  ];

  /// The base content colour.
  final Color foreground;

  /// Colour of grid lines.
  final Color gridColor;

  /// Colour of axis lines and tick marks.
  final Color axisColor;

  /// Text style of axis labels.
  final TextStyle labelStyle;

  /// Colours for series that do not specify one.
  final List<Color> palette;

  /// Colour of crosshair lines.
  final Color crosshairColor;

  /// Background of the default tooltip.
  final Color tooltipColor;

  /// Text style of the default tooltip.
  final TextStyle tooltipTextStyle;

  /// The palette colour for the series at [index], wrapping around.
  Color seriesColor(int index) => palette[index % palette.length];

  /// A copy with some fields replaced.
  ChartThemeData copyWith({
    Color? foreground,
    Color? gridColor,
    Color? axisColor,
    TextStyle? labelStyle,
    List<Color>? palette,
    Color? crosshairColor,
    Color? tooltipColor,
    TextStyle? tooltipTextStyle,
  }) => ChartThemeData(
    foreground: foreground ?? this.foreground,
    gridColor: gridColor ?? this.gridColor,
    axisColor: axisColor ?? this.axisColor,
    labelStyle: labelStyle ?? this.labelStyle,
    palette: palette ?? this.palette,
    crosshairColor: crosshairColor ?? this.crosshairColor,
    tooltipColor: tooltipColor ?? this.tooltipColor,
    tooltipTextStyle: tooltipTextStyle ?? this.tooltipTextStyle,
  );

  @override
  bool operator ==(Object other) =>
      other is ChartThemeData &&
      other.foreground == foreground &&
      other.gridColor == gridColor &&
      other.axisColor == axisColor &&
      other.labelStyle == labelStyle &&
      listEquals(other.palette, palette) &&
      other.crosshairColor == crosshairColor &&
      other.tooltipColor == tooltipColor &&
      other.tooltipTextStyle == tooltipTextStyle;

  @override
  int get hashCode => Object.hash(
    foreground,
    gridColor,
    axisColor,
    labelStyle,
    Object.hashAll(palette),
    crosshairColor,
    tooltipColor,
    tooltipTextStyle,
  );
}

/// Applies a [ChartThemeData] to the charts below it.
///
/// Without a `ChartTheme`, charts derive their colours from the ambient
/// `DefaultTextStyle`, so they follow light and dark app themes by default.
class ChartTheme extends InheritedWidget {
  /// Creates a chart theme.
  const ChartTheme({super.key, required this.data, required super.child});

  /// The theme for the subtree.
  final ChartThemeData data;

  /// The theme for [context].
  static ChartThemeData of(BuildContext context) {
    final ChartTheme? theme = context.dependOnInheritedWidgetOfExactType<ChartTheme>();
    if (theme != null) return theme.data;
    final TextStyle style = DefaultTextStyle.of(context).style;
    final Brightness brightness = MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light;
    return ChartThemeData.fallback(
      foreground: style.color,
      textStyle: style,
      brightness: style.color == null
          ? brightness
          : (style.color!.computeLuminance() > 0.5 ? Brightness.dark : Brightness.light),
    );
  }

  @override
  bool updateShouldNotify(ChartTheme oldWidget) => oldWidget.data != data;
}
