import 'package:flutter/material.dart';

import '../color/theme.dart';
import 'motion.dart';

/// Sleek translucent `.bp` top-bar pill surface matching `design/converge.html`.
///
/// Supports resting translucent glass tint (or transparent when [bare] is true
/// for the Apps grid icon and workspace dots), crisp hover/focused/selected rim
/// highlights, an optional clipped progress [backgroundFill], and tactile spring
/// [Squash] on press. Zero ink ripples, zero opacity layers.
class BarPillSurface extends StatefulWidget {
  const BarPillSurface({
    required this.child,
    this.onTap,
    this.onSecondaryTap,
    this.selected = false,
    this.focused = false,
    this.bare = false,
    this.height,
    this.minWidth,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
    this.backgroundFill,
    this.fillColor,
    this.borderColor,
    this.showRim = true,
    this.label,
    this.tooltip,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;

  /// Expanded/open state (e.g. open launcher, QS, or Hub): fills with
  /// `secondaryContainer` and `onSecondaryContainer`.
  final bool selected;

  /// Focused window pill state: lifts surface fill and adds a subtle primary
  /// specular rim catchlight.
  final bool focused;

  /// Transparent at rest (for Apps icon button and workspace dot track),
  /// revealing a soft glass state layer on hover or selection.
  final bool bare;

  /// Defaults to `MaterialYouScope.maybeOf(context)?.density.barPillHeight ?? 28`.
  final double? height;
  final double? minWidth;
  final EdgeInsetsGeometry padding;

  /// Optional clipped layer painted beneath [child] (e.g., live copy/download
  /// progress fill inside an app pill).
  final Widget? backgroundFill;

  /// Optional explicit background colour override.
  final Color? fillColor;

  /// Optional explicit rim border colour override.
  final Color? borderColor;

  /// Paint the crisp specular rim hairline around the pill.
  final bool showRim;

  /// Accessibility label for screen readers.
  final String? label;

  /// Optional hover tooltip.
  final String? tooltip;

  @override
  State<BarPillSurface> createState() => _BarPillSurfaceState();
}

class _BarPillSurfaceState extends State<BarPillSurface> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final density =
        MaterialYouScope.maybeOf(context)?.density ??
        MaterialYouDensity.pointer;
    final dark = scheme.brightness == Brightness.dark;
    final interactive = widget.onTap != null || widget.onSecondaryTap != null;
    final h = widget.height ?? density.barPillHeight;
    final radius = BorderRadius.circular(h / 2);

    final Color bg;
    if (widget.fillColor != null) {
      bg = widget.fillColor!;
    } else if (widget.selected) {
      bg = scheme.secondaryContainer;
    } else if (widget.focused) {
      bg = _hovered
          ? scheme.surfaceContainerHighest.withValues(alpha: dark ? 0.92 : 0.94)
          : scheme.surfaceContainerHighest.withValues(
              alpha: dark ? 0.78 : 0.84,
            );
    } else if (widget.bare) {
      bg = _pressed
          ? tokens.glassTileActiveFill
          : _hovered
          ? tokens.glassTileHoverFill
          : Colors.transparent;
    } else {
      bg = _pressed
          ? tokens.glassTileActiveFill
          : _hovered
          ? tokens.glassPillHoverFill
          : tokens.glassPillFill;
    }

    final Color fg = widget.selected
        ? scheme.onSecondaryContainer
        : scheme.onSurface;
    final Color iconColor = widget.selected
        ? scheme.onSecondaryContainer
        : (widget.focused ? scheme.onSurface : scheme.onSurfaceVariant);

    final bool paintRim =
        widget.showRim &&
        (!widget.bare || _hovered || widget.selected || widget.focused);
    final Color rim =
        widget.borderColor ??
        (widget.selected
            ? scheme.primary.withValues(alpha: dark ? 0.48 : 0.36)
            : widget.focused
            ? Colors.white.withValues(alpha: dark ? 0.24 : 0.55)
            : _hovered
            ? Colors.white.withValues(alpha: dark ? 0.22 : 0.50)
            : Colors.white.withValues(alpha: dark ? 0.12 : 0.35));

    Widget pill = ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: paintRim ? Border.all(color: rim, width: 0.8) : null,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: h,
            maxHeight: h,
            minWidth: widget.minWidth ?? h,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (widget.backgroundFill != null)
                Positioned.fill(child: widget.backgroundFill!),
              Padding(
                padding: widget.padding,
                child: IconTheme.merge(
                  data: IconThemeData(
                    size: density.barIconSize,
                    color: iconColor,
                  ),
                  child: DefaultTextStyle.merge(
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: fg,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: widget.child,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (interactive) {
      pill = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          onSecondaryTap: widget.onSecondaryTap,
          child: Squash(scaleX: 0.05, scaleY: 0.10, kick: 5, child: pill),
        ),
      );
    }

    if (widget.label != null) {
      pill = Semantics(
        button: interactive,
        selected: widget.selected,
        label: widget.label,
        child: ExcludeSemantics(child: pill),
      );
    }

    if (widget.tooltip != null) {
      pill = Tooltip(message: widget.tooltip!, child: pill);
    }

    return pill;
  }
}
