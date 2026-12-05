import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';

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

/// A pill in the bar that responds to pointer and touch input with a round
/// state layer and a spring squash. [selected] fills it with the luminous open
/// highlight reserved for an expanded flyout, menu, or active surface.
class BarButton extends StatelessWidget {
  const BarButton({
    required this.child,
    required this.onPressed,
    required this.label,
    this.selected = false,
    this.surface = BarButtonSurface.bare,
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

    final Color background;
    final BorderSide rim;
    if (selected) {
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
          // Converge: a plain neutral fill, no accent and no rim.
          background = scheme.onSurface.withValues(alpha: 0.14);
          rim = BorderSide.none;
      }
    }

    final shape = StadiumBorder(side: rim);
    final foreground = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    final iconColor = selected
        ? scheme.onSecondaryContainer
        : surface == BarButtonSurface.focused
        ? scheme.onSurface
        : scheme.onSurfaceVariant;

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
              minHeight: metrics.pill,
              maxHeight: metrics.pill,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (fill != null) Positioned.fill(child: fill!),
                Padding(
                  padding: padding,
                  child: IconTheme.merge(
                    data: IconThemeData(size: metrics.icon, color: iconColor),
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
