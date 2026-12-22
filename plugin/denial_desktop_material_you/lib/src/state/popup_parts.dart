import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/popups.dart';

import '../widgets/shade/shade_page.dart' show shadePageBarrier;
import 'phone_desk.dart';
import 'reference_shell_profile.dart';

/// Whether this popup is a page of the phone's shade: it has no surface of
/// its own and may show only where the shade does.
bool isShadePage(ManagedShellPopup surface) =>
    surface.barrierColor == shadePageBarrier;

/// The part each managed popup is shown in: the one in use when it opened.
/// One controller holds the popups of the whole session, so without this both
/// the phone and the desk would draw every one of them, answer it twice and
/// take each other's input.
final popupPartsProvider = NotifierProvider<PopupParts, Map<int, ShellPart>>(
  PopupParts.new,
);

class PopupParts extends Notifier<Map<int, ShellPart>> {
  @override
  Map<int, ShellPart> build() {
    ref.listen(shellPopupControllerProvider, (_, surfaces) => _follow(surfaces));
    ref.listen(phoneDeskProvider.select((split) => split != null), (_, docked) {
      if (docked) return;
      // The desk went, and what was open on it with it.
      final popups = ref.read(shellPopupControllerProvider.notifier);
      for (final MapEntry(:key, :value) in state.entries.toList()) {
        if (value == ShellPart.desk) popups.completeClose(key);
      }
    });
    ref.listen(effectiveShellPresentationProvider, (_, next) {
      if (next == ReferenceShellProfile.mobile) return;
      // The desktop has no shade for its pages to lie on.
      final popups = ref.read(shellPopupControllerProvider.notifier);
      for (final surface in ref.read(shellPopupControllerProvider)) {
        if (isShadePage(surface)) popups.completeClose(surface.id);
      }
    });
    return {
      for (final surface in ref.read(shellPopupControllerProvider))
        surface.id: ShellPart.phone,
    };
  }

  void _follow(List<ManagedShellPopup> surfaces) {
    state = {
      for (final surface in surfaces)
        surface.id: state[surface.id] ?? _partFor(surface),
    };
  }

  ShellPart _partFor(ManagedShellPopup surface) =>
      ref.read(phoneDeskProvider) == null ||
          isShadePage(surface) ||
          // The power button is on the phone.
          surface.keyName == 'mobile-power-menu'
      ? ShellPart.phone
      : ref.read(activeShellPartProvider);
}

/// The interactions one part routes its input by: all but the popups open in
/// the other part.
final partInteractionsProvider =
    Provider.family<ShellInteractionSnapshot, ShellPart>((ref, part) {
      final all = ref.watch(shellInteractionRegistryProvider);
      if (part == ShellPart.whole) return all;
      final parts = ref.watch(popupPartsProvider);
      if (parts.values.every((other) => other == part)) return all;
      return ShellInteractionSnapshot({
        for (final MapEntry(:key, :value) in all.surfaces.entries)
          if ((parts[key] ?? part) == part) key: value,
      });
    });
