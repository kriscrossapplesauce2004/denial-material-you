import 'package:denial_flutter_sdk/theme.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences.dart';
import 'scheme.dart';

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

/// Roboto Flex ships inside the SDK.
const _font = 'RobotoFlex';
const _fontPackage = 'denial_flutter_sdk';

ThemeData materialYouThemeData(ColorScheme scheme) {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: _font,
    package: _fontPackage,
    // State layers only: Denial's motion is liquid, never an ink ripple.
    splashFactory: NoSplash.splashFactory,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
  return base.copyWith(
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 600),
      decoration: BoxDecoration(
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: base.textTheme.bodySmall?.copyWith(
        color: scheme.onInverseSurface,
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(scheme.surfaceContainerHigh),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8),
        ),
      ),
    ),
    sliderTheme: SliderThemeData(
      // The 2024 look: a tall track with a gap and a bar handle.
      // ignore: deprecated_member_use
      year2023: false,
      trackHeight: 16,
      inactiveTrackColor: scheme.secondaryContainer,
    ),
    // ignore: deprecated_member_use
    progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
  );
}

/// Everything the plugin's surfaces need to colour themselves.
@immutable
final class MaterialYouLook {
  const MaterialYouLook({
    required this.scheme,
    required this.theme,
    required this.glassFloor,
  });

  final ColorScheme scheme;
  final ThemeData theme;

  /// The least opacity glass may have and keep text readable.
  final double glassFloor;
}

/// Seed, style and brightness in; a cached look out. One instance serves
/// every surface, so the scheme maths runs once per change, not per build.
final materialYouLookProvider = Provider.family<MaterialYouLook, bool>((
  ref,
  dark,
) {
  final seed = ref.watch(shellAccentProvider).color;
  final style = ref.watch(
    materialYouPreferencesProvider.select((p) => p.colorStyle),
  );
  final tones = MaterialYouTones.from(
    seed.toARGB32(),
    style: style,
    dark: dark,
  );
  final scheme = colorSchemeFromTones(tones);
  return MaterialYouLook(
    scheme: scheme,
    theme: materialYouThemeData(scheme),
    glassFloor: glassFloor(
      fill: tones.surfaceContainer,
      text: [tones.onSurface, tones.onSurfaceVariant],
    ),
  );
});

/// Wraps a subtree in the wallpaper's Material You theme. Brightness follows
/// Denial's own appearance setting, so dark stays the default.
class MaterialYouScope extends ConsumerWidget {
  const MaterialYouScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = context.shellTheme.brightness == Brightness.dark;
    final look = ref.watch(materialYouLookProvider(dark));
    return _LookScope(
      look: look,
      child: Theme(
        data: look.theme,
        child: DefaultTextStyle(
          style: look.theme.textTheme.bodyMedium!.copyWith(
            color: look.scheme.onSurface,
          ),
          child: IconTheme(
            data: IconThemeData(color: look.scheme.onSurfaceVariant, size: 18),
            child: child,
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
}

class _LookScope extends InheritedWidget {
  const _LookScope({required this.look, required super.child});

  final MaterialYouLook look;

  @override
  bool updateShouldNotify(_LookScope oldWidget) =>
      !identical(look, oldWidget.look);
}
