import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Denial's own Settings application: its desktop entry and Wayland app id.
const denialSettingsAppId = 'org.denialwm.Settings';

/// True for Denial Settings' launch or window id, with or without `.desktop`.
bool isDenialSettingsId(String id) {
  var value = id.trim().toLowerCase();
  // Launcher ids carry their source: `desktop:org.denialwm.Settings`.
  for (final prefix in const ['desktop:', 'local:']) {
    if (value.startsWith(prefix)) value = value.substring(prefix.length);
  }
  const target = 'org.denialwm.settings';
  return value == target || value == '$target.desktop';
}

/// Opens Denial Settings. Falls back to the host dashboard only when Denial
/// Settings is not installed, never to another program called "Settings".
void openDenialSettings(
  WidgetRef ref,
  ShellServices services, {
  int? monitorId,
}) {
  for (final app in ref.read(services.applications)) {
    if (isDenialSettingsId(app.appId) || isDenialSettingsId(app.id)) {
      unawaited(services.launchApplication(app.id, monitorId: monitorId));
      return;
    }
  }
  services.openDashboard();
}
