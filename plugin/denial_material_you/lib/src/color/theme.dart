import 'dart:math' as math;

import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_design/m3e_design.dart' as m3e;

import '../preferences.dart';
import '../widgets/liquid_physics.dart' show LiquidTuning;
import 'scheme.dart';

export 'scheme.dart'
    show
        Ansi16Palette,
        ColorStyle,
        ContrastMode,
        GlassTier,
        MaterialYouTones,
        MyColorScheme,
        ObsidianAppSurfaces,
        ShellPaletteArgb,
        argbToHex,
        glassBackdropsFor,
        glassFloor,
        glassOpacity,
        glassTintArgb,
        harmonizedAnsi16;

/// Builds Flutter's Material 3 [ColorScheme] directly from [MaterialYouTones],
/// matching `ColorScheme.fromSeed` byte-for-byte across every dynamic variant.
ColorScheme colorSchemeFromTones(MaterialYouTones t) => ColorScheme(
  brightness: t.dark ? Brightness.dark : Brightness.light,
  primary: Color(t.primary),
  onPrimary: Color(t.onPrimary),
  primaryContainer: Color(t.primaryContainer),
  onPrimaryContainer: Color(t.onPrimaryContainer),
  primaryFixed: Color(t.primaryFixed),
  primaryFixedDim: Color(t.primaryFixedDim),
  onPrimaryFixed: Color(t.onPrimaryFixed),
  onPrimaryFixedVariant: Color(t.onPrimaryFixedVariant),
  secondary: Color(t.secondary),
  onSecondary: Color(t.onSecondary),
  secondaryContainer: Color(t.secondaryContainer),
  onSecondaryContainer: Color(t.onSecondaryContainer),
  secondaryFixed: Color(t.secondaryFixed),
  secondaryFixedDim: Color(t.secondaryFixedDim),
  onSecondaryFixed: Color(t.onSecondaryFixed),
  onSecondaryFixedVariant: Color(t.onSecondaryFixedVariant),
  tertiary: Color(t.tertiary),
  onTertiary: Color(t.onTertiary),
  tertiaryContainer: Color(t.tertiaryContainer),
  onTertiaryContainer: Color(t.onTertiaryContainer),
  tertiaryFixed: Color(t.tertiaryFixed),
  tertiaryFixedDim: Color(t.tertiaryFixedDim),
  onTertiaryFixed: Color(t.onTertiaryFixed),
  onTertiaryFixedVariant: Color(t.onTertiaryFixedVariant),
  error: Color(t.error),
  onError: Color(t.onError),
  errorContainer: Color(t.errorContainer),
  onErrorContainer: Color(t.onErrorContainer),
  surface: Color(t.surface),
  onSurface: Color(t.onSurface),
  surfaceDim: Color(t.surfaceDim),
  surfaceBright: Color(t.surfaceBright),
  surfaceContainerLowest: Color(t.surfaceContainerLowest),
  surfaceContainerLow: Color(t.surfaceContainerLow),
  surfaceContainer: Color(t.surfaceContainer),
  surfaceContainerHigh: Color(t.surfaceContainerHigh),
  surfaceContainerHighest: Color(t.surfaceContainerHighest),
  onSurfaceVariant: Color(t.onSurfaceVariant),
  outline: Color(t.outline),
  outlineVariant: Color(t.outlineVariant),
  shadow: Color(t.shadow),
  scrim: Color(t.scrim),
  inverseSurface: Color(t.inverseSurface),
  onInverseSurface: Color(t.onInverseSurface),
  inversePrimary: Color(t.inversePrimary),
  surfaceTint: Color(t.surfaceTint),
);

/// Maps [MaterialYouTones] onto Denial's full [ShellColorScheme], preserving
/// [base]'s semantic telemetry hues while re-theming all surfaces, text, and
/// hairlines from the wallpaper's Material 3 palette.
ShellColorScheme shellColorSchemeFromTones(
  MaterialYouTones t,
  ShellColorScheme base,
) {
  final panelFill = glassTintArgb(t, tier: GlassTier.panel);
  final dark = t.dark;
  return ShellColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    background: Color(t.surface),
    surfaceContainerLow: Color(withAlpha(t.surfaceContainerLow, 0xEC)),
    surfaceContainer: Color(withAlpha(t.surfaceContainer, 0xEE)),
    surfaceContainerHigh: Color(withAlpha(t.surfaceContainerHigh, 0xF0)),
    surfaceContainerHighest: Color(withAlpha(t.surfaceContainerHighest, 0xF2)),
    textPrimary: Color(t.onSurface),
    panelText: Color(t.onSurface),
    textSecondary: Color(t.onSurfaceVariant),
    textTertiary: Color(
      blendArgb(t.onSurfaceVariant, t.surfaceContainer, 0.24),
    ),
    panelBackground: Color(withAlpha(panelFill, dark ? 0x9E : 0xBA)),
    panelBackgroundBottom: Color(
      withAlpha(
        blendArgb(t.surfaceContainerLowest, t.primary, dark ? 0.08 : 0.06),
        dark ? 0xA8 : 0xC2,
      ),
    ),
    panelHighlight: Color(withAlpha(t.onSurface, dark ? 0x1F : 0x1A)),
    tileOff: Color(withAlpha(t.onSurface, dark ? 0x1A : 0x1C)),
    tileIcon: Color(withAlpha(t.onSurface, dark ? 0x22 : 0x24)),
    chip: Color(withAlpha(t.onSurface, dark ? 0x1A : 0x1C)),
    overviewScrim: Color(dark ? 0x8C050608 : 0x5C050608),
    hairline: Color(withAlpha(t.onSurface, dark ? 0x28 : 0x24)),
    hairlineSoft: Color(withAlpha(t.outlineVariant, dark ? 0x4D : 0x5A)),
    hairlineWindow: Color(withAlpha(t.onSurface, dark ? 0x24 : 0x20)),
    windowFrameSurface: Color(t.surfaceContainerLow),
    shadow: Color(dark ? 0x76000000 : 0x38000000),
    shadowSoft: Color(dark ? 0x5C000000 : 0x24000000),
    sliderThumb: Color(t.onPrimary),
    brightnessTrack: Color(withAlpha(t.onSurface, dark ? 0x1A : 0x1C)),
    volumeTrack: Color(withAlpha(t.onSurface, dark ? 0x1A : 0x1C)),
    wallpaperEffectTrack: Color(withAlpha(t.onSurface, dark ? 0x1A : 0x1C)),
    gestureArmed: Color(t.primary),
    gesturePill: Color(withAlpha(t.onSurface, dark ? 0xB8 : 0xDF)),
    launchSurface: Color(t.surfaceContainerLowest),
    fallbackAppIcon: Color(t.primaryContainer),
    performanceGood: base.performanceGood,
    performanceWarning: base.performanceWarning,
    performanceBad: base.performanceBad,
    glyphInactive: Color(withAlpha(t.onSurfaceVariant, 0x66)),
  );
}

/// Convenience overload accepting a precomputed [MyColorScheme].
ShellColorScheme buildShellColorScheme(
  MyColorScheme myScheme,
  ShellColorScheme base,
) => shellColorSchemeFromTones(myScheme.tones, base);

/// Google Sans Flex, bundled with this plugin (SIL OFL 1.1).
const _font = 'GoogleSansFlex';
const _fontPackage = 'denial_material_you';

/// Touch-vs-pointer density metrics aligned to the 4 px / 8 px grid.
@immutable
final class MaterialYouDensity {
  const MaterialYouDensity({required this.touch});

  static const pointer = MaterialYouDensity(touch: false);
  static const coarse = MaterialYouDensity(touch: true);

  final bool touch;

  /// Top bar and server-side window caption height (`36` pointer / `44` touch).
  double get barHeight => touch ? 44 : 36;
  double get captionHeight => touch ? 44 : 36;
  double get barPillHeight => barHeight - 8;
  double get barIconSize => touch ? 22 : 18;

  /// Minimum interactive hit-target floor (`40` pointer / `48` touch).
  double get minTapTarget => touch ? 48 : 40;
  double get menuItemHeight => touch ? 44 : 38;
  double get qsTileHeight => touch ? 64 : 56;
  double get qsHeroRowHeight => touch ? 76 : 72;
  double get qsSliderWidth => touch ? 68 : 64;
  double get sliderHeight => touch ? 52 : 44;

  /// Canonical shell radii (`32` floating sheets, `24` hero cards, `20` tiles).
  double get panelRadius => 32;
  double get heroTileRadius => 24;
  double get tileRadius => 20;
  double get menuRadius => 20;

  @override
  bool operator ==(Object other) =>
      other is MaterialYouDensity && other.touch == touch;

  @override
  int get hashCode => touch.hashCode;
}

/// High-craft M3E + Tinted Liquid Glass design tokens installed on [ThemeData]
/// and [MaterialYouLook] so bars, Quick Settings, Hub, and Launcher share one
/// cohesive material language with zero duplicated colour literals.
@immutable
final class MaterialYouTokens extends ThemeExtension<MaterialYouTokens> {
  const MaterialYouTokens({
    required this.glassCardFill,
    required this.glassTileFill,
    required this.glassTileHoverFill,
    required this.glassTileActiveFill,
    required this.glassPillFill,
    required this.glassPillHoverFill,
    required this.glassRimHighlight,
    required this.glassRimBounce,
    required this.glassRimHairline,
    required this.glassInnerTopSheen,
    required this.glassInnerBottomBevel,
    this.panelRadius = 32,
    this.heroTileRadius = 24,
    this.tileRadius = 20,
    this.menuRadius = 20,
    this.searchRadius = 28,
    this.chipRadius = 16,
  });

  factory MaterialYouTokens.fromScheme(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return MaterialYouTokens(
      glassCardFill: scheme.onSurface.withValues(alpha: dark ? 0.08 : 0.07),
      glassTileFill: scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.10),
      glassTileHoverFill: scheme.onSurface.withValues(
        alpha: dark ? 0.14 : 0.14,
      ),
      glassTileActiveFill: scheme.onSurface.withValues(
        alpha: dark ? 0.18 : 0.18,
      ),
      glassPillFill: dark
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.48)
          : scheme.surfaceBright.withValues(alpha: 0.56),
      glassPillHoverFill: dark
          ? scheme.surfaceContainerHighest.withValues(alpha: 0.76)
          : scheme.surfaceBright.withValues(alpha: 0.80),
      glassRimHighlight: Colors.white.withValues(alpha: dark ? 0.44 : 0.78),
      glassRimBounce: Colors.white.withValues(alpha: dark ? 0.18 : 0.38),
      glassRimHairline: scheme.onSurface.withValues(alpha: dark ? 0.14 : 0.12),
      glassInnerTopSheen: Colors.white.withValues(alpha: dark ? 0.24 : 0.56),
      glassInnerBottomBevel: Colors.black.withValues(alpha: dark ? 0.20 : 0.08),
    );
  }

  /// Subtle card/row resting tint over a [GlassBox] (`onSurface @ 8%`).
  final Color glassCardFill;

  /// Interactive tile or slider track resting tint over glass (`onSurface @ 10%`).
  final Color glassTileFill;

  /// Hovered tile/card tint over glass (`onSurface @ 14%`).
  final Color glassTileHoverFill;

  /// Pressed/expanded tile tint over glass (`onSurface @ 18%`).
  final Color glassTileActiveFill;

  /// Resting `.bp` bar pill fill over top-bar glass.
  final Color glassPillFill;

  /// Hovered `.bp` bar pill fill over top-bar glass.
  final Color glassPillHoverFill;

  /// Peak top-left specular rim catchlight on floating liquid glass.
  final Color glassRimHighlight;

  /// Secondary bottom-right specular rim bounce on floating liquid glass.
  final Color glassRimBounce;

  /// Quiet hairline border around inner cards and controls on glass.
  final Color glassRimHairline;

  /// Delicate top-edge inner sheen (`inset 0 1px 1px`).
  final Color glassInnerTopSheen;

  /// Delicate bottom-edge inner shadow bevel (`inset 0 -1px 2px`).
  final Color glassInnerBottomBevel;

  final double panelRadius;
  final double heroTileRadius;
  final double tileRadius;
  final double menuRadius;
  final double searchRadius;
  final double chipRadius;

  static MaterialYouTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<MaterialYouTokens>();
    if (ext != null) return ext;
    return MaterialYouTokens.fromScheme(Theme.of(context).colorScheme);
  }

  @override
  MaterialYouTokens copyWith({
    Color? glassCardFill,
    Color? glassTileFill,
    Color? glassTileHoverFill,
    Color? glassTileActiveFill,
    Color? glassPillFill,
    Color? glassPillHoverFill,
    Color? glassRimHighlight,
    Color? glassRimBounce,
    Color? glassRimHairline,
    Color? glassInnerTopSheen,
    Color? glassInnerBottomBevel,
    double? panelRadius,
    double? heroTileRadius,
    double? tileRadius,
    double? menuRadius,
    double? searchRadius,
    double? chipRadius,
  }) => MaterialYouTokens(
    glassCardFill: glassCardFill ?? this.glassCardFill,
    glassTileFill: glassTileFill ?? this.glassTileFill,
    glassTileHoverFill: glassTileHoverFill ?? this.glassTileHoverFill,
    glassTileActiveFill: glassTileActiveFill ?? this.glassTileActiveFill,
    glassPillFill: glassPillFill ?? this.glassPillFill,
    glassPillHoverFill: glassPillHoverFill ?? this.glassPillHoverFill,
    glassRimHighlight: glassRimHighlight ?? this.glassRimHighlight,
    glassRimBounce: glassRimBounce ?? this.glassRimBounce,
    glassRimHairline: glassRimHairline ?? this.glassRimHairline,
    glassInnerTopSheen: glassInnerTopSheen ?? this.glassInnerTopSheen,
    glassInnerBottomBevel: glassInnerBottomBevel ?? this.glassInnerBottomBevel,
    panelRadius: panelRadius ?? this.panelRadius,
    heroTileRadius: heroTileRadius ?? this.heroTileRadius,
    tileRadius: tileRadius ?? this.tileRadius,
    menuRadius: menuRadius ?? this.menuRadius,
    searchRadius: searchRadius ?? this.searchRadius,
    chipRadius: chipRadius ?? this.chipRadius,
  );

  @override
  MaterialYouTokens lerp(ThemeExtension<MaterialYouTokens>? other, double t) {
    if (other is! MaterialYouTokens) return this;
    return MaterialYouTokens(
      glassCardFill: Color.lerp(glassCardFill, other.glassCardFill, t)!,
      glassTileFill: Color.lerp(glassTileFill, other.glassTileFill, t)!,
      glassTileHoverFill: Color.lerp(
        glassTileHoverFill,
        other.glassTileHoverFill,
        t,
      )!,
      glassTileActiveFill: Color.lerp(
        glassTileActiveFill,
        other.glassTileActiveFill,
        t,
      )!,
      glassPillFill: Color.lerp(glassPillFill, other.glassPillFill, t)!,
      glassPillHoverFill: Color.lerp(
        glassPillHoverFill,
        other.glassPillHoverFill,
        t,
      )!,
      glassRimHighlight: Color.lerp(
        glassRimHighlight,
        other.glassRimHighlight,
        t,
      )!,
      glassRimBounce: Color.lerp(glassRimBounce, other.glassRimBounce, t)!,
      glassRimHairline: Color.lerp(
        glassRimHairline,
        other.glassRimHairline,
        t,
      )!,
      glassInnerTopSheen: Color.lerp(
        glassInnerTopSheen,
        other.glassInnerTopSheen,
        t,
      )!,
      glassInnerBottomBevel: Color.lerp(
        glassInnerBottomBevel,
        other.glassInnerBottomBevel,
        t,
      )!,
      panelRadius: panelRadius + (other.panelRadius - panelRadius) * t,
      heroTileRadius:
          heroTileRadius + (other.heroTileRadius - heroTileRadius) * t,
      tileRadius: tileRadius + (other.tileRadius - tileRadius) * t,
      menuRadius: menuRadius + (other.menuRadius - menuRadius) * t,
      searchRadius: searchRadius + (other.searchRadius - searchRadius) * t,
      chipRadius: chipRadius + (other.chipRadius - chipRadius) * t,
    );
  }
}

/// Applies tabular numerals to clocks, timers, battery percentages, and counts
/// so ticking digits never jitter horizontally.
TextStyle tabularFigures(TextStyle style) =>
    style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

/// Google Sans Flex type scale with real variable-font axes (`wght`, `wdth`,
/// `opsz`). Never references unsupported font axes.
TextTheme materialYouTextTheme(ColorScheme scheme) {
  TextStyle rf({
    required double size,
    required double height,
    required double weight,
    double width = 100,
    double? opsz,
    double letterSpacing = 0,
    Color? color,
    bool tabular = false,
  }) => TextStyle(
    fontFamily: _font,
    package: _fontPackage,
    fontFamilyFallback: ShellText.fallbackFontFamilies,
    fontSize: size,
    height: height,
    letterSpacing: letterSpacing,
    color: color ?? scheme.onSurface,
    decoration: TextDecoration.none,
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    fontVariations: [
      FontVariation('wght', weight),
      if (width != 100) FontVariation('wdth', width),
      FontVariation('opsz', opsz ?? size.clamp(8, 144)),
    ],
  );

  return TextTheme(
    displayLarge: rf(
      size: 56,
      height: 1.04,
      weight: 320,
      width: 72,
      opsz: 72,
      letterSpacing: -1.0,
      tabular: true,
    ),
    displayMedium: rf(
      size: 44,
      height: 1.08,
      weight: 650,
      width: 112,
      opsz: 56,
      letterSpacing: -0.5,
    ),
    displaySmall: rf(
      size: 34,
      height: 1.12,
      weight: 500,
      width: 105,
      opsz: 44,
      letterSpacing: -0.3,
    ),
    headlineLarge: rf(
      size: 30,
      height: 1.12,
      weight: 760,
      width: 120,
      opsz: 44,
      letterSpacing: -0.5,
    ),
    headlineMedium: rf(
      size: 26,
      height: 1.18,
      weight: 680,
      width: 112,
      opsz: 32,
      letterSpacing: -0.3,
    ),
    headlineSmall: rf(
      size: 22,
      height: 1.24,
      weight: 640,
      width: 106,
      opsz: 28,
      letterSpacing: -0.2,
    ),
    titleLarge: rf(size: 20, height: 1.28, weight: 650, width: 108, opsz: 24),
    titleMedium: rf(
      size: 16,
      height: 1.35,
      weight: 620,
      width: 102,
      opsz: 18,
      letterSpacing: 0.1,
    ),
    titleSmall: rf(
      size: 14,
      height: 1.38,
      weight: 620,
      opsz: 16,
      letterSpacing: 0.1,
    ),
    bodyLarge: rf(size: 15, height: 1.48, weight: 420, opsz: 15),
    bodyMedium: rf(size: 14, height: 1.45, weight: 420, opsz: 14),
    bodySmall: rf(
      size: 12.5,
      height: 1.4,
      weight: 420,
      opsz: 13,
      color: scheme.onSurfaceVariant,
    ),
    labelLarge: rf(
      size: 13.5,
      height: 1.25,
      weight: 580,
      opsz: 14,
      letterSpacing: 0.1,
    ),
    labelMedium: rf(
      size: 12,
      height: 1.25,
      weight: 580,
      opsz: 12,
      letterSpacing: 0.2,
    ),
    labelSmall: rf(
      size: 11,
      height: 1.2,
      weight: 620,
      opsz: 11,
      letterSpacing: 0.35,
      color: scheme.onSurfaceVariant,
      tabular: true,
    ),
  );
}

m3e.SpringDescription _m3eSpring(double k, double zeta) =>
    m3e.SpringDescription(
      mass: 1,
      stiffness: k,
      damping: 2 * zeta * math.sqrt(k),
    );

/// Builds the [m3e.M3ETheme] extension combining `m3e_design`'s expressive
/// shapes, spacing, and color tokens with our Roboto Flex typography and
/// Denial's Liquid Motion spring parameters.
m3e.M3ETheme materialYouM3ETheme(
  ColorScheme scheme,
  TextTheme textTheme,
) => m3e.M3ETheme(
  colors: m3e.M3EColors.from(scheme),
  typography: m3e.M3ETypography.defaultFor(
    scheme.brightness,
    baseOverride: textTheme,
  ),
  shapes: m3e.M3EShapes.expressive(),
  spacing: const m3e.M3ESpacing.regular(),
  motion: m3e.M3EMotion(
    spatialFast: _m3eSpring(LiquidTuning.slideInK, LiquidTuning.slideInZeta),
    spatialMedium: _m3eSpring(LiquidTuning.levelK, LiquidTuning.levelZeta),
    spatialGentle: _m3eSpring(LiquidTuning.growInK, LiquidTuning.growInZeta),
    effectsFast: _m3eSpring(LiquidTuning.growOutK, LiquidTuning.growOutZeta),
    effectsMedium: _m3eSpring(LiquidTuning.muteK, LiquidTuning.muteZeta),
    fast: const Duration(milliseconds: 150),
    medium: const Duration(milliseconds: 250),
    slow: const Duration(milliseconds: 400),
  ),
);

/// Complete Material 3 + Material 3 Expressive [ThemeData] re-skinning
/// Flutter's real components over Denial glass: state layers only (no ink
/// ripples), round hover layers, Roboto Flex typography, wavy M3 progress and
/// sliders, installed [M3ETheme] & [MaterialYouTokens] extensions, and
/// touch-adaptive sizing.
ThemeData materialYouThemeData(ColorScheme scheme, {bool touch = false}) {
  final density = touch
      ? MaterialYouDensity.coarse
      : MaterialYouDensity.pointer;
  final tokens = MaterialYouTokens.fromScheme(scheme);
  final textTheme = materialYouTextTheme(scheme);
  final dark = scheme.brightness == Brightness.dark;
  final hairline = tokens.glassRimHairline;

  WidgetStateProperty<Color?> stateOverlay(Color foreground) =>
      WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return foreground.withValues(alpha: 0.14);
        }
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)) {
          return foreground.withValues(alpha: 0.09);
        }
        return null;
      });

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: textTheme,
    fontFamily: _font,
    package: _fontPackage,
    fontFamilyFallback: ShellText.fallbackFontFamilies,
    // State layers only: Denial's motion is liquid, never an ink ripple.
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: scheme.onSurface.withValues(alpha: 0.08),
    focusColor: scheme.onSurface.withValues(alpha: 0.10),
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: touch
        ? MaterialTapTargetSize.padded
        : MaterialTapTargetSize.shrinkWrap,
    extensions: [tokens],
  );

  final themed = base.copyWith(
    dividerTheme: DividerThemeData(
      color: scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.10),
      thickness: 1,
      space: 1,
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 520),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: touch ? 68 : 60,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.secondaryContainer,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected
              ? scheme.onSecondaryContainer
              : scheme.onSurfaceVariant,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return textTheme.labelMedium?.copyWith(
          color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          fontVariations: [FontVariation('wght', selected ? 650 : 520)],
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      elevation: 0,
      indicatorColor: scheme.secondaryContainer,
      indicatorShape: const StadiumBorder(),
      selectedIconTheme: IconThemeData(
        size: 22,
        color: scheme.onSecondaryContainer,
      ),
      unselectedIconTheme: IconThemeData(
        size: 22,
        color: scheme.onSurfaceVariant,
      ),
      selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onSurface,
      ),
      unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      backgroundColor: WidgetStatePropertyAll(tokens.glassTileFill),
      overlayColor: stateOverlay(scheme.onSurface),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: scheme.primary, width: 1.5);
        }
        return BorderSide(
          color: scheme.onSurface.withValues(alpha: dark ? 0.16 : 0.14),
          width: 0.9,
        );
      }),
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      constraints: BoxConstraints(minHeight: touch ? 54 : 48),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16),
      ),
      textStyle: WidgetStatePropertyAll(textTheme.bodyLarge),
      hintStyle: WidgetStatePropertyAll(
        textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        minimumSize: WidgetStatePropertyAll(Size(0, touch ? 44 : 36)),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        side: WidgetStatePropertyAll(
          BorderSide(color: scheme.outlineVariant, width: 1),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.secondaryContainer
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onSecondaryContainer
              : scheme.onSurface,
        ),
        overlayColor: stateOverlay(scheme.onSurface),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        elevation: const WidgetStatePropertyAll(0),
        minimumSize: WidgetStatePropertyAll(Size(40, touch ? 44 : 36)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        minimumSize: WidgetStatePropertyAll(Size(40, touch ? 44 : 36)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        side: WidgetStatePropertyAll(BorderSide(color: hairline, width: 1)),
        foregroundColor: WidgetStatePropertyAll(scheme.onSurface),
        overlayColor: stateOverlay(scheme.onSurface),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        minimumSize: WidgetStatePropertyAll(Size(40, touch ? 44 : 34)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        foregroundColor: WidgetStatePropertyAll(scheme.primary),
        overlayColor: stateOverlay(scheme.primary),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    // Round state layer on hover/press (never a squircle).
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        shape: const WidgetStatePropertyAll(CircleBorder()),
        minimumSize: WidgetStatePropertyAll(Size.square(density.minTapTarget)),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return scheme.onSurface.withValues(alpha: 0.38);
          }
          if (states.contains(WidgetState.selected)) {
            return scheme.onSecondaryContainer;
          }
          return scheme.onSurfaceVariant;
        }),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return scheme.secondaryContainer;
          }
          return Colors.transparent;
        }),
        overlayColor: stateOverlay(scheme.onSurface),
      ),
    ),
    sliderTheme: SliderThemeData(
      // The modern M3 look: tall track with a gap and a bar handle.
      // ignore: deprecated_member_use
      year2023: false,
      trackHeight: 16,
      activeTrackColor: scheme.primary,
      inactiveTrackColor: scheme.secondaryContainer,
      thumbColor: scheme.primary,
      overlayColor: scheme.primary.withValues(alpha: 0.12),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      // ignore: deprecated_member_use
      year2023: false,
      color: scheme.primary,
      linearTrackColor: scheme.onSurface.withValues(alpha: dark ? 0.20 : 0.18),
      circularTrackColor: scheme.secondaryContainer,
      stopIndicatorColor: scheme.primary,
      linearMinHeight: 6,
      borderRadius: BorderRadius.circular(3),
    ),
    switchTheme: SwitchThemeData(
      splashRadius: 0,
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return scheme.onPrimary;
        if (states.contains(WidgetState.disabled)) {
          return scheme.onSurface.withValues(alpha: 0.38);
        }
        return scheme.outline;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return scheme.primary;
        return tokens.glassTileFill;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return Colors.transparent;
        return scheme.outline;
      }),
      overlayColor: stateOverlay(scheme.primary),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: tokens.glassCardFill,
      selectedColor: scheme.secondaryContainer,
      disabledColor: scheme.surfaceContainerHigh,
      elevation: 0,
      pressElevation: 0,
      side: WidgetStateBorderSide.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return BorderSide.none;
        }
        return BorderSide(color: hairline, width: 0.85);
      }),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.chipRadius),
      ),
      labelStyle: textTheme.labelLarge,
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(
        color: scheme.onSecondaryContainer,
      ),
      iconTheme: IconThemeData(size: 16, color: scheme.onSurfaceVariant),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: scheme.primary,
      textColor: scheme.onPrimary,
      smallSize: 7,
      largeSize: 18,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      textStyle: textTheme.labelSmall?.copyWith(
        color: scheme.onPrimary,
        fontVariations: const [FontVariation('wght', 700)],
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        elevation: const WidgetStatePropertyAll(12),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: dark ? 0.52 : 0.18),
        ),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        backgroundColor: WidgetStatePropertyAll(
          Color(
            blendArgb(
              dark
                  ? scheme.surfaceContainerLow.toARGB32()
                  : scheme.surfaceBright.toARGB32(),
              scheme.primary.toARGB32(),
              dark ? 0.10 : 0.07,
            ),
          ).withValues(alpha: dark ? 0.90 : 0.94),
        ),
        side: WidgetStatePropertyAll(
          BorderSide(
            color: Colors.white.withValues(alpha: dark ? 0.22 : 0.55),
            width: 0.9,
          ),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.menuRadius),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        splashFactory: NoSplash.splashFactory,
        minimumSize: WidgetStatePropertyAll(Size(192, density.menuItemHeight)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12),
        ),
        // M3 Expressive menus: an item morphs from a soft rectangle into a
        // pill under the pointer or keyboard focus, filled in secondary.
        shape: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.pressed)
              ? const StadiumBorder()
              : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? Colors.transparent
              : states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused) ||
                    states.contains(WidgetState.pressed)
              ? scheme.secondaryContainer
              : Colors.transparent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.pressed)
              ? scheme.onSecondaryContainer
              : scheme.onSurface,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.hovered) ||
                  states.contains(WidgetState.focused) ||
                  states.contains(WidgetState.pressed)
              ? scheme.onSecondaryContainer
              : scheme.onSurfaceVariant,
        ),
        overlayColor: stateOverlay(scheme.onSecondaryContainer),
        textStyle: WidgetStatePropertyAll(textTheme.bodyMedium),
      ),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      color: tokens.glassCardFill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.tileRadius),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      selectedTileColor: scheme.secondaryContainer,
      selectedColor: scheme.onSecondaryContainer,
      iconColor: scheme.onSurfaceVariant,
      textColor: scheme.onSurface,
      titleTextStyle: textTheme.bodyMedium?.copyWith(
        fontVariations: const [FontVariation('wght', 560)],
      ),
      subtitleTextStyle: textTheme.bodySmall,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      minVerticalPadding: touch ? 8 : 4,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      headerForegroundColor: scheme.onSurface,
      weekdayStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
      dayStyle: tabularFigures(textTheme.bodyMedium!),
      dayForegroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return scheme.onPrimary;
        if (states.contains(WidgetState.disabled)) {
          return scheme.onSurface.withValues(alpha: 0.38);
        }
        return scheme.onSurface;
      }),
      dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return scheme.primary;
        return Colors.transparent;
      }),
      todayForegroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.onPrimary
            : scheme.primary,
      ),
      todayBackgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : Colors.transparent,
      ),
      todayBorder: BorderSide(color: scheme.primary, width: 1.5),
      dayOverlayColor: stateOverlay(scheme.onSurface),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      actionTextColor: scheme.inversePrimary,
      shape: const StadiumBorder(),
    ),
  );

  // Install the M3ETheme extension so every m3e_collection widget reads our
  // dynamic wallpaper scheme, Roboto Flex type scale, and liquid springs.
  return m3e.withM3ETheme(
    themed,
    override: materialYouM3ETheme(scheme, textTheme),
  );
}

/// Everything the plugin's surfaces need to colour and size themselves.
@immutable
final class MaterialYouLook {
  const MaterialYouLook({
    required this.myScheme,
    required this.scheme,
    required this.theme,
    required this.glassFloor,
    required this.tokens,
    this.density = MaterialYouDensity.pointer,
  });

  final MyColorScheme myScheme;
  final ColorScheme scheme;
  final ThemeData theme;
  final MaterialYouDensity density;
  final MaterialYouTokens tokens;

  /// The least opacity panel glass may have and keep text readable.
  final double glassFloor;

  /// Scheme-tinted opaque backing colour for [tier].
  Color glassFillFor(GlassTier tier) => Color(myScheme.fillFor(tier));

  /// Minimum opacity for [tier] that preserves readability over blurred glass.
  double glassFloorFor(GlassTier tier) => myScheme.floorFor(tier);

  /// Final opacity for [tier] given Denial's panel opacity setting.
  double glassOpacityFor(GlassTier tier, double userOpacity) =>
      myScheme.resolvedOpacity(tier, userOpacity);

  /// Solid system surface colours (panels, tiles, menus, headers, shelf).
  SystemRoles get sys => SystemRoles.from(myScheme.tones);
}

/// Solid system surfaces taken from fixed accent tones, measured from the
/// reference desktop: in dark mode the panel sits at tone 20, controls that
/// are off at tone 12 (darker than the panel), controls that are on at tone
/// 70, menus at 18 and window headers at 12. The shelf is a near-black
/// neutral. No glass, no gradients.
@immutable
final class SystemRoles {
  const SystemRoles({
    required this.dark,
    required this.panel,
    required this.onPanel,
    required this.onPanelVariant,
    required this.control,
    required this.controlOn,
    required this.onControlOn,
    required this.menu,
    required this.header,
    required this.headerInactive,
    required this.window,
    required this.launcher,
    required this.launcherField,
    required this.launcherThumb,
    required this.onLauncher,
    required this.shelf,
    required this.shelfButton,
    required this.onShelf,
  });

  /// The roles for [t], worked out once.
  factory SystemRoles.from(MaterialYouTones t) =>
      _known[t] ??= SystemRoles._from(t);

  static final _known = Expando<SystemRoles>();

  factory SystemRoles._from(MaterialYouTones t) {
    final dark = t.dark;
    Color surface(int argb) => Color(calmSurface(argb));
    return SystemRoles(
      dark: dark,
      panel: surface(dark ? t.accent20 : t.accent88),
      onPanel: Color(dark ? 0xFFFFFFFF : t.accent10),
      onPanelVariant: Color(dark ? t.accent80 : t.accent40),
      control: surface(dark ? t.accent12 : t.accentTint),
      controlOn: Color(dark ? t.accent70 : t.accent40),
      onControlOn: Color(dark ? t.accent10 : 0xFFFFFFFF),
      menu: surface(dark ? t.accent18 : t.accent94),
      header: surface(dark ? t.accent12 : t.accent92),
      headerInactive: surface(dark ? t.accent4 : t.accent97),
      window: surface(dark ? t.accent10 : t.accent97),
      launcher: surface(dark ? t.secondary30 : t.secondary80),
      launcherField: surface(dark ? t.secondary20 : t.secondary90),
      launcherThumb: Color(dark ? t.accent80 : t.accent40),
      onLauncher: Color(dark ? 0xFFFFFFFF : t.accent10),
      shelf: Color(dark ? t.neutralTone6 : t.neutralTone96),
      shelfButton: Color(dark ? t.neutralTone14 : t.neutralTone92),
      onShelf: Color(dark ? t.neutralTone92 : t.neutralTone10),
    );
  }

  final bool dark;

  /// Quick Settings, notifications and other flyout panels.
  final Color panel;
  final Color onPanel;
  final Color onPanelVariant;

  /// Tiles, slider tracks and round buttons that are off (darker than
  /// [panel] in dark mode).
  final Color control;

  /// Tiles, slider fills and selected status chips that are on.
  final Color controlOn;
  final Color onControlOn;

  /// Context and app menus.
  final Color menu;

  /// Focused and unfocused window title bars.
  final Color header;
  final Color headerInactive;

  /// Window body behind app content.
  final Color window;

  /// The app launcher's solid sheet, its search pill and its scroll thumb.
  final Color launcher;
  final Color launcherField;
  final Color launcherThumb;
  final Color onLauncher;

  /// The taskbar at the bottom and its grey launcher buttons.
  final Color shelf;
  final Color shelfButton;
  final Color onShelf;
}

/// Seed, style, contrast, brightness, and density in; a cached look out.
/// One instance serves every surface, so the scheme maths runs once per change.
final materialYouDensityLookProvider =
    Provider.family<MaterialYouLook, ({bool dark, bool touch})>((ref, args) {
      final seed = ref.watch(shellAccentProvider).color;
      final style = ref.watch(
        materialYouPreferencesProvider.select((p) => p.colorStyle),
      );
      final contrast = ref.watch(
        materialYouPreferencesProvider.select((p) => p.contrast),
      );
      final myScheme = MyColorScheme.fromSeed(
        seed.toARGB32(),
        style: style,
        dark: args.dark,
        contrast: contrast,
      );
      final scheme = colorSchemeFromTones(myScheme.tones);
      final tokens = MaterialYouTokens.fromScheme(scheme);
      return MaterialYouLook(
        myScheme: myScheme,
        scheme: scheme,
        theme: materialYouThemeData(scheme, touch: args.touch),
        glassFloor: myScheme.panelFloor,
        tokens: tokens,
        density: args.touch
            ? MaterialYouDensity.coarse
            : MaterialYouDensity.pointer,
      );
    });

/// Backwards-compatible pointer-density look provider keyed by [dark].
final materialYouLookProvider = Provider.family<MaterialYouLook, bool>(
  (ref, dark) =>
      ref.watch(materialYouDensityLookProvider((dark: dark, touch: false))),
);

/// Wraps a subtree in the wallpaper's Material You + M3E theme. Brightness
/// follows Denial's own appearance setting, so dark stays the default.
class MaterialYouScope extends ConsumerWidget {
  const MaterialYouScope({required this.child, this.touch, super.key});

  final Widget child;

  /// When non-null, overrides touch-vs-pointer density for this subtree.
  final bool? touch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.shellTheme.brightness == Brightness.dark;
    final prefTouch = ref.watch(
      materialYouPreferencesProvider.select((p) => p.touchDensity),
    );
    final isTouch = touch ?? prefTouch ?? false;
    final look = ref.watch(
      materialYouDensityLookProvider((dark: dark, touch: isTouch)),
    );
    return _LookScope(
      look: look,
      child: Localizations.override(
        context: context,
        delegates: _materialStrings,
        child: Theme(
          data: _withShellMenus(look.theme, look.sys),
          child: DefaultTextStyle(
            style: look.theme.textTheme.bodyMedium!.copyWith(
              color: look.scheme.onSurface,
            ),
            child: IconTheme(
              data: IconThemeData(
                color: look.scheme.onSurfaceVariant,
                size: look.density.barIconSize,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  static MaterialYouLook of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_LookScope>();
    if (scope == null) throw StateError('MaterialYouScope is missing.');
    return scope.look;
  }

  static MaterialYouLook? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LookScope>()?.look;
}

/// Denial's own strings come from `package:material_ui`, whose types Flutter's
/// `material.dart` widgets don't look up. Without these a `TextField` throws.
const _materialStrings = <LocalizationsDelegate<dynamic>>[
  _AnyLocale<MaterialLocalizations>(DefaultMaterialLocalizations.load),
  _AnyLocale<CupertinoLocalizations>(DefaultCupertinoLocalizations.load),
];

/// Flutter's default delegates only accept English locales; in any other the
/// strings would be missing again.
class _AnyLocale<T> extends LocalizationsDelegate<T> {
  const _AnyLocale(this._load);

  final Future<T> Function(Locale) _load;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => _load(locale);

  @override
  bool shouldReload(_AnyLocale<T> old) => false;
}

class _LookScope extends InheritedWidget {
  const _LookScope({required this.look, required super.child});

  final MaterialYouLook look;

  @override
  bool updateShouldNotify(_LookScope oldWidget) =>
      !identical(look, oldWidget.look);
}

/// Googlebook / M3 Expressive menus: a solid dark-accent sheet with 16 px
/// corners, roomy icon-and-label rows and a soft state layer.
ThemeData _withShellMenus(ThemeData theme, SystemRoles sys) {
  final fg = WidgetStateProperty.resolveWith<Color>(
    (states) => states.contains(WidgetState.disabled)
        ? sys.onPanel.withValues(alpha: 0.45)
        : sys.onPanel,
  );
  return theme.copyWith(
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(sys.menu),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        // Denial cuts a shadow off just above the menu, so an outline sets it
        // apart instead.
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStatePropertyAll(
          BorderSide(color: sys.onPanel.withValues(alpha: 0.14)),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(220, 0)),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        foregroundColor: fg,
        iconColor: fg,
        iconSize: const WidgetStatePropertyAll(20),
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return sys.onPanel.withValues(alpha: 0.12);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return sys.onPanel.withValues(alpha: 0.08);
          }
          return null;
        }),
        minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18),
        ),
        shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
        // From the theme's own text, or the font is the system's.
        textStyle: WidgetStatePropertyAll(
          (theme.textTheme.bodyMedium ?? const TextStyle()).copyWith(
            fontSize: 15,
            height: 1.2,
            fontVariations: const [FontVariation('wght', 420)],
          ),
        ),
      ),
    ),
  );
}
