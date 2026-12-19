import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';

import '../color/theme.dart';
import '../widgets/motion.dart';
import 'bar.dart';

/// Visual surface tone for top bar `.bp` pills.
enum BarButtonSurface {
  /// Sits bare on the glass bar at rest; lights up smoothly on hover or open.
  bare,

  /// Soft translucent glass pill at rest (focused app menu chip & unfocused
  /// app icon pills), lifting cleanly on hover.
  tinted,

  /// Luminous primary-tinted pill for the currently focused application window.
  focused,
}

/// Dual whisper shadows keeping crisp white top-bar glyphs effortlessly
/// legible over bright daylight skies without creating a heavy dark halo.
const List<Shadow> barScrimShadows = <Shadow>[
  Shadow(color: Color(0x6E000000), offset: Offset(0, 0.5), blurRadius: 2.5),
  Shadow(color: Color(0x42000000), offset: Offset(0, 1.0), blurRadius: 6.0),
];

/// A pill in the bar that responds to pointer and touch input with a round
/// state layer and a spring squash. [selected] fills it with the luminous open
/// highlight reserved for an expanded flyout, menu, or active surface.
///
/// Set [onScrim] to `true` for items resting directly over the transparent
/// top-bar wallpaper scrim so glyphs stay crisp white with delicate shadows and
/// hover/open states adapt cleanly across bright and dark wallpapers.
class BarButton extends StatelessWidget {
  const BarButton({
    required this.child,
    required this.onPressed,
    required this.label,
    this.selected = false,
    this.surface = BarButtonSurface.bare,
    this.onScrim = false,
    this.height,
    this.tooltip,
    this.onSecondaryTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
    this.minWidth,
    this.fill,
    super.key,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onSecondaryTap;

  /// What a screen reader announces.
  final String label;
  final String? tooltip;
  final bool selected;
  final BarButtonSurface surface;

  /// Renders crisp white ink and adaptive frosted-glass states for items on
  /// the transparent edge-to-edge top bar.
  final bool onScrim;

  /// Optional explicit pill height override (defaults to `metrics.pill`).
  final double? height;
  final EdgeInsetsGeometry padding;

  /// Optional minimum width (for example `metrics.pill` for circular pills).
  final double? minWidth;

  /// Painted under the content, inside the pill (for example a progress fill).
  final Widget? fill;

  @override
  Widget build(BuildContext context) {
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final cursor = ShellServicesScope.of(context).linkCursor;
    final pillHeight = height ?? metrics.pill;

    final Color background;
    final BorderSide rim;
    final sys = MaterialYouScope.maybeOf(context)?.sys;
    if (onScrim) {
      if (selected) {
        // The chip of an open panel fills with the "on" accent.
        background = sys?.controlOn ?? scheme.primary;
        rim = BorderSide.none;
      } else {
        switch (surface) {
          case BarButtonSurface.bare:
            background = Colors.transparent;
            rim = BorderSide.none;
          case BarButtonSurface.tinted:
            background = dark
                ? Colors.white.withValues(alpha: 0.14)
                : const Color(0x3D0E141C);
            rim = BorderSide(
              color: Colors.white.withValues(alpha: dark ? 0.18 : 0.20),
              width: 0.7,
            );
          case BarButtonSurface.focused:
            background = scheme.primary;
            rim = BorderSide.none;
        }
      }
    } else if (selected) {
      background = scheme.secondaryContainer.withValues(
        alpha: dark ? 0.88 : 0.92,
      );
      rim = BorderSide(
        color: scheme.primary.withValues(alpha: dark ? 0.24 : 0.18),
        width: 0.75,
      );
    } else {
      switch (surface) {
        case BarButtonSurface.bare:
          background = Colors.transparent;
          rim = BorderSide.none;
        case BarButtonSurface.tinted:
          background = scheme.onSurface.withValues(alpha: dark ? 0.08 : 0.07);
          rim = BorderSide(
            color: (dark ? Colors.white : Colors.black).withValues(
              alpha: dark ? 0.09 : 0.06,
            ),
            width: 0.75,
          );
        case BarButtonSurface.focused:
          background = scheme.primary;
          rim = BorderSide.none;
      }
    }

    final shape = StadiumBorder(side: rim);
    final focused = surface == BarButtonSurface.focused;
    final foreground = onScrim
        ? (focused
              ? scheme.onPrimary
              : selected
              ? (sys?.onControlOn ?? scheme.onPrimary)
              : Colors.white.withValues(alpha: 0.96))
        : selected
        ? scheme.onSecondaryContainer
        : focused
        ? scheme.onPrimary
        : scheme.onSurface;
    final iconColor = onScrim
        ? foreground
        : selected || focused
        ? foreground
        : scheme.onSurfaceVariant;
    final useShadows = onScrim && !focused && !selected;

    Widget pill = Material(
      type: MaterialType.transparency,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const StadiumBorder(),
        mouseCursor: cursor,
        onTap: onPressed,
        onSecondaryTap: onSecondaryTap,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (onScrim) {
            if (states.contains(WidgetState.pressed)) {
              return dark
                  ? Colors.white.withValues(alpha: 0.22)
                  : const Color(0x420E141C);
            }
            if (states.contains(WidgetState.hovered) ||
                states.contains(WidgetState.focused)) {
              return dark
                  ? Colors.white.withValues(alpha: 0.14)
                  : const Color(0x2B0E141C);
            }
            return null;
          }
          if (states.contains(WidgetState.pressed)) {
            return foreground.withValues(alpha: 0.14);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return foreground.withValues(alpha: 0.11);
          }
          return null;
        }),
        child: Ink(
          decoration: ShapeDecoration(shape: shape, color: background),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: minWidth ?? 0,
              minHeight: pillHeight,
              maxHeight: pillHeight,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (fill != null) Positioned.fill(child: fill!),
                Padding(
                  padding: padding,
                  child: IconTheme.merge(
                    data: IconThemeData(
                      size: metrics.icon,
                      color: iconColor,
                      shadows: useShadows ? barScrimShadows : null,
                    ),
                    child: DefaultTextStyle.merge(
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontSize: metrics.touch ? 14 : 13,
                        fontVariations: [
                          FontVariation(
                            'wght',
                            surface == BarButtonSurface.focused ? 650 : 540,
                          ),
                        ],
                        color: foreground,
                        shadows: useShadows ? barScrimShadows : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    pill = Squash(
      enabled: onPressed != null,
      scaleX: 0.05,
      scaleY: 0.08,
      child: pill,
    );
    pill = Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(child: pill),
    );
    final tip = tooltip;
    return tip == null ? pill : Tooltip(message: tip, child: pill);
  }
}
