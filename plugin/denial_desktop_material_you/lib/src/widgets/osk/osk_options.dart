import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../state/osk_fit.dart';
import '../google/google_look.dart';
import 'osk_tools.dart';

/// How the keyboard fits the hand. Everything changes under the finger, so
/// there is nothing to confirm.
class OskOptionsTray extends ConsumerWidget {
  const OskOptionsTray({required this.typing, super.key});

  final OskTyping typing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = ref.watch(oskFitProvider);
    final change = ref.read(oskFitProvider.notifier).change;
    final (vibrate, swipe) = ref.watch(
      shellSettingsProvider.select(
        (settings) =>
            (settings.sound.keyboardVibration, settings.sound.swipeVibration),
      ),
    );
    final settings = ref.read(shellSettingsProvider.notifier);
    final view = MediaQuery.sizeOf(context);
    return OskTrayFrame(
      typing: typing,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // The four lines show whole where they can.
          final height = (constraints.maxHeight / 4).clamp(48.0, 56.0);
          return SingleChildScrollView(
            child: Column(
              children: [
                // Only the upright board has a size and a hand.
                if (view.width <= view.height) ...[
                  _Choice(
                    height: height,
                    icon: Icons.height_rounded,
                    label: 'Height',
                    options: const ['Short', 'Regular', 'Tall', 'Tallest'],
                    selected: fit.size.index,
                    onSelected: (index) =>
                        change(fit.copyWith(size: OskSize.values[index])),
                  ),
                  _Choice(
                    height: height,
                    icon: Icons.back_hand_outlined,
                    label: 'Hand',
                    options: const ['Both', 'Left', 'Right'],
                    selected: fit.hand.index,
                    onSelected: (index) =>
                        change(fit.copyWith(hand: OskHand.values[index])),
                  ),
                  _Choice(
                    height: height,
                    icon: Icons.pin_outlined,
                    label: 'Number row',
                    options: const ['Off', 'On'],
                    selected: fit.numberRow ? 1 : 0,
                    onSelected: (index) =>
                        change(fit.copyWith(numberRow: index == 1)),
                  ),
                ],
                _Choice(
                  height: height,
                  icon: Icons.vibration_rounded,
                  label: 'Vibration',
                  options: const ['Off', 'Keys', 'Keys and swipes'],
                  selected: !vibrate
                      ? 0
                      : swipe
                      ? 2
                      : 1,
                  onSelected: (index) {
                    settings
                      ..setKeyboardVibration(index > 0)
                      ..setSwipeVibration(index == 2);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// A line with its choices side by side, the current one filled.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.height,
    required this.icon,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final double height;
  final IconData icon;
  final String label;
  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          const SizedBox(width: 8),
          Icon(icon, size: 22, color: scheme.onSurfaceVariant),
          const SizedBox(width: 12),
          SizedBox(
            width: 98,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 16,
                height: 1.2,
              ),
            ),
          ),
          for (final (index, option) in options.indexed)
            Expanded(
              // A long name takes the room of a short one.
              flex: option.length + 6,
              child: Semantics(
                button: true,
                selected: index == selected,
                label: '$label, $option',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(index),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 0, 4),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: index == selected
                            ? scheme.primary
                            : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(
                          index == selected ? 22 : 12,
                        ),
                      ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              option,
                              softWrap: false,
                              style: TextStyle(
                                color: index == selected
                                    ? scheme.onPrimary
                                    : scheme.onSurface,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
