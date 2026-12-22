import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/models.dart' show DisplayOutput;
import 'package:denial_flutter_sdk/popups.dart';

import '../desktop/settings_application.dart';
import '../state/phone_desk.dart';
import '../state/reference_shell_controller.dart';
import '../state/system_level_hud.dart';
import 'google/google_level_popup.dart';
import 'shade/volume_detail_surface.dart';

/// The phone's volume and brightness popups. Volume shows over everything,
/// the lock screen included. Brightness shows only where no slider for it is
/// on screen already: not over the shade or its dialogs, nor over Settings.
class MobileVolumeHud extends ConsumerWidget {
  const MobileVolumeHud({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final part = ShellPart.of(context);
    final locked = ref.watch(
      referenceShellProvider.select((state) => state.lockLayerVisible),
    );
    return GoogleLevelPopups(
      padding: MediaQuery.viewPaddingOf(context),
      accepts: (hud) {
        // Beside a desk, the level shows on the screen used last.
        if (part != ShellPart.whole &&
            ref.read(activeShellPartProvider) != part) {
          return false;
        }
        if (hud.kind == SystemLevelHudKind.audio) return true;
        final shell = ref.read(referenceShellProvider);
        final app = shell.foregroundWindow?.appId;
        return !shell.quickSettingsEngaged &&
            (app == null || !isDenialSettingsApplicationId(app)) &&
            _output(ref, part, hud) != null;
      },
      brightnessOutput: (hud) => _output(ref, part, hud),
      // Popups open beneath the lock screen.
      onVolumeSettings: locked
          ? null
          : () => ref
                .read(shellPopupControllerProvider.notifier)
                .show(
                  keyName: 'volume-details',
                  debugLabel: 'Volume details',
                  builder: (_, handle) =>
                      VolumeDetailSurface(onClose: handle.close),
                ),
    );
  }

  DisplayOutput? _output(
    WidgetRef ref,
    ShellPart part,
    SystemLevelHudState hud,
  ) => ref
      .read(sceneDisplayLayoutProvider(part))
      ?.outputs
      .where((output) => output.monitorId == hud.monitorId)
      .firstOrNull;
}
