@Plugin()
library;

import 'package:denial_flutter_sdk/palette.dart';
import 'package:denial_sdk/composition.dart';
import 'package:flutter/material.dart';
import 'package:material_color_utilities/material_color_utilities.dart';

/// Whole-shell Material You [ShellPalette] bridge.
///
/// Packaged separately from `denial_material_you` so the main plugin stays
/// 100% compatible with stock Denial `0.6.10+` build kits while PR 1
/// (`ShellPalette`) lands upstream.
@Provides(ShellPalette)
class MaterialYouShellPalette implements ShellPalette {
  const MaterialYouShellPalette({this.contrastLevel = 0.0});

  final double contrastLevel;

  @override
  ShellPaletteColors resolve({
    required Color seed,
    required Brightness brightness,
    required ShellColorScheme base,
  }) {
    final dark = brightness == Brightness.dark;
    final hct = Hct.fromInt(seed.toARGB32() | 0xFF000000);
    final scheme = SchemeTonalSpot(
      sourceColorHct: hct,
      isDark: dark,
      contrastLevel: contrastLevel,
    );

    Color argb(int value) => Color(value);
    Color withAlpha(int value, int alpha) =>
        Color((value & 0x00FFFFFF) | ((alpha & 0xFF) << 24));
    int blendArgb(int from, int to, double t) {
      final a0 = (from >> 24) & 0xFF;
      final r0 = (from >> 16) & 0xFF;
      final g0 = (from >> 8) & 0xFF;
      final b0 = from & 0xFF;
      final a1 = (to >> 24) & 0xFF;
      final r1 = (to >> 16) & 0xFF;
      final g1 = (to >> 8) & 0xFF;
      final b1 = to & 0xFF;
      int mix(int x, int y) => (x + (y - x) * t).round().clamp(0, 255);
      return (mix(a0, a1) << 24) |
          (mix(r0, r1) << 16) |
          (mix(g0, g1) << 8) |
          mix(b0, b1);
    }

    final surface = MaterialDynamicColors.surface.getArgb(scheme);
    final surfaceLowest = MaterialDynamicColors.surfaceContainerLowest.getArgb(
      scheme,
    );
    final surfaceLow = MaterialDynamicColors.surfaceContainerLow.getArgb(
      scheme,
    );
    final surfaceContainer = MaterialDynamicColors.surfaceContainer.getArgb(
      scheme,
    );
    final surfaceHigh = MaterialDynamicColors.surfaceContainerHigh.getArgb(
      scheme,
    );
    final surfaceHighest = MaterialDynamicColors.surfaceContainerHighest
        .getArgb(scheme);
    final onSurface = MaterialDynamicColors.onSurface.getArgb(scheme);
    final onSurfaceVariant = MaterialDynamicColors.onSurfaceVariant.getArgb(
      scheme,
    );
    final primary = MaterialDynamicColors.primary.getArgb(scheme);
    final onPrimary = MaterialDynamicColors.onPrimary.getArgb(scheme);
    final outlineVariant = MaterialDynamicColors.outlineVariant.getArgb(scheme);

    final panelFill = blendArgb(surfaceLowest, primary, dark ? 0.06 : 0.04);

    final colors = ShellColorScheme(
      brightness: brightness,
      background: argb(surface),
      surfaceContainerLow: withAlpha(surfaceLow, 0xEC),
      surfaceContainer: withAlpha(surfaceContainer, 0xEE),
      surfaceContainerHigh: withAlpha(surfaceHigh, 0xF0),
      surfaceContainerHighest: withAlpha(surfaceHighest, 0xF2),
      textPrimary: argb(onSurface),
      panelText: argb(onSurface),
      textSecondary: argb(onSurfaceVariant),
      textTertiary: argb(blendArgb(onSurfaceVariant, surfaceContainer, 0.24)),
      panelBackground: withAlpha(panelFill, dark ? 0x9E : 0xBA),
      panelBackgroundBottom: withAlpha(
        blendArgb(surfaceLowest, primary, dark ? 0.08 : 0.06),
        dark ? 0xA8 : 0xC2,
      ),
      panelHighlight: withAlpha(onSurface, dark ? 0x1F : 0x1A),
      tileOff: withAlpha(onSurface, dark ? 0x1A : 0x1C),
      tileIcon: withAlpha(onSurface, dark ? 0x22 : 0x24),
      chip: withAlpha(onSurface, dark ? 0x1A : 0x1C),
      overviewScrim: Color(dark ? 0x8C050608 : 0x5C050608),
      hairline: withAlpha(onSurface, dark ? 0x28 : 0x24),
      hairlineSoft: withAlpha(outlineVariant, dark ? 0x4D : 0x5A),
      hairlineWindow: withAlpha(onSurface, dark ? 0x24 : 0x20),
      windowFrameSurface: argb(surfaceLow),
      shadow: Color(dark ? 0x76000000 : 0x38000000),
      shadowSoft: Color(dark ? 0x5C000000 : 0x24000000),
      sliderThumb: argb(onPrimary),
      brightnessTrack: withAlpha(onSurface, dark ? 0x1A : 0x1C),
      volumeTrack: withAlpha(onSurface, dark ? 0x1A : 0x1C),
      wallpaperEffectTrack: withAlpha(onSurface, dark ? 0x1A : 0x1C),
      gestureArmed: argb(primary),
      gesturePill: withAlpha(onSurface, dark ? 0xB8 : 0xDF),
      launchSurface: base.launchSurface,
      fallbackAppIcon: argb(primary),
      performanceGood: base.performanceGood,
      performanceWarning: base.performanceWarning,
      performanceBad: base.performanceBad,
      glyphInactive: withAlpha(onSurface, 0x66),
    );

    final materialScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
      contrastLevel: contrastLevel,
    );

    return ShellPaletteColors(colors: colors, materialScheme: materialScheme);
  }
}
