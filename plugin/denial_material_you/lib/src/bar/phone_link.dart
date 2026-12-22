import 'dart:async';

import 'package:denial_flutter_sdk/models.dart' show DenialWindow;
import 'package:denial_flutter_sdk/state.dart'
    show denialBridgeProvider, displayLayoutProvider, shellControllerProvider;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

/// The phone this desktop runs from, as its shell describes it.
typedef PhoneLink = ({
  /// The phone's own screen while it stands beside this desktop.
  int? monitorId,
  bool trackpad,

  /// This desktop is on the phone's own screen and can turn back into it.
  bool phoneView,
});

/// Null without a phone. Phone mode answers on a message channel inside this
/// process; nothing else listens there.
final phoneLinkProvider = NotifierProvider<PhoneLinkController, PhoneLink?>(
  PhoneLinkController.new,
);

class PhoneLinkController extends Notifier<PhoneLink?> {
  static const channel = 'denial/phone';
  static const _codec = JSONMessageCodec();

  @override
  PhoneLink? build() {
    // Every plug and unplug changes the displays.
    ref.listen(displayLayoutProvider, (_, _) => refresh());
    Future.microtask(refresh);
    return null;
  }

  void refresh() => _send(null);

  /// Opens or closes the trackpad on the phone.
  void toggleTrackpad() => _send(const {'do': 'trackpad'});

  void showPhone() => _send(const {'do': 'phone-view'});

  void _send(Map<String, Object>? message) {
    if (!ref.mounted) return;
    final buffers = ServicesBinding.instance.channelBuffers
      // Unanswered questions replace each other without a complaint.
      ..allowOverflow(channel, true);
    buffers.push(channel, _codec.encodeMessage(message), (reply) {
      if (!ref.mounted) return;
      final said = _codec.decodeMessage(reply);
      state = said is! Map
          ? null
          : (
              monitorId: said['monitor'] as int?,
              trackpad: said['trackpad'] == true,
              phoneView: said['phoneView'] == true,
            );
    });
  }
}

/// The desktop's window a "send to phone" means: the one in front, or the
/// last one used.
DenialWindow? deskWindowInFront(Ref ref, int phone) {
  final shell = ref.watch(shellControllerProvider);
  final front = shell.foregroundWindow;
  if (front != null && front.isUserApp && front.monitorId != phone) {
    return front;
  }
  return shell.openAppWindows
      .where((window) => window.monitorId != phone && !window.minimized)
      .lastOrNull;
}

/// The phone's open apps, and the desktop's window in front.
final phoneAppsProvider =
    Provider.autoDispose<({List<DenialWindow> phone, DenialWindow? desk})>((
      ref,
    ) {
      final phone = ref.watch(
        phoneLinkProvider.select((link) => link?.monitorId),
      );
      if (phone == null) return (phone: const [], desk: null);
      final windows = ref.watch(
        shellControllerProvider.select((shell) => shell.openAppWindows),
      );
      return (
        phone: [
          for (final window in windows.reversed)
            if (window.monitorId == phone) window,
        ],
        desk: deskWindowInFront(ref, phone),
      );
    });

/// Takes a window to the other screen and in front there.
void moveWindowTo(
  T Function<T>(ProviderListenable<T>) read,
  DenialWindow window,
  int monitorId,
) => read(denialBridgeProvider).moveWindowToOutput(window, monitorId: monitorId);
