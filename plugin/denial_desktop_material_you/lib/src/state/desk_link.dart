import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'desk_session.dart';
import 'phone_desk.dart';
import 'reference_shell_presentation.dart';
import 'reference_shell_profile.dart';

/// Lets a plugin's taskbar ask about the phone beside it, over a message
/// channel inside this process: plugins cannot import this one.
///
/// Every message is answered with what holds after it.
///  * `null` only asks.
///  * `{"do": "trackpad"}` opens or closes the phone's trackpad.
///  * `{"do": "phone-view"}` goes from the desktop on a phone's own screen
///    back to the phone.
const String deskLinkChannel = 'denial/phone';

final deskLinkProvider = Provider<void>((ref) {
  bool canShowPhone() =>
      ref.read(referenceShellProfileProvider) == ReferenceShellProfile.mobile &&
      ref.read(referenceShellPresentationProvider) ==
          ReferenceShellProfile.desktop &&
      (ref.read(displayLayoutProvider)?.outputs.length ?? 0) == 1;

  Future<Object?> answer(Object? message) async {
    switch (message is Map ? message['do'] : null) {
      case 'trackpad':
        final session = ref.read(deskSessionProvider.notifier);
        ref.read(trackpadOpenProvider)
            ? session.closeTrackpad()
            : session.openTrackpad();
      case 'phone-view' when canShowPhone():
        ref.read(referenceShellPresentationProvider.notifier).toggle();
    }
    return {
      'monitor': ref.read(phoneDeskProvider)?.phone.monitorId,
      'trackpad': ref.read(trackpadOpenProvider),
      'phoneView': canShowPhone(),
    };
  }

  const channel = BasicMessageChannel<Object?>(
    deskLinkChannel,
    JSONMessageCodec(),
  );
  channel.setMessageHandler(answer);
  ref.onDispose(() => channel.setMessageHandler(null));
});
