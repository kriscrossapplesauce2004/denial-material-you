/// The colour maths, in pure Dart so it can be tested without an engine.
///
/// Everything here works on ARGB integers. `theme.dart` turns the result into
/// Flutter's `ColorScheme` and `ThemeData`.
library;

import 'dart:math' as math;

import 'package:material_color_utilities/material_color_utilities.dart';

/// How strongly the wallpaper colours the shell. The names are what people
/// see; the order is the order of the picker.
enum ColorStyle {
  /// Material's Tonal Spot: calm, the default.
  tonalSpot('tonalSpot', 'Soft'),
  vibrant('vibrant', 'Vibrant'),
  expressive('expressive', 'Expressive'),

  /// Material's Fidelity: stays closest to the wallpaper's own colour.
  fidelity('fidelity', 'True to wallpaper'),
  neutral('neutral', 'Muted'),
  monochrome('monochrome', 'Black and white'),
  rainbow('rainbow', 'Rainbow'),
  fruitSalad('fruitSalad', 'Fruit salad');

  const ColorStyle(this.key, this.label);

  /// Stable identity in the preferences file.
  final String key;

  /// Plain words for the picker.
  final String label;

  static ColorStyle parse(Object? value) {
    for (final style in values) {
      if (style.key == value) return style;
    }
    return tonalSpot;
  }
}

/// Every Material 3 colour role, as ARGB.
final class MaterialYouTones {
  MaterialYouTones._(DynamicScheme s)
    : dark = s.isDark,
      primary = s.primary,
      onPrimary = s.onPrimary,
      primaryContainer = s.primaryContainer,
      onPrimaryContainer = s.onPrimaryContainer,
      primaryFixed = s.primaryFixed,
      primaryFixedDim = s.primaryFixedDim,
      onPrimaryFixed = s.onPrimaryFixed,
      onPrimaryFixedVariant = s.onPrimaryFixedVariant,
      secondary = s.secondary,
      onSecondary = s.onSecondary,
      secondaryContainer = s.secondaryContainer,
      onSecondaryContainer = s.onSecondaryContainer,
      secondaryFixed = s.secondaryFixed,
      secondaryFixedDim = s.secondaryFixedDim,
      onSecondaryFixed = s.onSecondaryFixed,
      onSecondaryFixedVariant = s.onSecondaryFixedVariant,
      tertiary = s.tertiary,
      onTertiary = s.onTertiary,
      tertiaryContainer = s.tertiaryContainer,
      onTertiaryContainer = s.onTertiaryContainer,
      tertiaryFixed = s.tertiaryFixed,
      tertiaryFixedDim = s.tertiaryFixedDim,
      onTertiaryFixed = s.onTertiaryFixed,
      onTertiaryFixedVariant = s.onTertiaryFixedVariant,
      error = s.error,
      onError = s.onError,
      errorContainer = s.errorContainer,
      onErrorContainer = s.onErrorContainer,
      surface = s.surface,
      surfaceDim = s.surfaceDim,
      surfaceBright = s.surfaceBright,
      surfaceContainerLowest = s.surfaceContainerLowest,
      surfaceContainerLow = s.surfaceContainerLow,
      surfaceContainer = s.surfaceContainer,
      surfaceContainerHigh = s.surfaceContainerHigh,
      surfaceContainerHighest = s.surfaceContainerHighest,
      onSurface = s.onSurface,
      onSurfaceVariant = s.onSurfaceVariant,
      outline = s.outline,
      outlineVariant = s.outlineVariant,
      shadow = s.shadow,
      scrim = s.scrim,
      inverseSurface = s.inverseSurface,
      onInverseSurface = s.inverseOnSurface,
      inversePrimary = s.inversePrimary,
      surfaceTint = s.surfaceTint;

  /// Builds the scheme for a wallpaper seed. [contrast] runs from -1 to 1;
  /// 0 is Material's standard contrast.
  factory MaterialYouTones.from(
    int seedArgb, {
    ColorStyle style = ColorStyle.tonalSpot,
    bool dark = true,
    double contrast = 0,
  }) {
    final hct = Hct.fromInt(seedArgb | 0xFF000000);
    final scheme = switch (style) {
      ColorStyle.tonalSpot => SchemeTonalSpot(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.vibrant => SchemeVibrant(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.expressive => SchemeExpressive(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.fidelity => SchemeFidelity(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.neutral => SchemeNeutral(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.monochrome => SchemeMonochrome(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.rainbow => SchemeRainbow(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
      ColorStyle.fruitSalad => SchemeFruitSalad(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: contrast,
      ),
    };
    return MaterialYouTones._(scheme);
  }

  final bool dark;
  final int primary, onPrimary, primaryContainer, onPrimaryContainer;
  final int primaryFixed, primaryFixedDim, onPrimaryFixed;
  final int onPrimaryFixedVariant;
  final int secondary, onSecondary, secondaryContainer, onSecondaryContainer;
  final int secondaryFixed, secondaryFixedDim, onSecondaryFixed;
  final int onSecondaryFixedVariant;
  final int tertiary, onTertiary, tertiaryContainer, onTertiaryContainer;
  final int tertiaryFixed, tertiaryFixedDim, onTertiaryFixed;
  final int onTertiaryFixedVariant;
  final int error, onError, errorContainer, onErrorContainer;
  final int surface, surfaceDim, surfaceBright;
  final int surfaceContainerLowest, surfaceContainerLow, surfaceContainer;
  final int surfaceContainerHigh, surfaceContainerHighest;
  final int onSurface, onSurfaceVariant, outline, outlineVariant;
  final int shadow, scrim, inverseSurface, onInverseSurface, inversePrimary;
  final int surfaceTint;
}

/// WCAG relative luminance of an opaque ARGB colour.
double relativeLuminance(int argb) {
  double channel(int shift) {
    final c = ((argb >> shift) & 0xFF) / 255.0;
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0);
}

/// WCAG contrast ratio between two opaque colours, from 1 to 21.
double contrastRatio(int a, int b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// [fill] painted at [alpha] over the opaque [backdrop], as Flutter blends it
/// (per channel, in sRGB).
int composite(int fill, int backdrop, double alpha) {
  int mix(int shift) {
    final f = (fill >> shift) & 0xFF;
    final b = (backdrop >> shift) & 0xFF;
    return (f * alpha + b * (1 - alpha)).round().clamp(0, 255);
  }

  return 0xFF000000 | (mix(16) << 16) | (mix(8) << 8) | mix(0);
}

/// The backdrops glass must stay readable over. The blur averages the real
/// wallpaper towards grey, so pure white and black are the worst cases.
const glassWorstBackdrops = <int>[0xFFFFFFFF, 0xFF000000, 0xFF808080];

/// The least opacity at which [fill] keeps every colour in [text] at
/// [minContrast] or better over all of [backdrops]. This is the readability
/// floor: the user's transparency setting can make glass more opaque, never
/// less than this. Returns 1 when even an opaque fill cannot reach it.
double glassFloor({
  required int fill,
  required List<int> text,
  double minContrast = 4.5,
  List<int> backdrops = glassWorstBackdrops,
}) {
  bool readable(double alpha) {
    for (final backdrop in backdrops) {
      final behind = composite(fill, backdrop, alpha);
      for (final colour in text) {
        if (contrastRatio(colour | 0xFF000000, behind) < minContrast) {
          return false;
        }
      }
    }
    return true;
  }

  if (!readable(1)) return 1;
  if (readable(0)) return 0;
  var lo = 0.0;
  var hi = 1.0;
  // 12 halvings resolve the alpha well below one 8-bit step.
  for (var i = 0; i < 12; i++) {
    final mid = (lo + hi) / 2;
    if (readable(mid)) {
      hi = mid;
    } else {
      lo = mid;
    }
  }
  return hi;
}

/// The opacity a glass layer uses: the user's own setting, raised to the
/// floor when it would leave text unreadable.
double glassOpacity({required double userOpacity, required double floor}) =>
    math.max(userOpacity.clamp(0.0, 1.0), floor.clamp(0.0, 1.0)).toDouble();
