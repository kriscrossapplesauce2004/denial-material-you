import 'package:denial_flutter_sdk/applications.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../desktop/desktop_items.dart';
import '../launcher/launcher_math.dart' show togglePinnedAppIds;
import '../preferences.dart';
import 'app_catalog.dart';
import 'recent_files.dart';

/// One line of a right-click menu.
class MenuEntry extends StatelessWidget {
  const MenuEntry(
    this.label,
    this.icon,
    this.onPressed, {
    this.hint,
    this.destructive = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// The keys that do the same.
  final String? hint;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return MenuItemButton(
      leadingIcon: Icon(icon, size: 18, color: destructive ? error : null),
      trailingIcon: hint == null
          ? null
          : Opacity(
              opacity: 0.6,
              child: Text(hint!, style: const TextStyle(fontSize: 12)),
            ),
      style: destructive
          ? MenuItemButton.styleFrom(foregroundColor: error)
          : null,
      onPressed: onPressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// What a menu is about, in small print over its first line.
class MenuHeading extends StatelessWidget {
  const MenuHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
    child: Opacity(
      opacity: 0.66,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: DefaultTextStyle.of(context).style.merge(
          TextStyle(
            fontSize: 12,
            color: Theme.of(context).menuButtonTheme.style?.foregroundColor
                ?.resolve(const {}),
          ),
        ),
      ),
    ),
  );
}

/// A picture for one of an app's own shortcuts, which seldom bring one.
IconData appShortcutIcon(DesktopAppAction action) {
  final text = '${action.id} ${action.name}'.toLowerCase();
  bool has(String pattern) => RegExp(pattern).hasMatch(text);
  if (has('private|incognito|inprivate')) return Icons.visibility_off_outlined;
  if (has(r'\btab\b')) return Icons.tab_rounded;
  if (has('compose|new.?(message|mail)|write')) return Icons.edit_outlined;
  if (has('screenshot|capture')) return Icons.screenshot_monitor_rounded;
  if (has('play|pause')) return Icons.play_arrow_rounded;
  if (has(r'\bnext\b')) return Icons.skip_next_rounded;
  if (has('previous')) return Icons.skip_previous_rounded;
  if (has('setting|preference|profile')) return Icons.tune_rounded;
  if (has('trash')) return Icons.delete_outline_rounded;
  if (has('folder|home|computer')) return Icons.folder_outlined;
  if (has('quit|exit|close')) return Icons.close_rounded;
  if (has('new|window|open')) return Icons.add_box_outlined;
  return Icons.arrow_outward_rounded;
}

/// The shortcuts an app lists in its desktop entry, such as New window and
/// New private window. Draws nothing for an app without any.
class AppShortcutItems extends ConsumerWidget {
  const AppShortcutItems({
    required this.id,
    this.onRun,
    this.divider = true,
    super.key,
  });

  /// A launch ID or a window's app ID.
  final String id;
  final VoidCallback? onRun;

  /// Sets the shortcuts off from what follows.
  final bool divider;

  static const _most = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ProviderScope.containerOf(context).read;
    final app = findDesktopApp(
      ref.watch(desktopAppsProvider),
      ref.watch(appLauncherProvider).expectedWindowAppIds,
      id,
    );
    if (app == null || app.actions.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final action in app.actions.take(_most))
          MenuEntry(action.name, appShortcutIcon(action), () {
            runAppShortcut(read, app, action);
            onRun?.call();
          }),
        if (divider) const Divider(),
      ],
    );
  }
}

/// The last files opened in an app, one click from open again. Draws nothing
/// for an app that keeps no such list.
class AppRecentItems extends ConsumerWidget {
  const AppRecentItems({
    required this.id,
    this.onRun,
    this.divider = true,
    super.key,
  });

  /// A launch ID or a window's app ID.
  final String id;
  final VoidCallback? onRun;

  /// Sets the files off from what follows.
  final bool divider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ProviderScope.containerOf(context).read;
    final app = findDesktopApp(
      ref.watch(desktopAppsProvider),
      ref.watch(appLauncherProvider).expectedWindowAppIds,
      id,
    );
    if (app == null) return const SizedBox.shrink();
    final files = recentFilesOf(
      app,
      ref.watch(recentFilesProvider).value ?? const [],
    );
    if (files.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MenuHeading('Recent files'),
        for (final file in files)
          MenuEntry(file.name, Icons.history_rounded, () {
            openFileWith(read, app, file.path);
            onRun?.call();
          }),
        if (divider) const Divider(),
      ],
    );
  }
}

/// The right-click menu of an app, the same in the launcher, on the taskbar
/// and on the desktop: open it, its own shortcuts, its windows, and where it
/// is kept.
class AppMenuItems extends ConsumerWidget {
  const AppMenuItems({
    required this.id,
    required this.name,
    required this.onOpen,
    this.onRun,
    this.onRemove,
    this.removeLabel = 'Remove',
    super.key,
  });

  /// The launch ID.
  final String id;
  final String name;
  final VoidCallback onOpen;

  /// Called after anything that brings up a window.
  final VoidCallback? onRun;

  /// Takes this icon away from where the menu was opened.
  final VoidCallback? onRemove;
  final String removeLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ProviderScope.containerOf(context).read;
    final launcher = ref.watch(appLauncherProvider);
    final app = findDesktopApp(
      ref.watch(desktopAppsProvider),
      launcher.expectedWindowAppIds,
      id,
    );
    final windows = app == null
        ? const []
        : windowsOfApp(
            app,
            launcher.expectedWindowAppIds,
            ref.watch(userAppWindowsProvider),
          );
    final pinned = ref.watch(
      materialYouPreferencesProvider.select((p) => p.pinnedApps.contains(id)),
    );
    final onDesktop = ref.watch(
      desktopItemsProvider.select((s) => s.arrangement.hasApp(id)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuEntry('Open', Icons.open_in_new_rounded, onOpen),
        AppShortcutItems(id: id, onRun: onRun, divider: false),
        const Divider(),
        AppRecentItems(id: id, onRun: onRun),
        if (windows.isNotEmpty) ...[
          for (final window in windows.take(6))
            MenuEntry(
              window.title.trim().isEmpty ? name : window.title,
              Icons.web_asset_rounded,
              () {
                read(shellControllerProvider.notifier).focusWindow(window);
                onRun?.call();
              },
            ),
          const Divider(),
        ],
        MenuEntry(
          pinned ? 'Unpin from taskbar' : 'Pin to taskbar',
          pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
          () {
            final now = read(materialYouPreferencesProvider);
            read(materialYouPreferencesProvider.notifier).update(
              now.copyWith(pinnedApps: togglePinnedAppIds(now.pinnedApps, id)),
            );
          },
        ),
        if (!onDesktop)
          MenuEntry(
            'Add to Home screen',
            Icons.add_to_home_screen_rounded,
            () => read(desktopItemsProvider.notifier).addApp(id),
          ),
        if (onRemove case final remove?)
          MenuEntry(removeLabel, Icons.remove_circle_outline_rounded, remove),
        if (app != null && windows.isNotEmpty) ...[
          const Divider(),
          MenuEntry(
            windows.length > 1 ? 'Close ${windows.length} windows' : 'Close',
            Icons.close_rounded,
            () => quitApp(read, app),
            destructive: true,
          ),
        ],
      ],
    );
  }
}

/// `Open with ▸`: the apps that say they open [path].
class OpenWithItem extends ConsumerWidget {
  const OpenWithItem({required this.path, this.onRun, super.key});

  final String path;
  final VoidCallback? onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ProviderScope.containerOf(context).read;
    final apps = ref.watch(fileOpenersProvider(path)).value ?? const [];
    if (apps.isEmpty) return const SizedBox.shrink();
    return SubmenuButton(
      leadingIcon: const Icon(Icons.apps_rounded, size: 18),
      menuChildren: [
        for (final app in apps.take(12))
          MenuEntry(app.name, Icons.arrow_outward_rounded, () {
            openFileWith(read, app, path);
            onRun?.call();
          }),
      ],
      child: const Text('Open with'),
    );
  }
}
