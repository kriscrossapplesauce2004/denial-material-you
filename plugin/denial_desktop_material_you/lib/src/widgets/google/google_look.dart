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
      'packages/denial_desktop_material_you/GoogleSansFlex';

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

  /// Material You's own roles, as Android takes them from the wallpaper:
  /// surfaces are near-greys with a hint of the colour, and the colour itself
  /// is kept for what is on, chosen or can be pressed.
  static ColorScheme _googlebook(Color accent, Brightness brightness) {
    // A grey wallpaper has no colour to take.
    final grey = HSLColor.fromColor(accent).saturation < 0.08;
    return ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
      dynamicSchemeVariant: grey
          ? DynamicSchemeVariant.neutral
          : DynamicSchemeVariant.tonalSpot,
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

  /// The tonal fill for a button on a card. On light glass [of] turns that
  /// role into the plain fill of a tile, which a white card would swallow.
  static Color tonalOf(BuildContext context) {
    final theme = ShellTheme.of(context);
    return schemeFor(theme.accentSeed, theme.brightness).secondaryContainer;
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

/// What lies on the see-through shade. Only the shade itself lets the glass
/// through: every tile, track, button and card on it is solid, a step
/// brighter than the shade's own tint.
class GoogleOnGlass extends StatelessWidget {
  const GoogleOnGlass({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final glass = GoogleLook.glassOf(context);
    if (glass.effectivePanelOpacity >= 1) return child;
    final base = GoogleLook.of(context);
    final dark = base.brightness == Brightness.dark;
    final rest = dark ? base.surfaceContainerHighest : base.surfaceBright;
    final scheme = base.copyWith(
      surfaceContainerHigh: dark
          ? base.surfaceContainerHigh
          : base.surfaceContainerLowest,
      surfaceContainerHighest: rest,
      secondaryContainer: dark ? base.secondaryContainer : rest,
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
