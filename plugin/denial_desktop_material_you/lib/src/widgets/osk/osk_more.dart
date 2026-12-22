import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/osk_fit.dart';
import '../google/google_look.dart';
import '../symbols.dart';
import 'osk_tools.dart';

/// What the strip has no room for: a page of pills, two to a line. Those with
/// an arrow open a tray, the others turn something on or off.
class OskMoreTray extends ConsumerWidget {
  const OskMoreTray({required this.typing, super.key});

  final OskTyping typing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = ref.watch(oskFitProvider);
    final change = ref.read(oskFitProvider.notifier).change;
    final vibrate = ref.watch(
      shellSettingsProvider.select(
        (settings) => settings.sound.keyboardVibration,
      ),
    );
    final view = MediaQuery.sizeOf(context);
    // Only the upright board has a size and a hand.
    final upright = view.width <= view.height;
    final oneHand = fit.hand != OskHand.both;
    final pills = [
      _Pill(
        icon: Symbols.textFields,
        label: 'Text editing',
        onTap: () => typing.show(OskTray.edit),
      ),
      _Pill(
        icon: upright ? Symbols.height : Symbols.settings,
        label: upright ? 'Resize' : 'Settings',
        onTap: () => typing.show(OskTray.options),
      ),
      if (upright) ...[
        _Pill(
          icon: Symbols.backHand,
          label: 'One-handed',
          on: oneHand,
          onTap: () {
            change(fit.copyWith(hand: oneHand ? OskHand.both : OskHand.right));
            typing.close();
          },
        ),
        _Pill(
          icon: Symbols.pin,
          label: 'Number row',
          on: fit.numberRow,
          onTap: () {
            change(fit.copyWith(numberRow: !fit.numberRow));
            typing.close();
          },
        ),
      ],
      _Pill(
        icon: Symbols.contentPaste,
        label: 'Clipboard',
        onTap: () => typing.show(OskTray.clipboard),
      ),
      _Pill(
        icon: Symbols.mobileVibrate,
        label: 'Vibration',
        on: vibrate,
        onTap: () => ref
            .read(shellSettingsProvider.notifier)
            .setKeyboardVibration(!vibrate),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final lines = (pills.length / 2).ceil();
        final height = ((constraints.maxHeight - 16) / lines - 10)
            .clamp(48.0, 64.0)
            .toDouble();
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var line = 0; line < lines; line++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: SizedBox(
                        height: height,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: pills[line * 2]),
                            const SizedBox(width: 10),
                            Expanded(
                              child: line * 2 + 1 < pills.length
                                  ? pills[line * 2 + 1]
                                  : const SizedBox(),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Pill extends StatefulWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Whether what it switches is on; null where it opens a tray.
  final bool? on;

  @override
  State<_Pill> createState() => _PillState();
}

class _PillState extends State<_Pill> {
  bool _held = false;

  void _hold(bool held) => setState(() => _held = held);

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final on = widget.on ?? false;
    final color = on
        ? scheme.secondaryContainer
        : scheme.brightness == Brightness.light
        ? scheme.surfaceContainerLowest
        : scheme.surfaceContainerHighest;
    final ink = on ? scheme.onSecondaryContainer : scheme.onSurface;
    return Semantics(
      button: true,
      toggled: widget.on,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _hold(true),
        onTapUp: (_) => _hold(false),
        onTapCancel: () => _hold(false),
        onTap: widget.onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _held ? Color.lerp(color, ink, 0.18) : color,
            borderRadius: BorderRadius.circular(32),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 14, 0),
            child: Row(
              children: [
                Icon(Symbols.when(widget.icon, on: on), size: 24, color: ink),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                  ),
                ),
                if (widget.on == null)
                  Icon(Symbols.chevronRight, size: 22, color: ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
