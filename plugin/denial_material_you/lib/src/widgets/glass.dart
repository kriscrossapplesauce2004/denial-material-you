import 'package:denial_flutter_sdk/effects.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:flutter/material.dart';

import '../color/scheme.dart' show glassOpacity;
import '../color/theme.dart';

/// Shell glass in the wallpaper's tint. The user's transparency setting
/// decides how clear it is, but never below the readability floor. Uses
/// Denial's shared blur with the foreground painted after the filter, and
/// the SDK's floating-surface edge and shadow.
class GlassBox extends StatelessWidget {
  const GlassBox({
    required this.child,
    required this.radius,
    this.tint,
    this.shadow = false,
    this.opacity,
    this.padding,
    super.key,
  });

  final Widget child;
  final double radius;

  /// The colour role to tint with; surfaceContainer by default.
  final Color? tint;
  final bool shadow;

  /// Presentation opacity from the surface host, for glass that fades.
  final Animation<double>? opacity;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final shell = context.shellTheme;
    final look = MaterialYouScope.of(context);
    final scheme = look.scheme;
    final dark = scheme.brightness == Brightness.dark;
    final alpha = glassOpacity(
      userOpacity: shell.effectivePanelOpacity,
      floor: look.glassFloor,
    );
    final shape = BorderRadius.circular(radius);
    final fill = (tint ?? scheme.surfaceContainer).withValues(alpha: alpha);
    final edge = scheme.onSurface.withValues(alpha: dark ? 0.12 : 0.10);
    Widget box = ShellBackdropBlur(
      blur: shell.backdropBlurEnabled && alpha < 1,
      borderRadius: shape,
      separateChild: true,
      opacity: opacity,
      // Keep the wallpaper under the rounded edge's antialiasing fringe.
      blendMode: BlendMode.srcOver,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: shape,
          border: Border.all(color: edge, width: 0.75),
        ),
        child: padding == null
            ? child
            : Padding(padding: padding!, child: child),
      ),
    );
    if (shadow) {
      box = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.18 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: box,
      );
    }
    return box;
  }
}
