import 'package:flutter/widgets.dart';

import '../google/google_look.dart';
import '../google/google_motion.dart';
import 'desk_text.dart';

enum DeskButtonTone { filled, tonal, plain }

/// A solid pill, or a circle without a [text]. Pressed, its corners tighten.
class DeskButton extends StatefulWidget {
  const DeskButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.text,
    this.leading,
    this.tone = DeskButtonTone.tonal,
    this.height = 48,
    this.selected = false,
    super.key,
  });

  /// What a screen reader says.
  final String label;
  final IconData? icon;
  final Widget? leading;
  final String? text;
  final VoidCallback? onTap;
  final DeskButtonTone tone;
  final double height;
  final bool selected;

  @override
  State<DeskButton> createState() => _DeskButtonState();
}

class _DeskButtonState extends State<DeskButton> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final tone = widget.selected ? DeskButtonTone.filled : widget.tone;
    final (fill, ink) = switch (tone) {
      DeskButtonTone.filled => (scheme.primary, scheme.onPrimary),
      DeskButtonTone.tonal => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      DeskButtonTone.plain => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
    };
    final tap = widget.onTap;
    final text = widget.text;
    return Semantics(
      button: true,
      enabled: tap != null,
      selected: widget.selected ? true : null,
      label: widget.label,
      excludeSemantics: true,
      onTap: tap,
      child: FocusableActionDetector(
        enabled: tap != null,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => tap?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          onTapDown: tap == null
              ? null
              : (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: GoogleSurface(
            color: _pressed ? Color.alphaBlend(ink.withValues(alpha: 0.1), fill) : fill,
            radius: _pressed ? 14 : widget.height / 2,
            outline: _focused ? scheme.onSurface : null,
            height: widget.height,
            width: text == null ? widget.height : null,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: text == null ? 0 : 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.leading case final leading?)
                    leading
                  else if (widget.icon case final icon?)
                    Icon(icon, size: 22, color: ink),
                  if (text != null) ...[
                    if (widget.icon != null || widget.leading != null)
                      const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: deskText(
                          context,
                          ink,
                          15,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
