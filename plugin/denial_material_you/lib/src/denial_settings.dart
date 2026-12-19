import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings_id.dart';

export 'settings_id.dart';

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
