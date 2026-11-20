import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';

import '../widgets/motion.dart';
import 'bar.dart';

/// A pill in the bar that does something. At rest it is bare; the pointer
/// brings up a round state layer, and a press squashes it on a spring.
/// [selected] fills it with the secondary container: the bar's only
/// lasting colour, reserved for what is open or focused.
class BarButton extends StatelessWidget {
  const BarButton({
    required this.child,
    required this.onPressed,
    required this.label,
    this.selected = false,
    this.tooltip,
    this.onSecondaryTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
    this.fill,
    super.key,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onSecondaryTap;

  /// What a screen reader says.
  final String label;
  final String? tooltip;
  final bool selected;
  final EdgeInsetsGeometry padding;

  /// Painted under the content, inside the pill (a progress fill, say).
  final Widget? fill;

  @override
  Widget build(BuildContext context) {
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final cursor = ShellServicesScope.of(context).linkCursor;
    final shape = StadiumBorder();
    Widget pill = Material(
      type: MaterialType.transparency,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: shape,
        mouseCursor: cursor,
        onTap: onPressed,
        onSecondaryTap: onSecondaryTap,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          final on = selected ? scheme.onSecondaryContainer : scheme.onSurface;
          if (states.contains(WidgetState.pressed)) {
            return on.withValues(alpha: 0.10);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return on.withValues(alpha: 0.08);
          }
          return null;
        }),
        child: Ink(
          decoration: ShapeDecoration(
            shape: shape,
            color: selected ? scheme.secondaryContainer : Colors.transparent,
          ),
          child: SizedBox(
            height: metrics.pill,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                if (fill != null) Positioned.fill(child: fill!),
                Padding(
                  padding: padding,
                  child: IconTheme.merge(
                    data: IconThemeData(
                      size: metrics.icon,
                      color: selected
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    child: DefaultTextStyle.merge(
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: selected
                            ? scheme.onSecondaryContainer
                            : scheme.onSurface,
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
    pill = Squash(enabled: onPressed != null, child: pill);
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
