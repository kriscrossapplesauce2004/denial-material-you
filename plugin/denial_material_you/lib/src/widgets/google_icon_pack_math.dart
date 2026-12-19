/// Pure-Dart matcher mapping Linux / Freedesktop / Denial app IDs to cohesive
/// Google / Android adaptive icon roles.
library;

/// Canonical Google / Android adaptive icon roles shipped by the built-in pack.
enum GoogleIconRole {
  chrome,
  settings,
  files,
  terminal,
  photos,
  calendar,
  clock,
  calculator,
  notes,
  docs,
  sheets,
  slides,
  store,
  video,
  music,
  audioMixer,
  camera,
  screenshot,
  recorder,
  messages,
  phone,
  contacts,
  mail,
  maps,
  drive,
  meet,
  systemMonitor,
  disks,
  archive,
  security,
  update,
  games,
  developer,
}

/// Strips UI surface prefixes (`shelf:`, `notif-`, `hist-`, `cap-`) and
/// `.desktop` suffixes so one lookup covers launcher, dock, notifications,
/// and window title bars.
String normalizeGoogleIconKey(String rawId) {
  var s = rawId.trim().toLowerCase();
  for (final prefix in const ['shelf:', 'notif-', 'hist-', 'cap-']) {
    if (s.startsWith(prefix)) {
      s = s.substring(prefix.length);
      break;
    }
  }
  if (s.startsWith('waydroid.')) {
    s = s.substring('waydroid.'.length);
  }
  if (s.endsWith('.desktop')) {
    s = s.substring(0, s.length - '.desktop'.length);
  }
  return s.trim();
}

/// Exact normalized ID matches checked before substring heuristics.
const Map<String, GoogleIconRole> _exactMatches = <String, GoogleIconRole>{
  // Browser (real flat Googlebook OS Chrome)
  'google-chrome': GoogleIconRole.chrome,
  'com.google.chrome': GoogleIconRole.chrome,
  'google-chrome-stable': GoogleIconRole.chrome,
  'chromium': GoogleIconRole.chrome,
  'dev.opal.browser': GoogleIconRole.chrome,

  // Settings
  'org.denialwm.settings': GoogleIconRole.settings,
  'org.denialwm.welcome': GoogleIconRole.settings,
  'denial-settings': GoogleIconRole.settings,
  'systemsettings': GoogleIconRole.settings,
  'preferences-system': GoogleIconRole.settings,
  'preferences-desktop': GoogleIconRole.settings,
  'org.xfce.settings.manager': GoogleIconRole.settings,
  'nwg-look': GoogleIconRole.settings,
  'kvantummanager': GoogleIconRole.settings,
  'kvantum': GoogleIconRole.settings,
  'breezestyleconfig': GoogleIconRole.settings,
  'darklystyleconfig': GoogleIconRole.settings,
  'com.android.settings': GoogleIconRole.settings,

  // Files
  'org.kde.dolphin': GoogleIconRole.files,
  'dolphin': GoogleIconRole.files,
  'org.gnome.nautilus': GoogleIconRole.files,
  'nautilus': GoogleIconRole.files,
  'org.xfce.thunar': GoogleIconRole.files,
  'org.xfce.filemanager': GoogleIconRole.files,
  'thunar': GoogleIconRole.files,
  'pcmanfm': GoogleIconRole.files,
  'pcmanfm-qt': GoogleIconRole.files,
  'nemo': GoogleIconRole.files,
  'caja': GoogleIconRole.files,
  'dev.opal.files': GoogleIconRole.files,
  'system-file-manager': GoogleIconRole.files,
  'com.android.documentsui': GoogleIconRole.files,

  // Terminal
  'kitty': GoogleIconRole.terminal,
  'alacritty': GoogleIconRole.terminal,
  'com.mitchellh.ghostty': GoogleIconRole.terminal,
  'ghostty': GoogleIconRole.terminal,
  'foot': GoogleIconRole.terminal,
  'footclient': GoogleIconRole.terminal,
  'foot-server': GoogleIconRole.terminal,
  'org.kde.konsole': GoogleIconRole.terminal,
  'konsole': GoogleIconRole.terminal,
  'org.gnome.terminal': GoogleIconRole.terminal,
  'org.wezfurlong.wezterm': GoogleIconRole.terminal,
  'wezterm': GoogleIconRole.terminal,
  'org.xfce.terminal': GoogleIconRole.terminal,
  'org.xfce.terminalemulator': GoogleIconRole.terminal,
  'dev.opal.terminal': GoogleIconRole.terminal,
  'utilities-terminal': GoogleIconRole.terminal,

  // Photos & Image Viewers
  'org.kde.gwenview': GoogleIconRole.photos,
  'gwenview': GoogleIconRole.photos,
  'gwenview-2': GoogleIconRole.photos,
  'dev.opal.photos': GoogleIconRole.photos,
  'org.gnome.loupe': GoogleIconRole.photos,
  'org.gnome.eog': GoogleIconRole.photos,
  'imv': GoogleIconRole.photos,
  'feh': GoogleIconRole.photos,
  'com.android.gallery3d': GoogleIconRole.photos,

  // Calendar
  'com.danklinux.dankcalendar': GoogleIconRole.calendar,
  'org.gnome.calendar': GoogleIconRole.calendar,
  'org.kde.korganizer': GoogleIconRole.calendar,
  'org.kde.merkuro.calendar': GoogleIconRole.calendar,
  'org.lineageos.etar': GoogleIconRole.calendar,

  // Clock
  'org.kde.kclock': GoogleIconRole.clock,
  'kclock': GoogleIconRole.clock,
  'org.gnome.clocks': GoogleIconRole.clock,
  'com.android.deskclock': GoogleIconRole.clock,
  'chronometer': GoogleIconRole.clock,

  // Calculator
  'accessories-calculator': GoogleIconRole.calculator,
  'org.kde.kcalc': GoogleIconRole.calculator,
  'kcalc': GoogleIconRole.calculator,
  'org.gnome.calculator': GoogleIconRole.calculator,
  'qalculate-gtk': GoogleIconRole.calculator,
  'qalculate-qt': GoogleIconRole.calculator,
  'galculator': GoogleIconRole.calculator,
  'com.android.calculator2': GoogleIconRole.calculator,

  // Notes / Keep
  'dev.duxlabs.shell.notepad': GoogleIconRole.notes,
  'org.kde.knotes': GoogleIconRole.notes,
  'gnote': GoogleIconRole.notes,
  'simplenote': GoogleIconRole.notes,

  // Text Editors / Docs
  'org.kde.kate': GoogleIconRole.docs,
  'kate': GoogleIconRole.docs,
  'org.kde.kwrite': GoogleIconRole.docs,
  'kwrite': GoogleIconRole.docs,
  'dev.opal.texteditor': GoogleIconRole.docs,
  'org.gnome.texteditor': GoogleIconRole.docs,
  'org.gnome.gedit': GoogleIconRole.docs,
  'micro': GoogleIconRole.docs,
  'gvim': GoogleIconRole.docs,
  'mousepad': GoogleIconRole.docs,
  'libreoffice-writer': GoogleIconRole.docs,

  // Spreadsheets & Presentations
  'libreoffice-calc': GoogleIconRole.sheets,
  'gnumeric': GoogleIconRole.sheets,
  'libreoffice-impress': GoogleIconRole.slides,

  // App Stores / Software Centers
  'io.github.kolunmi.bazaar': GoogleIconRole.store,
  'org.kde.discover': GoogleIconRole.store,
  'plasmadiscover': GoogleIconRole.store,
  'org.orbit.flatpakstore': GoogleIconRole.store,
  'org.gnome.software': GoogleIconRole.store,
  'pamac-manager': GoogleIconRole.store,
  'octopi': GoogleIconRole.store,
  'cachyos-pi': GoogleIconRole.store,
  'com.android.vending': GoogleIconRole.store,
  'com.aurora.store': GoogleIconRole.store,

  // Video & Media Players
  'mpv': GoogleIconRole.video,
  'vlc': GoogleIconRole.video,
  'org.kde.haruna': GoogleIconRole.video,
  'haruna': GoogleIconRole.video,
  'dev.opal.media': GoogleIconRole.video,
  'io.github.celluloid_player.celluloid': GoogleIconRole.video,
  'org.gnome.totem': GoogleIconRole.video,
  'org.kde.dragonplayer': GoogleIconRole.video,

  // Music
  'kew': GoogleIconRole.music,
  'org.kde.elisa': GoogleIconRole.music,
  'org.gnome.rhythmbox3': GoogleIconRole.music,
  'io.bassi.amberol': GoogleIconRole.music,
  'org.strawberrymusicplayer.strawberry': GoogleIconRole.music,
  'audacious': GoogleIconRole.music,
  'org.lineageos.eleven': GoogleIconRole.music,

  // Audio Mixer / Sound
  'org.pulseaudio.pavucontrol': GoogleIconRole.audioMixer,
  'pavucontrol': GoogleIconRole.audioMixer,
  'pavucontrol-qt': GoogleIconRole.audioMixer,
  'com.github.wwmm.easyeffects': GoogleIconRole.audioMixer,
  'org.rncbc.qpwgraph': GoogleIconRole.audioMixer,
  'multimedia-volume-control': GoogleIconRole.audioMixer,

  // Camera
  'org.lineageos.aperture': GoogleIconRole.camera,
  'org.gnome.snapshot': GoogleIconRole.camera,
  'org.gnome.cheese': GoogleIconRole.camera,
  'org.kde.kamoso': GoogleIconRole.camera,
  'qv4l2': GoogleIconRole.camera,
  'qvidcap': GoogleIconRole.camera,

  // Screenshot
  'org.kde.spectacle': GoogleIconRole.screenshot,
  'spectacle': GoogleIconRole.screenshot,
  'swappy': GoogleIconRole.screenshot,
  'org.flameshot.flameshot': GoogleIconRole.screenshot,
  'flameshot': GoogleIconRole.screenshot,

  // Audio Recorder
  'org.lineageos.recorder': GoogleIconRole.recorder,
  'org.gnome.soundrecorder': GoogleIconRole.recorder,
  're.fossplant.songrec': GoogleIconRole.recorder,

  // Messages
  'com.google.android.apps.messaging': GoogleIconRole.messages,
  'org.denialwm.messages': GoogleIconRole.messages,

  // Phone / Device Link
  'org.denialwm.calls': GoogleIconRole.phone,
  'org.kde.kdeconnect.app': GoogleIconRole.phone,
  'org.kde.kdeconnect.sms': GoogleIconRole.messages,
  'kdeconnect': GoogleIconRole.phone,
  'dev.smartconnect.linux': GoogleIconRole.phone,
  'dev.smartconnect.display': GoogleIconRole.phone,
  'scrcpy': GoogleIconRole.phone,
  'phone': GoogleIconRole.phone,

  // Contacts
  'com.google.android.contacts': GoogleIconRole.contacts,
  'org.kde.kaddressbook': GoogleIconRole.contacts,
  'org.gnome.contacts': GoogleIconRole.contacts,

  // Mail
  'org.mozilla.thunderbird': GoogleIconRole.mail,
  'thunderbird': GoogleIconRole.mail,
  'org.kde.kmail2': GoogleIconRole.mail,
  'org.gnome.geary': GoogleIconRole.mail,
  'org.xfce.mailreader': GoogleIconRole.mail,

  // Maps
  'org.gnome.maps': GoogleIconRole.maps,
  'org.kde.marble': GoogleIconRole.maps,
  'cartes': GoogleIconRole.maps,
  'google-maps-geo-handler': GoogleIconRole.maps,

  // System Monitor
  'btop': GoogleIconRole.systemMonitor,
  'htop': GoogleIconRole.systemMonitor,
  'nvtop': GoogleIconRole.systemMonitor,
  'org.kde.plasma-systemmonitor': GoogleIconRole.systemMonitor,
  'io.missioncenter.missioncenter': GoogleIconRole.systemMonitor,
  'net.nokyan.resources': GoogleIconRole.systemMonitor,
  'utilities-system-monitor': GoogleIconRole.systemMonitor,
  'org.kde.filelight': GoogleIconRole.systemMonitor,
  'filelight': GoogleIconRole.systemMonitor,
  'hwinfo': GoogleIconRole.systemMonitor,

  // Disks & Storage
  'org.gnome.diskutility': GoogleIconRole.disks,
  'org.kde.partitionmanager': GoogleIconRole.disks,
  'partitionmanager': GoogleIconRole.disks,
  'gparted': GoogleIconRole.disks,
  'btrfs-assistant': GoogleIconRole.disks,
  'gnome-disk-image-writer': GoogleIconRole.disks,
  'gnome-disk-image-mounter': GoogleIconRole.disks,

  // Archive Manager
  'org.kde.ark': GoogleIconRole.archive,
  'ark': GoogleIconRole.archive,
  'org.gnome.fileroller': GoogleIconRole.archive,
  'xarchiver': GoogleIconRole.archive,

  // Security & Passwords
  'org.kde.kwalletmanager5': GoogleIconRole.security,
  'kwalletmanager': GoogleIconRole.security,
  'gcr-viewer': GoogleIconRole.security,
  'gcr-prompter': GoogleIconRole.security,
  'org.freedesktop.malcontentcontrol': GoogleIconRole.security,

  // System Updates
  'arch-update': GoogleIconRole.update,
  'arch-update-tray': GoogleIconRole.update,
  'org.cachyos.kernelmanager': GoogleIconRole.update,
  'org.cachyos.scx-manager': GoogleIconRole.update,
  'system-software-update': GoogleIconRole.update,

  // Games & Launchers
  'org.prismlauncher.prismlauncher': GoogleIconRole.games,
  'prismlauncher': GoogleIconRole.games,
  'net.lutris.lutris': GoogleIconRole.games,
  'com.heroicgameslauncher.hgl': GoogleIconRole.games,

  // Dev Tools
  'org.gnome.meld': GoogleIconRole.developer,
  'cmake-gui': GoogleIconRole.developer,
  'qdbusviewer': GoogleIconRole.developer,
  'designer': GoogleIconRole.developer,
  'linguist': GoogleIconRole.developer,
  'assistant': GoogleIconRole.developer,
  'waydroid': GoogleIconRole.developer,
};

/// Apps whose iconic third-party brand marks should always stay intact.
const Set<String> _preserveThirdPartyTokens = <String>{
  'firefox',
  'brave',
  'vivaldi',
  'zen',
  'discord',
  'equibop',
  'vesktop',
  'spotify',
  'steam',
  'blender',
  'obsproject',
  'code',
  'vscode',
  'zed',
  'claude',
  'chatgpt',
  'obsidian',
  'anki',
  'godot',
  'kicad',
  'freecad',
  'gimp',
  'inkscape',
  'krita',
  'lmms',
  'telegram',
  'slack',
  'zoom',
};

/// Resolves [rawId] to a [GoogleIconRole], or `null` when the app should keep
/// its original icon (e.g. Chrome, Discord, Steam, Spotify, VS Code, Zed).
GoogleIconRole? matchGoogleIconRole(String rawId) {
  final id = normalizeGoogleIconKey(rawId);
  if (id.isEmpty) return null;

  final exact = _exactMatches[id];
  if (exact != null) return exact;

  // Preserve distinctive 3rd-party brands unless explicitly mapped above.
  for (final brand in _preserveThirdPartyTokens) {
    if (id.contains(brand)) return null;
  }

  // Fallback heuristics for generic / desktop-environment utilities.
  if (id.startsWith('kcm_') ||
      id.startsWith('preferences-') ||
      id.contains('settings')) {
    return GoogleIconRole.settings;
  }
  if (id.contains('terminal') || id.contains('console')) {
    return GoogleIconRole.terminal;
  }
  if (id.contains('filemanager') ||
      id.contains('file-manager') ||
      id.endsWith('.files')) {
    return GoogleIconRole.files;
  }
  if (id.contains('calculator') || id.endsWith('calc')) {
    return GoogleIconRole.calculator;
  }
  if (id.contains('calendar')) return GoogleIconRole.calendar;
  if (id.contains('clock')) return GoogleIconRole.clock;
  if (id.contains('camera')) return GoogleIconRole.camera;
  if (id.contains('screenshot') || id.contains('spectacle')) {
    return GoogleIconRole.screenshot;
  }
  if (id.contains('pavucontrol') || id.contains('volume-control')) {
    return GoogleIconRole.audioMixer;
  }
  if (id.contains('system-monitor') || id.contains('systemmonitor')) {
    return GoogleIconRole.systemMonitor;
  }
  if (id.contains('diskutility') || id.contains('partitionmanager')) {
    return GoogleIconRole.disks;
  }
  if (id.contains('mailreader') || id.endsWith('mail')) {
    return GoogleIconRole.mail;
  }
  if (id.contains('contacts') || id.contains('addressbook')) {
    return GoogleIconRole.contacts;
  }
  if (id.contains('software-update') || id.contains('arch-update')) {
    return GoogleIconRole.update;
  }
  return null;
}
