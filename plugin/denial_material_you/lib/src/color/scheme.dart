/// The colour and glass readability maths, in pure Dart so it can be tested
/// without an engine.
///
/// Everything here operates on ARGB integers. `theme.dart` turns the result
/// into Flutter's `ColorScheme`, `ThemeData`, and Denial's `ShellColorScheme`.
library;

import 'dart:math' as math;

import 'package:material_color_utilities/material_color_utilities.dart';

/// How strongly the wallpaper colours the shell. The names are plain words for
/// people; the order is the order of the picker.
enum ColorStyle {
  /// Material's Tonal Spot: calm, the default.
  tonalSpot('tonalSpot', 'Soft'),
  vibrant('vibrant', 'Vibrant'),
  expressive('expressive', 'Expressive'),
  content('content', 'Content'),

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

/// Contrast strength for the generated Material 3 scheme.
enum ContrastMode {
  standard('standard', 'Standard', 0.0),
  medium('medium', 'Medium', 0.5),
  high('high', 'High', 1.0);

  const ContrastMode(this.key, this.label, this.level);

  /// Stable identity in the preferences file.
  final String key;

  /// Plain words for Settings.
  final String label;

  /// Contrast level passed to Material's scheme generator (`0.0` to `1.0`).
  final double level;

  static ContrastMode parse(Object? value) {
    for (final mode in values) {
      if (mode.key == value) return mode;
    }
    return standard;
  }
}

/// Visual elevation tier for luminous tinted liquid glass surfaces.
///
/// Each tier picks the right surface backing, primary tint weight (`~9–12%`),
/// default corner radius, and blurred-backdrop readability floor so the
/// wallpaper softly glows through while text stays crisp and readable.
enum GlassTier {
  /// Top bar and status bar strip: airy primary-tinted glass with bottom rim.
  bar(darkTint: 0.11, lightTint: 0.09, minContrast: 4.5, defaultRadius: 0),

  /// Floating flyouts, Hub sheet, Quick Settings, Calendar, popup launcher.
  panel(darkTint: 0.11, lightTint: 0.09, minContrast: 4.5, defaultRadius: 28),

  /// Anchored menus and snap-layout popups: slightly firmer over app windows.
  menu(darkTint: 0.10, lightTint: 0.08, minContrast: 4.5, defaultRadius: 20),

  /// Translucent `.bp` bar pill over chrome or desktop glass.
  pill(darkTint: 0.12, lightTint: 0.10, minContrast: 3.0, defaultRadius: 999),

  /// Full-screen overlays such as the full-screen launcher or overview backdrop.
  scrim(darkTint: 0.08, lightTint: 0.06, minContrast: 7.0, defaultRadius: 0);

  const GlassTier({
    required this.darkTint,
    required this.lightTint,
    required this.minContrast,
    required this.defaultRadius,
  });

  /// Fraction of the primary accent blended into the glass backing in dark mode.
  final double darkTint;

  /// Fraction of the primary accent blended into the glass backing in light mode.
  final double lightTint;

  /// Minimum WCAG contrast ratio required for text over blurred backdrops.
  final double minContrast;

  /// Canonical corner radius in logical pixels for this glass tier.
  final double defaultRadius;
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
      surfaceTint = s.surfaceTint,
      neutralTone6 = s.neutralPalette.get(6),
      neutralTone10 = s.neutralPalette.get(10),
      neutralTone14 = s.neutralPalette.get(14),
      neutralTone22 = s.neutralPalette.get(22),
      neutralTone80 = s.neutralPalette.get(80),
      neutralTone92 = s.neutralPalette.get(92),
      neutralTone96 = s.neutralPalette.get(96),
      neutralTone98 = s.neutralPalette.get(98),
      accent4 = s.primaryPalette.get(4),
      accent10 = s.primaryPalette.get(10),
      accent12 = s.primaryPalette.get(12),
      accent18 = s.primaryPalette.get(18),
      accent20 = s.primaryPalette.get(20),
      accent40 = s.primaryPalette.get(40),
      accent56 = s.primaryPalette.get(56),
      secondary20 = s.secondaryPalette.get(20),
      secondary30 = s.secondaryPalette.get(30),
      secondary80 = s.secondaryPalette.get(80),
      secondary90 = s.secondaryPalette.get(90),
      accent70 = s.primaryPalette.get(70),
      accent80 = s.primaryPalette.get(80),
      accent88 = s.primaryPalette.get(88),
      accent92 = s.primaryPalette.get(92),
      accent94 = s.primaryPalette.get(94),
      accent97 = s.primaryPalette.get(97),
      accentTint = _tint(s.primaryPalette);

  /// The lightest tone from 97 down to 94 that still shows its colour. Green
  /// does at 97, where red and blue are all but white.
  static int _tint(TonalPalette palette) {
    for (var tone = 97; tone > 94; tone--) {
      final color = palette.get(tone);
      if (Hct.fromInt(color).chroma >= 14) return color;
    }
    return palette.get(94);
  }

  /// Builds the scheme for a wallpaper seed. [contrast] runs from -1 to 1;
  /// 0 is Material's standard contrast.
  factory MaterialYouTones.from(
    int seedArgb, {
    ColorStyle style = ColorStyle.tonalSpot,
    bool dark = true,
    double contrast = 0,
  }) {
    final hct = Hct.fromInt(seedArgb | 0xFF000000);
    final clampedContrast = contrast.clamp(-1.0, 1.0).toDouble();
    final scheme = switch (style) {
      ColorStyle.tonalSpot => SchemeTonalSpot(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.vibrant => SchemeVibrant(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.expressive => SchemeExpressive(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.content => SchemeContent(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.fidelity => SchemeFidelity(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.neutral => SchemeNeutral(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.monochrome => SchemeMonochrome(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.rainbow => SchemeRainbow(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
      ),
      ColorStyle.fruitSalad => SchemeFruitSalad(
        sourceColorHct: hct,
        isDark: dark,
        contrastLevel: clampedContrast,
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

  // Neutral palette anchors used for Denial obsidian app surfaces & ANSI-16.
  final int neutralTone6, neutralTone10, neutralTone14, neutralTone22;
  final int neutralTone80, neutralTone92, neutralTone96, neutralTone98;

  /// Fixed tones of the primary (accent) palette. The system surfaces (Quick
  /// Settings, notifications, menus, window headers, launcher) are drawn from
  /// these, as on the reference desktop, rather than from the neutral
  /// surface roles.
  final int accent4, accent10, accent12, accent18, accent20, accent40;
  final int accent56, accent70, accent80, accent88, accent92, accent94;

  /// The launcher sheet's tint: the primary hue at its most colourful tone.
  final int secondary20, secondary30, secondary80, secondary90;
  final int accent97;

  /// Light controls that are off, with a hint of the wallpaper in any hue.
  final int accentTint;

  /// Denial obsidian app surface overrides (ROADMAP §4.1): deep warm obsidian
  /// (`neutralPalette.tone(6)` dark / `tone(98)` light) paired with M3 accents.
  ObsidianAppSurfaces obsidianAppSurfaces() => ObsidianAppSurfaces(
    dark: dark,
    background: dark ? neutralTone6 : neutralTone98,
    surface: dark ? neutralTone10 : neutralTone96,
    surfaceElevated: dark ? neutralTone14 : neutralTone92,
    onBackground: onSurface,
    onBackgroundMuted: onSurfaceVariant,
    accent: primary,
    selection: secondaryContainer,
    tertiary: tertiary,
    border: outlineVariant,
  );

  /// Harmonized 16-colour ANSI terminal palette locked to legible HCT tones
  /// (ROADMAP §4.1).
  Ansi16Palette ansi16(int seedArgb) => harmonizedAnsi16(
    seedArgb,
    dark: dark,
    neutralTone6: neutralTone6,
    neutralTone22: neutralTone22,
    neutralTone80: neutralTone80,
    neutralTone96: neutralTone96,
    onSurface: onSurface,
  );

  /// All 46 Material 3 dynamic colour roles as a deterministic key -> `#RRGGBB`
  /// map for golden-vector verification against Rust `dmy-color`.
  Map<String, String> toHexMap() => <String, String>{
    'primary': argbToHex(primary),
    'onPrimary': argbToHex(onPrimary),
    'primaryContainer': argbToHex(primaryContainer),
    'onPrimaryContainer': argbToHex(onPrimaryContainer),
    'primaryFixed': argbToHex(primaryFixed),
    'primaryFixedDim': argbToHex(primaryFixedDim),
    'onPrimaryFixed': argbToHex(onPrimaryFixed),
    'onPrimaryFixedVariant': argbToHex(onPrimaryFixedVariant),
    'secondary': argbToHex(secondary),
    'onSecondary': argbToHex(onSecondary),
    'secondaryContainer': argbToHex(secondaryContainer),
    'onSecondaryContainer': argbToHex(onSecondaryContainer),
    'secondaryFixed': argbToHex(secondaryFixed),
    'secondaryFixedDim': argbToHex(secondaryFixedDim),
    'onSecondaryFixed': argbToHex(onSecondaryFixed),
    'onSecondaryFixedVariant': argbToHex(onSecondaryFixedVariant),
    'tertiary': argbToHex(tertiary),
    'onTertiary': argbToHex(onTertiary),
    'tertiaryContainer': argbToHex(tertiaryContainer),
    'onTertiaryContainer': argbToHex(onTertiaryContainer),
    'tertiaryFixed': argbToHex(tertiaryFixed),
    'tertiaryFixedDim': argbToHex(tertiaryFixedDim),
    'onTertiaryFixed': argbToHex(onTertiaryFixed),
    'onTertiaryFixedVariant': argbToHex(onTertiaryFixedVariant),
    'error': argbToHex(error),
    'onError': argbToHex(onError),
    'errorContainer': argbToHex(errorContainer),
    'onErrorContainer': argbToHex(onErrorContainer),
    'surface': argbToHex(surface),
    'surfaceDim': argbToHex(surfaceDim),
    'surfaceBright': argbToHex(surfaceBright),
    'surfaceContainerLowest': argbToHex(surfaceContainerLowest),
    'surfaceContainerLow': argbToHex(surfaceContainerLow),
    'surfaceContainer': argbToHex(surfaceContainer),
    'surfaceContainerHigh': argbToHex(surfaceContainerHigh),
    'surfaceContainerHighest': argbToHex(surfaceContainerHighest),
    'onSurface': argbToHex(onSurface),
    'onSurfaceVariant': argbToHex(onSurfaceVariant),
    'outline': argbToHex(outline),
    'outlineVariant': argbToHex(outlineVariant),
    'shadow': argbToHex(shadow),
    'scrim': argbToHex(scrim),
    'inverseSurface': argbToHex(inverseSurface),
    'onInverseSurface': argbToHex(onInverseSurface),
    'inversePrimary': argbToHex(inversePrimary),
    'surfaceTint': argbToHex(surfaceTint),
  };
}

/// Formats an ARGB integer as uppercase `#RRGGBB`.
String argbToHex(int argb) =>
    '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Denial obsidian app surface overrides keeping third-party apps grounded in
/// deep warm obsidian (`neutralPalette.tone(6)` dark / `tone(98)` light) while
/// tinting accents, selections, and borders with the wallpaper's M3 scheme.
final class ObsidianAppSurfaces {
  const ObsidianAppSurfaces({
    required this.dark,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.onBackground,
    required this.onBackgroundMuted,
    required this.accent,
    required this.selection,
    required this.tertiary,
    required this.border,
  });

  final bool dark;
  final int background;
  final int surface;
  final int surfaceElevated;
  final int onBackground;
  final int onBackgroundMuted;
  final int accent;
  final int selection;
  final int tertiary;
  final int border;

  Map<String, String> toHexMap() => <String, String>{
    'background': argbToHex(background),
    'surface': argbToHex(surface),
    'surfaceElevated': argbToHex(surfaceElevated),
    'onBackground': argbToHex(onBackground),
    'onBackgroundMuted': argbToHex(onBackgroundMuted),
    'accent': argbToHex(accent),
    'selection': argbToHex(selection),
    'tertiary': argbToHex(tertiary),
    'border': argbToHex(border),
  };
}

/// Harmonized 16-colour ANSI terminal palette (ANSI indices 0..15).
final class Ansi16Palette {
  const Ansi16Palette({
    required this.black,
    required this.red,
    required this.green,
    required this.yellow,
    required this.blue,
    required this.magenta,
    required this.cyan,
    required this.white,
    required this.brightBlack,
    required this.brightRed,
    required this.brightGreen,
    required this.brightYellow,
    required this.brightBlue,
    required this.brightMagenta,
    required this.brightCyan,
    required this.brightWhite,
  });

  final int black, red, green, yellow, blue, magenta, cyan, white;
  final int brightBlack, brightRed, brightGreen, brightYellow;
  final int brightBlue, brightMagenta, brightCyan, brightWhite;

  /// Ordered list `[color0 .. color15]`.
  List<int> get colors => <int>[
    black,
    red,
    green,
    yellow,
    blue,
    magenta,
    cyan,
    white,
    brightBlack,
    brightRed,
    brightGreen,
    brightYellow,
    brightBlue,
    brightMagenta,
    brightCyan,
    brightWhite,
  ];

  List<String> toHexList() => [for (final c in colors) argbToHex(c)];
}

/// Computes a perceptual, seed-harmonized 16-colour ANSI terminal palette
/// following ROADMAP §4.1:
/// - Base HCT hues: Red (`25°`), Green (`142°`), Yellow (`88°`), Blue (`258°`),
///   Magenta (`318°`), Cyan (`206°`)
/// - Harmonized toward [seedArgb] via `Blend.harmonize`
/// - Locked HCT tones: `74` normal / `84` bright (dark mode);
///   `38` normal / `28` bright (light mode).
Ansi16Palette harmonizedAnsi16(
  int seedArgb, {
  required bool dark,
  int? neutralTone6,
  int? neutralTone22,
  int? neutralTone80,
  int? neutralTone96,
  int? onSurface,
}) {
  final seed = seedArgb | 0xFF000000;
  final seedHct = Hct.fromInt(seed);
  final normalTone = dark ? 74.0 : 38.0;
  final brightTone = dark ? 84.0 : 28.0;

  int toneHue(double baseHue, double chroma, double tone) {
    final base = Hct.from(baseHue, chroma, tone).toInt();
    final harmonized = Blend.harmonize(base, seed);
    final hct = Hct.fromInt(harmonized);
    return Hct.from(hct.hue, math.max(hct.chroma, chroma * 0.75), tone).toInt();
  }

  final n6 = neutralTone6 ?? Hct.from(seedHct.hue, 4, 6).toInt();
  final n22 = neutralTone22 ?? Hct.from(seedHct.hue, 6, 22).toInt();
  final n80 = neutralTone80 ?? Hct.from(seedHct.hue, 6, 80).toInt();
  final n96 = neutralTone96 ?? Hct.from(seedHct.hue, 4, 96).toInt();

  return Ansi16Palette(
    black: dark ? n6 : n22,
    red: toneHue(25.0, 52.0, normalTone),
    green: toneHue(142.0, 48.0, normalTone),
    yellow: toneHue(88.0, 48.0, normalTone),
    blue: toneHue(258.0, 52.0, normalTone),
    magenta: toneHue(318.0, 50.0, normalTone),
    cyan: toneHue(206.0, 46.0, normalTone),
    white: dark ? n80 : (onSurface ?? n22),
    brightBlack: dark
        ? Hct.from(seedHct.hue, 6, 46).toInt()
        : Hct.from(seedHct.hue, 6, 54).toInt(),
    brightRed: toneHue(25.0, 58.0, brightTone),
    brightGreen: toneHue(142.0, 54.0, brightTone),
    brightYellow: toneHue(88.0, 54.0, brightTone),
    brightBlue: toneHue(258.0, 58.0, brightTone),
    brightMagenta: toneHue(318.0, 56.0, brightTone),
    brightCyan: toneHue(206.0, 52.0, brightTone),
    brightWhite: dark ? (onSurface ?? n96) : n6,
  );
}

/// Pure-Dart bundle of the generated M3 tones and every precomputed tinted
/// glass fill and readability floor.
///
/// Build once per wallpaper-seed, style, contrast, or brightness change and
/// share across every surface in the shell.
final class MyColorScheme {
  MyColorScheme._({
    required this.seedArgb,
    required this.style,
    required this.contrast,
    required this.tones,
    required this.barFill,
    required this.barFloor,
    required this.panelFill,
    required this.panelFloor,
    required this.menuFill,
    required this.menuFloor,
    required this.pillFill,
    required this.pillFloor,
    required this.scrimFill,
    required this.scrimFloor,
  });

  factory MyColorScheme.fromSeed(
    int seedArgb, {
    ColorStyle style = ColorStyle.tonalSpot,
    bool dark = true,
    ContrastMode contrast = ContrastMode.standard,
  }) {
    final normalizedSeed = seedArgb | 0xFF000000;
    final tones = MaterialYouTones.from(
      normalizedSeed,
      style: style,
      dark: dark,
      contrast: contrast.level,
    );
    final primaryInk = <int>[tones.onSurface];
    final barFill = glassTintArgb(tones, tier: GlassTier.bar);
    final panelFill = glassTintArgb(tones, tier: GlassTier.panel);
    final menuFill = glassTintArgb(tones, tier: GlassTier.menu);
    final pillFill = glassTintArgb(tones, tier: GlassTier.pill);
    final scrimFill = glassTintArgb(tones, tier: GlassTier.scrim);
    return MyColorScheme._(
      seedArgb: normalizedSeed,
      style: style,
      contrast: contrast,
      tones: tones,
      barFill: barFill,
      barFloor: glassFloor(
        fill: barFill,
        text: primaryInk,
        minContrast: GlassTier.bar.minContrast,
        backdrops: glassBackdropsFor(GlassTier.bar, dark: dark),
      ),
      panelFill: panelFill,
      panelFloor: glassFloor(
        fill: panelFill,
        text: primaryInk,
        minContrast: GlassTier.panel.minContrast,
        backdrops: glassBackdropsFor(GlassTier.panel, dark: dark),
      ),
      menuFill: menuFill,
      menuFloor: glassFloor(
        fill: menuFill,
        text: primaryInk,
        minContrast: GlassTier.menu.minContrast,
        backdrops: glassBackdropsFor(GlassTier.menu, dark: dark),
      ),
      pillFill: pillFill,
      // A bar pill sits on bar glass, so contrast alone can let it vanish;
      // keep enough body that it still reads as its own surface.
      pillFloor: math.max(
        0.15,
        glassFloor(
          fill: pillFill,
          text: primaryInk,
          minContrast: GlassTier.pill.minContrast,
          backdrops: glassBackdropsFor(GlassTier.pill, dark: dark),
        ),
      ),
      scrimFill: scrimFill,
      scrimFloor: glassFloor(
        fill: scrimFill,
        text: primaryInk,
        minContrast: GlassTier.scrim.minContrast,
        backdrops: glassBackdropsFor(GlassTier.scrim, dark: dark),
      ),
    );
  }

  final int seedArgb;
  final ColorStyle style;
  final ContrastMode contrast;
  final MaterialYouTones tones;

  final int barFill;
  final double barFloor;
  final int panelFill;
  final double panelFloor;
  final int menuFill;
  final double menuFloor;
  final int pillFill;
  final double pillFloor;
  final int scrimFill;
  final double scrimFloor;

  bool get dark => tones.dark;

  /// Opaque ARGB tint backing for [tier].
  int fillFor(GlassTier tier) => switch (tier) {
    GlassTier.bar => barFill,
    GlassTier.panel => panelFill,
    GlassTier.menu => menuFill,
    GlassTier.pill => pillFill,
    GlassTier.scrim => scrimFill,
  };

  /// Minimum opacity for [tier] that preserves readability over blurred glass
  /// backdrops without smothering Impeller's live liquid glass shader.
  double floorFor(GlassTier tier) => switch (tier) {
    GlassTier.bar => barFloor,
    GlassTier.panel => panelFloor,
    GlassTier.menu => menuFloor,
    GlassTier.pill => pillFloor,
    GlassTier.scrim => scrimFloor,
  };

  /// Final glass opacity for [tier] given the user's transparency preference.
  double resolvedOpacity(GlassTier tier, double userOpacity) =>
      glassOpacity(userOpacity: userOpacity, floor: floorFor(tier));

  /// Maps M3 tones into every ARGB role Denial's `ShellColorScheme` uses,
  /// keeping surface hierarchy, luminous glass translucency, and contrast intact.
  ShellPaletteArgb shellRoles() {
    final t = tones;
    final dark = t.dark;
    return ShellPaletteArgb(
      dark: dark,
      background: t.surface,
      surfaceContainerLow: withAlpha(t.surfaceContainerLow, 0xEC),
      surfaceContainer: withAlpha(t.surfaceContainer, 0xEE),
      surfaceContainerHigh: withAlpha(t.surfaceContainerHigh, 0xF0),
      surfaceContainerHighest: withAlpha(t.surfaceContainerHighest, 0xF2),
      textPrimary: t.onSurface,
      panelText: t.onSurface,
      textSecondary: t.onSurfaceVariant,
      textTertiary: blendArgb(t.onSurfaceVariant, t.surfaceContainer, 0.24),
      panelBackground: withAlpha(panelFill, dark ? 0x9E : 0xBA),
      panelBackgroundBottom: withAlpha(
        blendArgb(t.surfaceContainerLowest, t.primary, dark ? 0.08 : 0.06),
        dark ? 0xA8 : 0xC2,
      ),
      panelHighlight: withAlpha(t.onSurface, dark ? 0x1F : 0x1A),
      tileOff: withAlpha(t.onSurface, dark ? 0x1A : 0x1C),
      tileIcon: withAlpha(t.onSurface, dark ? 0x22 : 0x24),
      chip: withAlpha(t.onSurface, dark ? 0x1A : 0x1C),
      overviewScrim: dark ? 0x8C050608 : 0x5C050608,
      hairline: withAlpha(t.onSurface, dark ? 0x28 : 0x24),
      hairlineSoft: withAlpha(t.outlineVariant, dark ? 0x4D : 0x5A),
      hairlineWindow: withAlpha(t.onSurface, dark ? 0x24 : 0x20),
      windowFrameSurface: t.surfaceContainerLow,
      shadow: dark ? 0x76000000 : 0x38000000,
      shadowSoft: dark ? 0x5C000000 : 0x24000000,
      sliderThumb: t.onPrimary,
      brightnessTrack: withAlpha(t.onSurface, dark ? 0x1A : 0x1C),
      volumeTrack: withAlpha(t.onSurface, dark ? 0x1A : 0x1C),
      wallpaperEffectTrack: withAlpha(t.onSurface, dark ? 0x1A : 0x1C),
      gestureArmed: t.primary,
      gesturePill: withAlpha(t.onSurface, dark ? 0xB8 : 0xDF),
      launchSurface: t.surfaceContainerLowest,
      fallbackAppIcon: t.primaryContainer,
      glyphInactive: withAlpha(t.onSurfaceVariant, 0x66),
    );
  }
}

/// Pure-Dart projection of Denial's `ShellColorScheme` ARGB roles.
final class ShellPaletteArgb {
  const ShellPaletteArgb({
    required this.dark,
    required this.background,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.textPrimary,
    required this.panelText,
    required this.textSecondary,
    required this.textTertiary,
    required this.panelBackground,
    required this.panelBackgroundBottom,
    required this.panelHighlight,
    required this.tileOff,
    required this.tileIcon,
    required this.chip,
    required this.overviewScrim,
    required this.hairline,
    required this.hairlineSoft,
    required this.hairlineWindow,
    required this.windowFrameSurface,
    required this.shadow,
    required this.shadowSoft,
    required this.sliderThumb,
    required this.brightnessTrack,
    required this.volumeTrack,
    required this.wallpaperEffectTrack,
    required this.gestureArmed,
    required this.gesturePill,
    required this.launchSurface,
    required this.fallbackAppIcon,
    required this.glyphInactive,
  });

  final bool dark;
  final int background;
  final int surfaceContainerLow;
  final int surfaceContainer;
  final int surfaceContainerHigh;
  final int surfaceContainerHighest;
  final int textPrimary;
  final int panelText;
  final int textSecondary;
  final int textTertiary;
  final int panelBackground;
  final int panelBackgroundBottom;
  final int panelHighlight;
  final int tileOff;
  final int tileIcon;
  final int chip;
  final int overviewScrim;
  final int hairline;
  final int hairlineSoft;
  final int hairlineWindow;
  final int windowFrameSurface;
  final int shadow;
  final int shadowSoft;
  final int sliderThumb;
  final int brightnessTrack;
  final int volumeTrack;
  final int wallpaperEffectTrack;
  final int gestureArmed;
  final int gesturePill;
  final int launchSurface;
  final int fallbackAppIcon;
  final int glyphInactive;
}

/// Replaces the alpha byte of an ARGB integer.
int withAlpha(int argb, int alpha) =>
    ((alpha.clamp(0, 255) & 0xFF) << 24) | (argb & 0x00FFFFFF);

/// Blends opaque ARGB colour [a] toward [b] by [t] (`0` = [a], `1` = [b]).
int blendArgb(int a, int b, double t) {
  final k = t.clamp(0.0, 1.0);
  int ch(int shift) {
    final ca = (a >> shift) & 0xFF;
    final cb = (b >> shift) & 0xFF;
    return (ca + (cb - ca) * k).round().clamp(0, 255);
  }

  return 0xFF000000 | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// Computes the opaque scheme-tinted glass backing colour for [tier].
///
/// Dark glass starts from a deep tonal obsidian (`surfaceContainerLowest` or
/// `surfaceContainerLow`) infused with `~10–12%` of the wallpaper's `primary`
/// hue so the surface looks like luminous crystal rather than muddy grey.
/// Light glass starts from luminous `surfaceBright` infused with `~9%` primary.
int glassTintArgb(MaterialYouTones tones, {GlassTier tier = GlassTier.panel}) {
  final base = tones.dark
      ? switch (tier) {
          GlassTier.bar => tones.surfaceContainerLowest,
          GlassTier.panel => tones.surfaceContainerLowest,
          GlassTier.menu => tones.surfaceContainerLow,
          GlassTier.pill => tones.surfaceContainerHigh,
          GlassTier.scrim => tones.surfaceContainerLowest,
        }
      : switch (tier) {
          GlassTier.bar => tones.surfaceBright,
          GlassTier.panel => tones.surfaceBright,
          GlassTier.menu => tones.surfaceContainerLow,
          GlassTier.pill => tones.surfaceBright,
          GlassTier.scrim => tones.surfaceDim,
        };
  final weight = tones.dark ? tier.darkTint : tier.lightTint;
  return blendArgb(base, tones.primary, weight);
}

/// Blurred-backdrop luminance band used to compute each [GlassTier]'s
/// readability floor.
///
/// Real liquid glass blurs and attenuates the wallpaper behind the surface
/// instead of letting raw `#FFFFFF` pixels sit directly beneath dark-mode text.
/// Using the attenuated band keeps glass genuinely translucent (`~0.44–0.64`)
/// while guaranteeing crisp WCAG contrast for every scheme and wallpaper.
List<int> glassBackdropsFor(GlassTier tier, {required bool dark}) {
  if (dark) {
    return switch (tier) {
      GlassTier.bar => const <int>[0xFF969696, 0xFF000000, 0xFF4B4B4B],
      GlassTier.panel => const <int>[0xFFA8A8A8, 0xFF000000, 0xFF545454],
      GlassTier.menu => const <int>[0xFFC8C8C8, 0xFF000000, 0xFF646464],
      GlassTier.pill => const <int>[0xFF8C8C8C, 0xFF000000, 0xFF464646],
      GlassTier.scrim => const <int>[0xFFCCCCCC, 0xFF000000, 0xFF666666],
    };
  }
  return switch (tier) {
    GlassTier.bar => const <int>[0xFFFFFFFF, 0xFF1A1A1A, 0xFF808080],
    GlassTier.panel => const <int>[0xFFFFFFFF, 0xFF000000, 0xFF808080],
    GlassTier.menu => const <int>[0xFFFFFFFF, 0xFF000000, 0xFF606060],
    GlassTier.pill => const <int>[0xFFFFFFFF, 0xFF2E2E2E, 0xFF808080],
    GlassTier.scrim => const <int>[0xFFFFFFFF, 0xFF000000, 0xFF808080],
  };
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

/// Extreme unattenuated backdrops (`#FFFFFF`, `#000000`, `#808080`), kept as
/// the default for [glassFloor] when callers want worst-case contrast maths.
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

/// The hue the reference desktop was measured in.
const double _referenceHue = 263;

/// [argb] no more colorful than the reference's blue of the same tone.
///
/// The palette gives every hue the same chroma, but light green and yellow
/// look up to three times as colorful as light blue at that number: a panel
/// that is a soft tint in blue comes out neon in green. Blue passes through as
/// it is, and rose softens a little.
int calmSurface(int argb) {
  final hct = Hct.fromInt(argb);
  final reference = _oklab(
    Hct.from(_referenceHue, hct.chroma, hct.tone).toInt(),
  );
  final (l, a, b) = _oklab(argb);
  final chroma = math.sqrt(a * a + b * b);
  final most = math.sqrt(
    reference.$2 * reference.$2 + reference.$3 * reference.$3,
  );
  if (chroma <= most * 1.05) return argb;
  final keep = most / chroma;
  return _fromOklab(l, a * keep, b * keep);
}

(double, double, double) _oklab(int argb) {
  double linear(int shift) {
    final c = (argb >> shift & 0xFF) / 255;
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  double root(double v) => math.pow(v, 1 / 3).toDouble();
  final (r, g, b) = (linear(16), linear(8), linear(0));
  final l = root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  final m = root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  final s = root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return (
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

int _fromOklab(double lightness, double a, double b) {
  double cube(double v) => v * v * v;
  final l = cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
  final m = cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
  final s = cube(lightness - 0.0894841775 * a - 1.2914855480 * b);
  int channel(double v) {
    final c = v <= 0.0031308
        ? 12.92 * v
        : 1.055 * math.pow(v, 1 / 2.4) - 0.055;
    return (c.clamp(0.0, 1.0) * 255).round();
  }

  return 0xFF000000 |
      channel(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s) << 16 |
      channel(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s) << 8 |
      channel(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s);
}
