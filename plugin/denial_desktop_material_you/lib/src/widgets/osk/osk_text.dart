import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/osk_typing.dart';
import '../symbols.dart';
import 'osk_brain.dart';
import 'osk_options.dart';
import 'osk_tools.dart';

/// What the keyboard makes of the words typed on it.
class OskTextTray extends ConsumerStatefulWidget {
  const OskTextTray({required this.typing, super.key});

  final OskTyping typing;

  @override
  ConsumerState<OskTextTray> createState() => _OskTextTrayState();
}

class _OskTextTrayState extends ConsumerState<OskTextTray> {
  /// Forgetting takes a second tap.
  bool _asking = false;
  bool _forgot = false;

  void _forget() {
    if (_asking) {
      ref.read(oskBrainProvider(ref.read(denialBridgeProvider))).forget();
    }
    setState(() {
      _forgot = _asking;
      _asking = !_asking;
    });
  }

  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(oskTypingProvider);
    final change = ref.read(oskTypingProvider.notifier).change;
    final corrects = ref.watch(
      shellSettingsProvider.select((settings) => settings.osk.autocorrect),
    );
    final autocorrect =
        habits.autocorrect ??
        (corrects ? OskAutocorrect.normal : OskAutocorrect.off);
    return OskTrayFrame(
      typing: widget.typing,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = (constraints.maxHeight / 4).clamp(48.0, 56.0);
          OskChoice onOff(
            IconData icon,
            String label,
            bool on,
            OskTypingHabits Function(bool on) habits,
          ) => OskChoice(
            height: height,
            icon: icon,
            label: label,
            options: const ['Off', 'On'],
            selected: on ? 1 : 0,
            onSelected: (index) => change(habits(index == 1)),
          );
          return SingleChildScrollView(
            child: Column(
              children: [
                OskChoice(
                  height: height,
                  icon: Symbols.spellcheck,
                  label: 'Autocorrect',
                  options: const ['Off', 'Gentle', 'Normal', 'Strong'],
                  selected: autocorrect.index,
                  onSelected: (index) => change(
                    habits.copyWith(autocorrect: OskAutocorrect.values[index]),
                  ),
                ),
                onOff(
                  Symbols.textFields,
                  'Next word',
                  habits.nextWords,
                  (on) => habits.copyWith(nextWords: on),
                ),
                onOff(
                  Symbols.touchApp,
                  'Smart touch',
                  habits.likelyKeys,
                  (on) => habits.copyWith(likelyKeys: on),
                ),
                OskChoice(
                  height: height,
                  icon: Symbols.history,
                  label: 'Learn words',
                  options: [
                    'Off',
                    'On',
                    if (_asking)
                      'Tap to confirm'
                    else if (_forgot)
                      'Forgotten'
                    else
                      'Forget all',
                  ],
                  selected: habits.learns ? 1 : 0,
                  onSelected: (index) {
                    if (index == 2) return _forget();
                    change(habits.copyWith(learns: index == 1));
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
