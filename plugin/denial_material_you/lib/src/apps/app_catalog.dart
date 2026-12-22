import 'dart:async';
import 'dart:io';

import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/models.dart' show DenialWindow;
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import 'file_types.dart';

/// The installed apps with what their desktop entries say, by launch ID: the
/// one the launcher, the taskbar's pins and the desktop icons use.
final desktopAppsProvider = Provider<Map<String, DesktopApp>>((ref) {
  final grid = ref.watch(homeGridControllerProvider).value;
  return Map.unmodifiable({
    if (grid != null)
      for (final item in grid.catalog)
        if (item.app case final app?) desktopApplicationRecentId(app.id): app,
  });
});

/// The app a launch ID or a window's app ID stands for.
DesktopApp? findDesktopApp(
  Map<String, DesktopApp> apps,
  AppLauncherIds launcher,
  String id,
) {
  if (apps[id] case final app?) return app;
  final wanted = id.trim().toLowerCase();
  if (wanted.isEmpty) return null;
  for (final app in apps.values) {
    if (app.id.toLowerCase() == wanted) return app;
  }
  for (final app in apps.values) {
    if (launcher(app).any((other) => other.toLowerCase() == wanted)) return app;
  }
  return null;
}

/// The app IDs an app's windows may have.
typedef AppLauncherIds = List<String> Function(DesktopApp app);

/// The open windows of [app].
List<DenialWindow> windowsOfApp(
  DesktopApp app,
  AppLauncherIds launcher,
  Iterable<DenialWindow> windows,
) {
  final ids = {for (final id in launcher(app)) id.toLowerCase()};
  return [
    for (final window in windows)
      if (ids.contains(window.appId.trim().toLowerCase())) window,
  ];
}

/// Reads a provider. A menu is gone by the time its choice runs, and its
/// `ref` with it, so what a menu calls takes the container's `read`.
typedef ProviderRead = T Function<T>(ProviderListenable<T> provider);

/// Runs one of [app]'s own shortcuts, such as New private window.
void runAppShortcut(
  ProviderRead read,
  DesktopApp app,
  DesktopAppAction action,
) {
  read(applicationRecentsProvider.notifier)
      .record(desktopApplicationRecentId(app.id));
  unawaited(read(appLauncherProvider).launchAction(app, action));
}

/// Closes every window of [app].
void quitApp(ProviderRead read, DesktopApp app) {
  final controller = read(shellControllerProvider.notifier);
  for (final window in windowsOfApp(
    app,
    read(appLauncherProvider).expectedWindowAppIds,
    read(userAppWindowsProvider),
  )) {
    controller.closeWindow(window);
  }
}

/// Denial Settings, at [page] when there is one: `wifi`, `bluetooth`,
/// `display` or `power`.
void openSettingsPage(ProviderRead read, [String? page]) {
  final binary = Platform.environment['DENIAL_SETTINGS_BINARY']?.trim();
  read(denialBridgeProvider).launchApplication([
    binary == null || binary.isEmpty ? 'denial-settings' : binary,
    if (page != null) '--page=$page',
  ]);
}

/// The types each app's desktop entry says it opens. Denial's catalog leaves
/// them out, so they are read from the entries once per catalog.
final appFileTypesProvider = FutureProvider<Map<String, Set<String>>>((
  ref,
) async {
  final apps = ref.watch(desktopAppsProvider);
  final types = <String, Set<String>>{};
  for (final MapEntry(:key, value: app) in apps.entries) {
    try {
      types[key] = mimeTypesOf(await File(app.desktopPath).readAsString());
    } on Object {
      // Not a file any more: it opens nothing.
    }
  }
  return types;
});

/// What can open the file at a path, by name.
final fileOpenersProvider = FutureProvider.autoDispose
    .family<List<DesktopApp>, String>((ref, path) async {
      final apps = ref.watch(desktopAppsProvider);
      final types = await ref.watch(appFileTypesProvider.future);
      final type = await contentTypeOf(path);
      if (type == null) return const [];
      return [
        for (final MapEntry(:key, value: app) in apps.entries)
          if (opensType(types[key] ?? const {}, type)) app,
      ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    });

/// Opens [path] in [app] instead of its usual app.
void openFileWith(ProviderRead read, DesktopApp app, String path) =>
    read(denialBridgeProvider)
        .launchApplication(['gio', 'launch', app.desktopPath, path]);

/// Shows [path] in the file manager, picked out in its folder. File managers
/// without that just open the folder.
Future<void> showInFolder(ProviderRead read, String path) async {
  final bridge = read(denialBridgeProvider);
  final uri = Uri.file(path).toString().replaceAll("'", '%27');
  try {
    final asked = await Process.run('gdbus', [
      'call',
      '--session',
      '--timeout=5',
      '--dest=org.freedesktop.FileManager1',
      '--object-path=/org/freedesktop/FileManager1',
      '--method=org.freedesktop.FileManager1.ShowItems',
      "['$uri']",
      '',
    ]);
    if (asked.exitCode == 0) return;
  } on ProcessException {
    // No gdbus: the folder will do.
  }
  bridge.launchApplication(['xdg-open', File(path).parent.path]);
}

/// The first terminal installed, or null.
DesktopApp? terminalIn(Map<String, DesktopApp> apps) {
  for (final app in apps.values) {
    if (app.categories.any((c) => c.toLowerCase() == 'terminalemulator') &&
        plainCommand(app.exec) != null) {
      return app;
    }
  }
  return null;
}

/// Opens [terminal] with [folder] as its working folder.
void openTerminalIn(ProviderRead read, DesktopApp terminal, String folder) {
  final command = plainCommand(terminal.exec);
  if (command == null) return;
  read(denialBridgeProvider).launchApplication([
    'sh',
    '-c',
    r'cd -- "$1" && shift && exec "$@"',
    'sh',
    folder,
    ...command,
  ]);
}
