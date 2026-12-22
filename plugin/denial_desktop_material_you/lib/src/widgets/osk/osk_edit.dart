import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../google/google_look.dart';
import 'osk_tools.dart';

/// The cursor and the clipboard under the thumbs: arrows by letter, word and
/// line, and what is done with a selection.
class OskEditTray extends StatelessWidget {
  const OskEditTray({required this.typing, super.key});

  final OskTyping typing;

  @override
  Widget build(BuildContext context) {
    // A terminal keeps plain Ctrl+C for itself: a capital is the letter with
    // Shift, which it copies and pastes with.
    String letter(String key) => typing.terminal ? key.toUpperCase() : key;
    _EditKey key(
      IconData icon,
      String label,
      String name, {
      bool ctrl = false,
      bool repeats = false,
    }) => _EditKey(
      icon: icon,
      label: label,
      repeats: repeats,
      onTap: () => typing.key(name, ctrl: ctrl),
    );
    _EditKey action(IconData icon, String label, String name) => _EditKey(
      icon: icon,
      label: label,
      text: label,
      onTap: () => typing.key(name, ctrl: true),
    );
    Widget row(List<Widget> keys) => Expanded(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, key) in keys.indexed) ...[
            if (index > 0) const SizedBox(width: 6),
            Expanded(child: key),
          ],
        ],
      ),
    );
    const gap = SizedBox(height: 6);
    return OskTrayFrame(
      typing: typing,
      trailing: OskTrayBackspace(typing: typing),
      child: Column(
        children: [
          row([
            key(Icons.first_page_rounded, 'Start of line', 'Home'),
            key(Icons.keyboard_arrow_up_rounded, 'Up', 'Up', repeats: true),
            key(Icons.last_page_rounded, 'End of line', 'End'),
          ]),
          gap,
          row([
            key(
              Icons.keyboard_double_arrow_left_rounded,
              'Word left',
              'Left',
              ctrl: true,
              repeats: true,
            ),
            key(
              Icons.keyboard_arrow_left_rounded,
              'Left',
              'Left',
              repeats: true,
            ),
            key(
              Icons.keyboard_arrow_down_rounded,
              'Down',
              'Down',
              repeats: true,
            ),
            key(
              Icons.keyboard_arrow_right_rounded,
              'Right',
              'Right',
              repeats: true,
            ),
            key(
              Icons.keyboard_double_arrow_right_rounded,
              'Word right',
              'Right',
              ctrl: true,
              repeats: true,
            ),
          ]),
          gap,
          row([
            // A terminal has nothing to select, cut or undo.
            if (!typing.terminal) ...[
              action(Icons.select_all_rounded, 'Select all', 'a'),
              action(Icons.content_cut_rounded, 'Cut', 'x'),
            ],
            action(Icons.content_copy_rounded, 'Copy', letter('c')),
            action(Icons.content_paste_rounded, 'Paste', letter('v')),
            if (!typing.terminal) ...[
              action(Icons.undo_rounded, 'Undo', 'z'),
              action(Icons.redo_rounded, 'Redo', 'Z'),
            ],
          ]),
        ],
      ),
    );
  }
}

class _EditKey extends StatefulWidget {
  const _EditKey({
    required this.icon,
    required this.label,
    required this.onTap,
    this.text,
    this.repeats = false,
  });

  final IconData icon;
  final String label;
  final String? text;
  final VoidCallback onTap;
  final bool repeats;

  @override
  State<_EditKey> createState() => _EditKeyState();
}

class _EditKeyState extends State<_EditKey> {
  bool _held = false;
  int _hold = 0;

  Future<void> _down() async {
    setState(() => _held = true);
    if (!widget.repeats) return;
    final hold = ++_hold;
    widget.onTap();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    while (mounted && _held && hold == _hold) {
      widget.onTap();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
  }

  void _up() {
    if (mounted) setState(() => _held = false);
  }

  @override
  void dispose() {
    _held = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final text = widget.text;
    final light = scheme.brightness == Brightness.light;
    final ink = text == null ? scheme.onSurface : scheme.onSecondaryContainer;
    final color = text != null
        ? scheme.secondaryContainer
        : light
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerHighest;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _down(),
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: widget.repeats ? null : widget.onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _held ? Color.lerp(color, ink, 0.18) : color,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, size: text == null ? 28 : 24, color: ink),
                    if (text != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        text,
                        softWrap: false,
                        style: TextStyle(
                          color: ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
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
    );
  }
}
