import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ColorScheme;

import '../google/google_look.dart';
import '../symbols.dart';

/// What the sheet keyboard shows in place of its keys.
enum OskTray { more, emoji, clipboard, edit, options, text }

/// What a tray or an offer can do to the editor the keyboard types into.
class OskTyping {
  const OskTyping({
    required this.type,
    required this.backspace,
    required this.close,
    required this.key,
    required this.search,
    required this.show,
    required this.secret,
    required this.terminal,
  });

  final ValueChanged<String> type;
  final VoidCallback backspace;

  /// Brings the keys back.
  final VoidCallback close;

  /// Presses a key by name, such as `Left`, with Ctrl or without.
  final void Function(String name, {bool ctrl}) key;

  /// Turns the keys to [OskTools.search] until a tray opens or the editor
  /// changes.
  final VoidCallback search;
  final ValueChanged<OskTray?> show;

  /// A password or another field that hides what it holds.
  final bool secret;

  /// A terminal, which pastes with Ctrl+Shift+V.
  final bool terminal;
}

/// The tools beside the keys. The host leaves them out on the lock screen.
class OskTools {
  const OskTools({required this.tray, required this.offer, this.search});

  final Widget Function(BuildContext context, OskTray tray, OskTyping typing)
  tray;

  /// Sits in the strip while there is no word to suggest: the strip's own
  /// buttons, [idle], when there is nothing to offer.
  final Widget Function(BuildContext context, OskTyping typing, Widget idle)
  offer;

  /// The strip while the keys spell a search for an emoji.
  final Widget Function(
    BuildContext context,
    ValueListenable<String> query,
    OskTyping typing,
  )?
  search;
}

/// A letter key, and what stands on the sheet like one: in the dark a touch
/// lighter than the scheme's lightest container.
Color oskKeyColor(ColorScheme scheme) => scheme.brightness == Brightness.light
    ? scheme.surfaceContainerHighest
    : Color.lerp(scheme.surfaceContainerHighest, scheme.onSurface, 0.026)!;

/// A round button of the strip or a tray.
class OskToolButton extends StatelessWidget {
  const OskToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.filled = false,
    this.width = 48,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  /// Stands on a disk of its own, as the last button of the strip.
  final bool filled;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: 48,
          child: Center(
            child: Container(
              width: filled ? 48 : 40,
              height: filled ? 48 : 40,
              decoration: BoxDecoration(
                color: selected
                    ? scheme.secondaryContainer
                    : filled
                    ? oskKeyColor(scheme)
                    : null,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                icon,
                size: icon == Symbols.gridViewFilled ? 36 : 28,
                color: selected
                    ? scheme.onSecondaryContainer
                    : filled || icon == Symbols.gridViewFilled
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tray's frame: [child] over a row with the way back to the letters at
/// its start and [trailing] at its end.
class OskTrayFrame extends StatelessWidget {
  const OskTrayFrame({
    required this.typing,
    required this.child,
    this.trailing,
    super.key,
  });

  final OskTyping typing;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(child: child),
      const SizedBox(height: 6),
      SizedBox(
        height: 48,
        child: Row(
          children: [
            OskTrayKey(
              label: context.l10n.oskLetters,
              onTap: typing.close,
              child: Text(context.l10n.oskLettersKey),
            ),
            const Spacer(),
            ?trailing,
          ],
        ),
      ),
    ],
  );
}

/// A pill at the foot of a tray, drawn like the keyboard's own side keys.
class OskTrayKey extends StatefulWidget {
  const OskTrayKey({
    required this.label,
    required this.onTap,
    required this.child,
    this.repeats = false,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;

  /// Acts as the finger lands, and again and again while it stays.
  final bool repeats;

  @override
  State<OskTrayKey> createState() => _OskTrayKeyState();
}

class _OskTrayKeyState extends State<OskTrayKey> {
  Timer? _repeat;
  bool _pressed = false;

  void _down() {
    setState(() => _pressed = true);
    if (!widget.repeats) return;
    widget.onTap?.call();
    _repeat = Timer(const Duration(milliseconds: 400), () {
      _repeat = Timer.periodic(
        const Duration(milliseconds: 55),
        (_) => widget.onTap?.call(),
      );
    });
  }

  void _up() {
    _repeat?.cancel();
    if (mounted) setState(() => _pressed = false);
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final enabled = widget.onTap != null;
    final ink = enabled
        ? scheme.onSecondaryContainer
        : scheme.onSurface.withValues(alpha: 0.38);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _down() : null,
        onTapUp: enabled ? (_) => _up() : null,
        onTapCancel: enabled ? _up : null,
        onTap: enabled && !widget.repeats ? widget.onTap : () {},
        child: Container(
          height: 48,
          constraints: const BoxConstraints(minWidth: 76),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: !enabled
                ? scheme.onSurface.withValues(alpha: 0.1)
                : _pressed
                ? Color.lerp(
                    scheme.secondaryContainer,
                    scheme.onSecondaryContainer,
                    0.16,
                  )
                : scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(_pressed ? 14 : 24),
          ),
          child: IconTheme(
            data: IconThemeData(size: 24, color: ink),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: ink,
                fontSize: 17,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The delete key of a tray.
class OskTrayBackspace extends StatelessWidget {
  const OskTrayBackspace({required this.typing, super.key});

  final OskTyping typing;

  @override
  Widget build(BuildContext context) => OskTrayKey(
    label: context.l10n.oskBackspace,
    repeats: true,
    onTap: typing.backspace,
    child: const Icon(Symbols.backspace),
  );
}

/// A pill of the strip that does one thing: types a code, pastes, takes back.
class OskChip extends StatelessWidget {
  const OskChip({
    required this.icon,
    required this.label,
    required this.semantics,
    required this.onTap,
    this.detail,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final detail = this.detail;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
      ),
      child: Center(
        child: Semantics(
          button: true,
          label: semantics,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Container(
                  height: 46,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
                  decoration: BoxDecoration(
                    color: oskKeyColor(scheme),
                    borderRadius: BorderRadius.circular(23),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 20, color: scheme.onSurface),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (detail != null && detail.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface.withValues(alpha: 0.72),
                              fontSize: 14,
                              height: 1.2,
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
        ),
      ),
    );
  }
}
