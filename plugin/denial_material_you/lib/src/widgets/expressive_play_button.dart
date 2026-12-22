import 'package:flutter/material.dart';

import 'glossy_fill.dart';
import 'motion.dart';
import 'symbols.dart';

/// Iconic M3E lavender Play/Pause button seen in `design/converge.html`'s
/// Quick Settings media card and Music window (`desk-qs.png`, `desk-apps.png`).
///
/// Morphs smoothly on [LiquidSprings.stretch] between a tactile rounded
/// squircle (`~16 px` radius at `56 px`) when [playing] is true and a full
/// circle (`size / 2`) when paused, with spring [Squash] feedback on press and
/// zero opacity layers.
class ExpressivePlayButton extends StatefulWidget {
  const ExpressivePlayButton({
    required this.playing,
    required this.onPressed,
    this.size = 44,
    this.iconSize,
    this.playingRadius,
    this.pausedRadius,
    this.backgroundColor,
    this.foregroundColor,
    this.tooltip,
    super.key,
  });

  final bool playing;
  final VoidCallback? onPressed;

  /// Width and height in logical pixels (e.g., `40` for QS media card, `56`
  /// for the full Music player, `28` for compact bar pills).
  final double size;

  /// Icon glyph size; defaults to `(size * 0.5).clamp(16, 28)`.
  final double? iconSize;

  /// Corner radius while [playing] (squircle). Defaults to `size * 0.285`.
  final double? playingRadius;

  /// Corner radius while paused (full circle). Defaults to `size / 2`.
  final double? pausedRadius;

  final Color? backgroundColor;
  final Color? foregroundColor;
  final String? tooltip;

  @override
  State<ExpressivePlayButton> createState() => _ExpressivePlayButtonState();
}

class _ExpressivePlayButtonState extends State<ExpressivePlayButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = widget.backgroundColor ?? scheme.primary;
    final fg = widget.foregroundColor ?? scheme.onPrimary;
    final enabled = widget.onPressed != null;
    final targetRadius = widget.playing
        ? (widget.playingRadius ?? (widget.size * 0.285).clamp(8.0, 18.0))
        : (widget.pausedRadius ?? widget.size / 2);
    final glyphSize = widget.iconSize ?? (widget.size * 0.5).clamp(16.0, 28.0);

    final Color effectiveBg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.12)
        : _pressed
        ? Color.lerp(bg, fg, 0.12)!
        : _hovered
        ? Color.lerp(bg, Colors.white, 0.08)!
        : bg;
    final Color effectiveFg = enabled
        ? fg
        : scheme.onSurface.withValues(alpha: 0.38);

    Widget button = SpringValue(
      value: targetRadius,
      spring: LiquidSprings.stretch,
      builder: (context, r, child) {
        final radius = BorderRadius.circular(r.clamp(6.0, widget.size / 2));
        return DecoratedBox(
          decoration: GlossyFillDecoration(
            color: effectiveBg,
            borderRadius: radius,
            borderColor: Colors.white.withValues(alpha: _hovered ? 0.28 : 0.16),
            borderWidth: 0.85,
            glossStrength: enabled ? 1.0 : 0.0,
          ),
          child: SizedBox.square(dimension: widget.size, child: child),
        );
      },
      child: Center(
        child: Icon(
          widget.playing ? Symbols.pauseFilled : Symbols.playArrowFilled,
          size: glyphSize,
          color: effectiveFg,
        ),
      ),
    );

    if (enabled) {
      button = MouseRegion(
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
          onTap: widget.onPressed,
          child: Squash(scaleX: 0.06, scaleY: 0.10, kick: 5, child: button),
        ),
      );
    }

    final label = widget.tooltip ?? (widget.playing ? 'Pause' : 'Play');
    button = Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: ExcludeSemantics(child: button),
    );
    return Tooltip(message: label, child: button);
  }
}
