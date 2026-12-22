import 'package:denial_flutter_sdk/glass_configuration.dart';
import 'package:denial_flutter_sdk/shell_color_scheme.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart'
    show ColorScheme, DynamicSchemeVariant;

/// The solid Material surfaces a Googlebook and a Pixel draw their shell
/// with, coloured from the shell's accent.
abstract final class GoogleLook {
  /// Google Sans Flex, bundled by the Material You plugin. Without that
  /// plugin the shell's fallback families take over.
  static const String fontFamily =
      'packages/denial_material_you/GoogleSansFlex';

  static final Map<(int, Brightness), ColorScheme> _schemes = {};

  /// Fading between two accents asks for a scheme a frame.
  static const int _maxSchemes = 48;

  static ColorScheme schemeFor(Color accent, Brightness brightness) {
    final key = (accent.toARGB32(), brightness);
    final cached = _schemes[key];
    if (cached != null) return cached;
    if (_schemes.length >= _maxSchemes) _schemes.clear();
    return _schemes[key] = _googlebook(accent, brightness);
  }

  /// Googlebook OS steps its surfaces through the wallpaper's own colour
  /// instead of near-greys: a panel at tone 20, controls that are off at 12
  /// and on at 70. In light mode the panel is 88, off 97 and on 40.
  static ColorScheme _googlebook(Color accent, Brightness brightness) {
    // A grey wallpaper has no colour to step through.
    final grey = HSLColor.fromColor(accent).saturation < 0.08;
    ColorScheme seeded(Brightness brightness) => ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      dynamicSchemeVariant: grey
          ? DynamicSchemeVariant.neutral
          : DynamicSchemeVariant.tonalSpot,
    );
    // Material You's own palette, the one its desktop is drawn with.
    final base = seeded(brightness);
    // The fixed roles are the accent's tones 10, 30, 80 and 90 in both modes,
    // and a light primary is its tone 40.
    final t10 = base.onPrimaryFixed;
    final t30 = base.onPrimaryFixedVariant;
    final t40 = brightness == Brightness.light
        ? base.primary
        : seeded(Brightness.light).primary;
    final t80 = base.primaryFixedDim;
    final t90 = base.primaryFixed;
    const black = Color(0xFF000000);
    const white = Color(0xFFFFFFFF);
    Color mix(Color from, Color to, double t) => Color.lerp(from, to, t)!;
    if (brightness == Brightness.dark) {
      return base.copyWith(
        primary: mix(t80, t40, 0.25),
        onPrimary: t10,
        primaryContainer: t30,
        onPrimaryContainer: t90,
        secondaryContainer: mix(t10, t30, 0.1),
        onSecondaryContainer: mix(t90, white, 0.5),
        surface: mix(t10, black, 0.35),
        surfaceDim: mix(t10, black, 0.35),
        surfaceContainerLowest: mix(t10, black, 0.6),
        surfaceContainerLow: mix(t10, t30, 0.25),
        surfaceContainer: mix(t10, t30, 0.46),
        surfaceContainerHigh: mix(t10, t30, 0.25),
        surfaceContainerHighest: mix(t10, t30, 0.1),
        surfaceBright: t30,
        // Ink carries a breath of the wallpaper too.
        onSurface: mix(t90, white, 0.5),
        onSurfaceVariant: mix(t80, t90, 0.4),
      );
    }
    return base.copyWith(
      primary: t40,
      onPrimary: white,
      primaryContainer: t80,
      onPrimaryContainer: t10,
      secondaryContainer: mix(t90, white, 0.4),
      onSecondaryContainer: t10,
      surface: mix(t90, white, 0.7),
      surfaceDim: mix(t80, t90, 0.5),
      surfaceContainerLowest: white,
      surfaceContainerLow: mix(t90, white, 0.4),
      surfaceContainer: mix(t80, t90, 0.8),
      surfaceContainerHigh: mix(t90, white, 0.5),
      // Light enough to stand out, with a hint of the wallpaper in any hue.
      surfaceContainerHighest: mix(t90, white, 0.4),
      surfaceBright: t90,
      onSurface: t10,
      onSurfaceVariant: t40,
    );
  }

  /// The scheme of the surrounding shell part.
  static ColorScheme of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_GoogleSchemeScope>();
    if (scope != null) return scope.scheme;
    final theme = ShellTheme.of(context);
    return schemeFor(theme.accentSeed, theme.brightness);
  }

  /// The surrounding theme with the see-through material the user chose for
  /// Denial, for a surface that shows what is behind it, such as the shade.
  /// Its colours stay Google's.
  static ShellThemeData glassOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GoogleSchemeScope>()?.glass ??
      ShellTheme.of(context);

  /// The font of a Google surface: the user's own choice, or Google Sans.
  static String fontOf(BuildContext context) {
    final chosen = ShellTheme.of(context).fontFamily;
    return chosen.isEmpty ? fontFamily : chosen;
  }

  /// Google Sans Flex with its corners fully rounded, as Android sets its
  /// own shell. A font without the axis ignores it.
  static const List<FontVariation> rounded = [FontVariation('ROND', 100)];

  /// [base] with every surface solid, in the tones of [scheme].
  static ShellThemeData themeFrom(ShellThemeData base, ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    final colors = base.colors;
    Color ink(double alpha) => scheme.onSurface.withValues(alpha: alpha);
    return base.copyWith(
      accent: scheme.primary,
      fontFamily: base.fontFamily.isEmpty ? fontFamily : null,
      transparencyMode: ShellTransparencyMode.off,
      panelOpacity: 1,
      cardOpacity: 1,
      liquidAnimations: false,
      colors: ShellColorScheme(
        brightness: scheme.brightness,
        background: scheme.surface,
        surfaceContainerLow: scheme.surfaceContainerLow,
        surfaceContainer: scheme.surfaceContainer,
        surfaceContainerHigh: scheme.surfaceContainerHigh,
        surfaceContainerHighest: scheme.surfaceContainerHighest,
        textPrimary: scheme.onSurface,
        panelText: scheme.onSurface,
        textSecondary: scheme.onSurfaceVariant,
        textTertiary: Color.lerp(
          scheme.onSurfaceVariant,
          scheme.surfaceContainer,
          0.2,
        )!,
        panelBackground: scheme.surfaceContainer,
        panelBackgroundBottom: scheme.surfaceContainer,
        panelHighlight: ink(0.08),
        tileOff: scheme.surfaceContainerHighest,
        tileIcon: scheme.surfaceContainerHighest,
        chip: scheme.surfaceContainerHighest,
        overviewScrim: colors.overviewScrim,
        hairline: const Color(0x00000000),
        hairlineSoft: const Color(0x00000000),
        hairlineWindow: ink(dark ? 0.12 : 0.1),
        windowFrameSurface: scheme.surfaceContainerLow,
        shadow: colors.shadow,
        shadowSoft: colors.shadowSoft,
        sliderThumb: scheme.primary,
        brightnessTrack: scheme.secondaryContainer,
        volumeTrack: scheme.secondaryContainer,
        wallpaperEffectTrack: scheme.secondaryContainer,
        gestureArmed: scheme.primary,
        gesturePill: colors.gesturePill,
        launchSurface: scheme.surface,
        fallbackAppIcon: colors.fallbackAppIcon,
        performanceGood: colors.performanceGood,
        performanceWarning: colors.performanceWarning,
        performanceBad: colors.performanceBad,
        glyphInactive: colors.glyphInactive,
      ),
    );
  }
}

/// The phone's whole presentation as Google draws it: solid tonal surfaces
/// in the wallpaper's colour, whatever material the desktop uses.
class GooglePhoneTheme extends StatefulWidget {
  const GooglePhoneTheme({required this.child, super.key});

  final Widget child;

  @override
  State<GooglePhoneTheme> createState() => _GooglePhoneThemeState();
}

class _GooglePhoneThemeState extends State<GooglePhoneTheme> {
  ShellThemeData? _base;
  late ColorScheme _scheme;
  late ShellThemeData _theme;
  late ShellThemeData _glass;

  @override
  Widget build(BuildContext context) {
    final base = ShellTheme.of(context);
    if (!identical(base, _base)) {
      _base = base;
      _scheme = GoogleLook.schemeFor(base.accentSeed, base.brightness);
      _theme = GoogleLook.themeFrom(base, _scheme);
      _glass = _theme.copyWith(
        transparencyMode: base.transparencyMode,
        panelOpacity: base.panelOpacity,
      );
    }
    return _GoogleSchemeScope(
      scheme: _scheme,
      glass: _glass,
      child: ShellTheme(
        data: _theme,
        child: DefaultTextStyle(
          style: _theme.text.base.copyWith(fontVariations: GoogleLook.rounded),
          child: widget.child,
        ),
      ),
    );
  }
}

/// What lies on the see-through shade. Its resting surfaces let the glass
/// through and stand out from it wherever it is dark or bright.
class GoogleOnGlass extends StatelessWidget {
  const GoogleOnGlass({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glass = GoogleLook.glassOf(context);
    if (glass.effectivePanelOpacity >= 1) return child;
    final base = GoogleLook.of(context);
    final dark = base.brightness == Brightness.dark;
    final wash = dark
        ? Color.lerp(base.primary, base.onSurfaceVariant, 0.5)!
        : base.surfaceContainerHighest;
    final rest = wash.withValues(alpha: dark ? 0.18 : 0.7);
    final scheme = base.copyWith(
      surfaceContainerHigh: wash.withValues(alpha: dark ? 0.13 : 0.6),
      surfaceContainerHighest: rest,
      secondaryContainer: rest,
    );
    return _GoogleSchemeScope(scheme: scheme, glass: glass, child: child);
  }
}

class _GoogleSchemeScope extends InheritedWidget {
  const _GoogleSchemeScope({
    required this.scheme,
    required this.glass,
    required super.child,
  });

  final ColorScheme scheme;
  final ShellThemeData glass;

  @override
  bool updateShouldNotify(_GoogleSchemeScope old) =>
      old.scheme != scheme || old.glass != glass;
}
