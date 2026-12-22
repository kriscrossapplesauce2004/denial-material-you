import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../state/desk_session.dart';
import '../../state/phone_desk.dart';
import '../../state/reference_shell_controller.dart';
import '../overview/overview_card_label.dart' show windowApplicationProvider;
import '../shade/shade_page.dart';

/// The desktop tile's page beside a monitor: everything about that monitor in
/// one place.
class MonitorPageBody extends ConsumerWidget {
  const MonitorPageBody({required this.onClose, super.key});

  /// Closes the page and the shade under it.
  final VoidCallback onClose;

  static const List<double> _sizes = [1, 1.25, 1.5, 2];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(deskSessionProvider);
    final controller = ref.read(deskSessionProvider.notifier);
    if (session.off case final off?) {
      return ShadePageRow(
        icon: Icons.desktop_windows_rounded,
        title: 'Turn ${off.name ?? 'the monitor'} back on',
        subtitle: 'Your desktop and its windows return to it',
        onTap: () {
          onClose();
          unawaited(controller.turnOn());
        },
      );
    }
    final scale = ref.watch(
      phoneDeskProvider.select((split) => split?.desks.first.scale),
    );
    final windows = ref.watch(
      referenceShellProvider.select((shell) => shell.desk.openAppWindows),
    );
    final natural = ref.watch(
      shellSettingsProvider.select((settings) => settings.inputDeck),
    );
    final sizes = [
      ..._sizes,
      if (scale != null && !_sizes.contains(scale)) scale,
    ]..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShadePageSwitch(
          title: 'Use phone as trackpad',
          note: 'Swipe up to get back to the phone',
          value: ref.watch(trackpadOpenProvider),
          onChanged: (open) {
            if (!open) {
              controller.closeTrackpad();
              return;
            }
            onClose();
            controller.openTrackpad();
          },
        ),
        const SizedBox(height: 6),
        ShadePageRow(
          icon: Icons.cable_rounded,
          title: 'Open by itself',
          subtitle: 'When this monitor connects and no app is open',
          value: session.trackpadOpensItself,
          onTap: () => unawaited(
            controller.setTrackpadOpensItself(!session.trackpadOpensItself),
          ),
        ),
        ShadePageRow(
          icon: Icons.swipe_vertical_rounded,
          title: context.l10n.inputDeckNaturalScroll,
          subtitle: context.l10n.inputDeckNaturalScrollDescription,
          value: natural.naturalScroll,
          onTap: () => ref
              .read(shellSettingsProvider.notifier)
              .setInputDeck(
                natural.copyWith(naturalScroll: !natural.naturalScroll),
              ),
        ),
        const ShadePageSection('Size on the monitor'),
        ShadePagePick<double>(
          choices: [
            for (final size in sizes) (size, '${(size * 100).round()}%'),
          ],
          value: scale,
          onChanged: (size) => unawaited(controller.setScale(size)),
        ),
        if (windows.isNotEmpty) const ShadePageSection('Bring to the phone'),
        for (final window in windows.reversed.take(4))
          _DeskWindowRow(window: window, onClose: onClose),
        const ShadePageSection('Monitor'),
        ShadePageRow(
          icon: Icons.desktop_access_disabled_rounded,
          title: 'Turn it off',
          subtitle: 'Just the phone, until you turn it back on',
          onTap: () {
            onClose();
            unawaited(controller.turnOff());
          },
        ),
      ],
    );
  }
}

class _DeskWindowRow extends ConsumerWidget {
  const _DeskWindowRow({required this.window, required this.onClose});

  final DenialWindow window;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = localizedWindowTitle(context, window);
    final name = ref.watch(windowApplicationProvider(window.appId)).name;
    return ShadePageRow(
      icon: Icons.install_mobile_rounded,
      title: name ?? title,
      subtitle: name == null || name == title ? null : title,
      onTap: () {
        onClose();
        ref.read(deskSessionProvider.notifier).closeTrackpad();
        ref.read(referenceShellProvider.notifier).sendToPhone(window);
      },
    );
  }
}
