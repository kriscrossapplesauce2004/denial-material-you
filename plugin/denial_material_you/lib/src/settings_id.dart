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
