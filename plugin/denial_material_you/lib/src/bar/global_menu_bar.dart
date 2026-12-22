import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../denial_settings.dart';
import '../preferences.dart';
import '../widgets/flyout.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'bar.dart';
import 'bar_button.dart';
import 'bar_math.dart';

// ---------------------------------------------------------------------------
// Global Menu data model & daemon bridge interface.

/// One item in a D-Bus `com.canonical.dbusmenu` or `org.gtk.Menus` tree.
@immutable
final class GlobalMenuItem {
  const GlobalMenuItem({
    required this.id,
    required this.label,
    this.enabled = true,
    this.visible = true,
    this.isSeparator = false,
    this.shortcut = '',
    this.checked,
    this.children = const [],
  });

  final int id;
  final String label;
  final bool enabled;
  final bool visible;
  final bool isSeparator;
  final String shortcut;
  final bool? checked;
  final List<GlobalMenuItem> children;

  bool get hasSubmenu => children.isNotEmpty;
}

/// Top-level menu snapshot exported by the focused application via `dmy-daemon`.
@immutable
final class GlobalMenuSnapshot {
  const GlobalMenuSnapshot({
    required this.appId,
    required this.items,
    this.windowId,
    this.serviceName = '',
    this.objectPath = '',
  });

  final String appId;
  final int? windowId;
  final String serviceName;
  final String objectPath;
  final List<GlobalMenuItem> items;

  bool get isEmpty => items.isEmpty;
}

/// Callback invoked when the user activates a D-Bus global menu item.
typedef GlobalMenuActivateCallback = FutureOr<void> Function(
  GlobalMenuSnapshot snapshot,
  int itemId,
);

/// Pluggable bridge wired by `lib/src/ipc/` once `dmy-daemon` connects.
final globalMenuActivateProvider = Provider<GlobalMenuActivateCallback?>(
  (_) => null,
);

/// Active D-Bus global menu trees indexed by normalized `appId`.
class GlobalMenuController extends Notifier<Map<String, GlobalMenuSnapshot>> {
  @override
  Map<String, GlobalMenuSnapshot> build() => const {};

  void setMenu(GlobalMenuSnapshot snapshot) {
    final key = normalizeBarAppId(snapshot.appId);
    if (key.isEmpty) return;
    if (snapshot.isEmpty) {
      clearApp(key);
      return;
    }
    state = Map.unmodifiable({...state, key: snapshot});
  }

  void clearApp(String appId) {
    final key = normalizeBarAppId(appId);
    if (!state.containsKey(key)) return;
    final next = Map<String, GlobalMenuSnapshot>.of(state)..remove(key);
    state = Map.unmodifiable(next);
  }

  void clearAll() {
    if (state.isEmpty) return;
    state = const {};
  }
}

final globalMenuProvider =
    NotifierProvider<GlobalMenuController, Map<String, GlobalMenuSnapshot>>(
      GlobalMenuController.new,
    );

// ---------------------------------------------------------------------------
// Left-zone Global Menu Bar widget.

/// Left-zone Global Menu Bar:
/// - Focused app with real D-Bus menu (`bar.global_menu == true`):
///   `[App Icon + Name ▾] File  Edit  View ... [»]` with `0 ms` horizontal
///   pointer scrub across open glass menus, overflow `»` clip, and `Alt`
///   mnemonic underlining.
/// - Focused app with NO exported menu (or `bar.global_menu == false`):
///   Smoothly collapses on `LiquidSprings.layout` to `[App Icon + Name ▾] [Window ▾]`.
/// - No window focused on this monitor:
///   Collapses cleanly to a subtle `Desktop ▾` chip (`Tile Windows`, `Capture`,
///   `OCR Screen`, `Appearance`).
class GlobalMenuBar extends ConsumerStatefulWidget {
  const GlobalMenuBar({
    required this.monitorId,
    this.maxMenuWidth = 360.0,
    this.onScrim = false,
    super.key,
  });

  final int monitorId;
  final double maxMenuWidth;
  final bool onScrim;

  @override
  ConsumerState<GlobalMenuBar> createState() => _GlobalMenuBarState();
}

class _GlobalMenuBarState extends ConsumerState<GlobalMenuBar> {
  final MenuController _appMenu = MenuController();
  final MenuController _windowMenu = MenuController();
  final MenuController _desktopMenu = MenuController();
  final MenuController _overflowMenu = MenuController();
  final Map<int, MenuController> _dbusControllers = {};

  /// Identifier of whichever top-level menu is currently open (`'app'`,
  /// `'window'`, `'desktop'`, `'overflow'`, or `'dbus:<id>'`).
  String? _openKey;
  bool _altHeld = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    final alt = HardwareKeyboard.instance.isAltPressed;
    if (alt != _altHeld && mounted) {
      setState(() => _altHeld = alt);
    }
    return false;
  }

  MenuController _controllerForDbus(int id) =>
      _dbusControllers.putIfAbsent(id, MenuController.new);

  void _closeAllExcept(String? keep) {
    if (keep != 'app' && _appMenu.isOpen) _appMenu.close();
    if (keep != 'window' && _windowMenu.isOpen) _windowMenu.close();
    if (keep != 'desktop' && _desktopMenu.isOpen) _desktopMenu.close();
    if (keep != 'overflow' && _overflowMenu.isOpen) _overflowMenu.close();
    for (final entry in _dbusControllers.entries) {
      final k = 'dbus:${entry.key}';
      if (keep != k && entry.value.isOpen) entry.value.close();
    }
  }

  void _scrubTo(String key, MenuController controller) {
    if (_openKey == null || _openKey == key) return;
    _closeAllExcept(key);
    controller.open();
  }

  Rect _workArea(Rect? monitorBounds, double barThickness) {
    final bounds = monitorBounds ?? const Rect.fromLTWH(0, 0, 1440, 900);
    return Rect.fromLTRB(
      bounds.left,
      bounds.top + barThickness,
      bounds.right,
      bounds.bottom,
    );
  }

  Rect _zoneToWorkArea(Rect workArea, Rect zone) => Rect.fromLTWH(
    workArea.left + workArea.width * zone.left,
    workArea.top + workArea.height * zone.top,
    workArea.width * zone.width,
    workArea.height * zone.height,
  );

  LaunchableApplication? _catalogMatch(
    List<LaunchableApplication> apps,
    String appId,
  ) {
    final norm = normalizeBarAppId(appId);
    if (norm.isEmpty) return null;
    for (final app in apps) {
      if (normalizeBarAppId(app.appId) == norm ||
          normalizeBarAppId(app.id) == norm) {
        return app;
      }
      for (final winId in app.windowAppIds) {
        if (normalizeBarAppId(winId) == norm) return app;
      }
    }
    return null;
  }

  void _toggleMaximize(DenialWindow nativeWin, Rect workArea) {
    final bridge = ref.read(denialBridgeProvider);
    if (nativeWin.maximized) {
      final restored = Rect.fromCenter(
        center: workArea.center,
        width: (workArea.width * 0.68).clamp(480.0, workArea.width - 32),
        height: (workArea.height * 0.72).clamp(360.0, workArea.height - 32),
      );
      bridge.configureWindow(nativeWin, restored, exact: true);
    } else {
      bridge.configureWindow(nativeWin, workArea, exact: true);
    }
  }

  void _snapWindow(DenialWindow nativeWin, Rect workArea, Rect normalizedZone) {
    ref
        .read(denialBridgeProvider)
        .configureWindow(
          nativeWin,
          _zoneToWorkArea(workArea, normalizedZone),
          exact: true,
        );
  }

  void _tileAllVisible(
    List<ApplicationWindow> windows,
    ShellState shellState,
    Rect workArea,
  ) {
    final nativeVisible = <DenialWindow>[];
    for (final w in windows) {
      if (w.minimized) continue;
      final nativeWin = shellState.windowByWindowId(w.id);
      if (nativeWin != null && nativeWin.isUserApp) {
        nativeVisible.add(nativeWin);
      }
    }
    if (nativeVisible.isEmpty) return;
    final zones = computeTileGridZones(nativeVisible.length);
    final bridge = ref.read(denialBridgeProvider);
    for (var i = 0; i < nativeVisible.length; i++) {
      final z = zones[i];
      final target = Rect.fromLTWH(
        workArea.left + workArea.width * z.left,
        workArea.top + workArea.height * z.top,
        workArea.width * z.width,
        workArea.height * z.height,
      );
      bridge.configureWindow(nativeVisible[i], target, exact: true);
    }
  }

  List<Widget> _buildDbusMenuChildren(
    GlobalMenuSnapshot snapshot,
    List<GlobalMenuItem> items,
  ) {
    final activate = ref.read(globalMenuActivateProvider);
    final result = <Widget>[];
    for (final item in items) {
      if (!item.visible) continue;
      if (item.isSeparator) {
        result.add(const Divider());
        continue;
      }
      final parsed = parseMnemonicLabel(item.label);
      if (item.hasSubmenu) {
        result.add(
          SubmenuButton(
            menuChildren: _buildDbusMenuChildren(snapshot, item.children),
            child: _MnemonicText(parsed: parsed, showUnderline: _altHeld),
          ),
        );
      } else {
        result.add(
          MenuItemButton(
            leadingIcon: item.checked == null
                ? null
                : Icon(
                    item.checked!
                        ? Icons.check_rounded
                        : Icons.check_box_outline_blank_rounded,
                    size: 16,
                  ),
            trailingIcon: item.shortcut.isEmpty
                ? null
                : Text(item.shortcut, style: const TextStyle(fontSize: 11.5)),
            onPressed: item.enabled
                ? () {
                    _closeAllExcept(null);
                    activate?.call(snapshot, item.id);
                  }
                : null,
            child: _MnemonicText(parsed: parsed, showUnderline: _altHeld),
          ),
        );
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final prefs = ref.watch(materialYouPreferencesProvider);
    final windows = ref.watch(services.windows(widget.monitorId));
    final apps = ref.watch(services.applications);
    final workspacesEnabled = ref.watch(services.workspacesEnabled);
    final workspace = ref.watch(services.workspace(widget.monitorId));
    final monitorBounds = ref.watch(services.monitorBounds(widget.monitorId));
    final desktopVisible = ref.watch(services.desktopVisible);
    final shellState = ref.watch(shellControllerProvider);
    final globalMenus = ref.watch(globalMenuProvider);

    ApplicationWindow? focused;
    for (final w in windows) {
      if (w.active && !w.minimized) {
        focused = w;
        break;
      }
    }

    final workArea = _workArea(monitorBounds, metrics.thickness);

    // Unfocused state: subtle `Desktop ▾` chip.
    if (focused == null) {
      final desktopOpen = _openKey == 'desktop';
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: metrics.gap),
          ShellMenuAnchor(
            controller: _desktopMenu,
            debugLabel: 'Desktop menu',
            alignmentOffset: const Offset(0, 6),
            onOpen: () => setState(() => _openKey = 'desktop'),
            onClose: () {
              if (_openKey == 'desktop') setState(() => _openKey = null);
            },
            menuChildren: [
              MenuItemButton(
                leadingIcon: const Icon(Icons.dashboard_rounded, size: 18),
                onPressed: windows.any((w) => !w.minimized)
                    ? () => _tileAllVisible(windows, shellState, workArea)
                    : null,
                child: const Text('Tile windows'),
              ),
              // Capture region / OCR / eyedropper return with the capture suite.
              const Divider(),
              MenuItemButton(
                leadingIcon: const Icon(Icons.palette_outlined, size: 18),
                onPressed: () => BarFlyout.toggleNamed('quickSettings'),
                child: const Text('Appearance'),
              ),
              MenuItemButton(
                leadingIcon: const Icon(Icons.settings_outlined, size: 18),
                onPressed: () => openDenialSettings(
                  ref,
                  services,
                  monitorId: widget.monitorId,
                ),
                child: const Text('Display settings'),
              ),
            ],
            builder: (context, controller, child) => BarButton(
              surface: BarButtonSurface.bare,
              onScrim: widget.onScrim,
              selected: desktopOpen,
              label: 'Desktop menu',
              padding: const EdgeInsets.only(left: 10, right: 6),
              onPressed: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  _closeAllExcept('desktop');
                  controller.open();
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Desktop',
                    style: TextStyle(
                      color: widget.onScrim
                          ? Colors.white.withValues(
                              alpha: desktopOpen ? 1 : 0.94,
                            )
                          : desktopOpen
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 16,
                    color: widget.onScrim
                        ? Colors.white.withValues(alpha: desktopOpen ? 1 : 0.90)
                        : desktopOpen
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final match = _catalogMatch(apps, focused.appId);
    final displayName = formatAppDisplayName(
      catalogName: match?.name,
      appId: focused.appId,
      windowTitle: focused.title,
    );
    final nativeWin = shellState.windowByWindowId(focused.id);
    final otherWorkspaces = workspacesEnabled && workspace.count > 1
        ? [
            for (var n = 1; n <= workspace.count; n++)
              if (n != workspace.active) n,
          ]
        : const <int>[];

    final normId = normalizeBarAppId(focused.appId);
    final dbusSnapshot = prefs.globalMenu ? globalMenus[normId] : null;
    final hasDbusMenu = dbusSnapshot != null && !dbusSnapshot.isEmpty;

    final appMenuItems = <Widget>[
      if (match != null)
        MenuItemButton(
          leadingIcon: const Icon(Icons.add_rounded, size: 18),
          onPressed: () => unawaited(
            services.launchApplication(match.id, monitorId: widget.monitorId),
          ),
          child: Text('New $displayName window'),
        ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.remove_rounded, size: 18),
        onPressed: () => services.minimizeWindow(focused!.id),
        child: const Text('Minimize'),
      ),
      MenuItemButton(
        leadingIcon: Icon(
          nativeWin?.maximized ?? false
              ? Icons.close_fullscreen_rounded
              : Icons.open_in_full_rounded,
          size: 18,
        ),
        onPressed: nativeWin == null
            ? null
            : () => _toggleMaximize(nativeWin, workArea),
        child: Text(nativeWin?.maximized ?? false ? 'Restore' : 'Maximize'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.align_horizontal_left_rounded, size: 18),
        onPressed: nativeWin == null
            ? null
            : () => _snapWindow(
                nativeWin,
                workArea,
                const Rect.fromLTWH(0, 0, 0.5, 1),
              ),
        child: const Text('Snap left'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.align_horizontal_right_rounded, size: 18),
        onPressed: nativeWin == null
            ? null
            : () => _snapWindow(
                nativeWin,
                workArea,
                const Rect.fromLTWH(0.5, 0, 0.5, 1),
              ),
        child: const Text('Snap right'),
      ),
      for (final ws in otherWorkspaces)
        MenuItemButton(
          leadingIcon: const Icon(Icons.drive_file_move_outlined, size: 18),
          onPressed: nativeWin == null
              ? null
              : () => ref
                    .read(denialBridgeProvider)
                    .moveWindowToWorkspace(
                      nativeWin,
                      monitorId: widget.monitorId,
                      workspaceId: ws,
                      follow: false,
                    ),
          child: Text('Move to workspace $ws'),
        ),
      const Divider(),
      MenuItemButton(
        leadingIcon: Icon(Icons.close_rounded, size: 18, color: scheme.error),
        style: MenuItemButton.styleFrom(foregroundColor: scheme.error),
        onPressed: nativeWin == null
            ? null
            : () => ref
                  .read(shellControllerProvider.notifier)
                  .closeWindow(nativeWin),
        child: Text('Quit $displayName'),
      ),
    ];

    final windowMenuItems = <Widget>[
      MenuItemButton(
        leadingIcon: const Icon(Icons.remove_rounded, size: 18),
        onPressed: () => services.minimizeWindow(focused!.id),
        child: const Text('Minimize'),
      ),
      MenuItemButton(
        leadingIcon: Icon(
          nativeWin?.maximized ?? false
              ? Icons.close_fullscreen_rounded
              : Icons.open_in_full_rounded,
          size: 18,
        ),
        onPressed: nativeWin == null
            ? null
            : () => _toggleMaximize(nativeWin, workArea),
        child: Text(nativeWin?.maximized ?? false ? 'Restore' : 'Maximize'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.align_horizontal_left_rounded, size: 18),
        onPressed: nativeWin == null
            ? null
            : () => _snapWindow(
                nativeWin,
                workArea,
                const Rect.fromLTWH(0, 0, 0.5, 1),
              ),
        child: const Text('Tile left'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.align_horizontal_right_rounded, size: 18),
        onPressed: nativeWin == null
            ? null
            : () => _snapWindow(
                nativeWin,
                workArea,
                const Rect.fromLTWH(0.5, 0, 0.5, 1),
              ),
        child: const Text('Tile right'),
      ),
      for (final ws in otherWorkspaces)
        MenuItemButton(
          leadingIcon: const Icon(Icons.drive_file_move_outlined, size: 18),
          onPressed: nativeWin == null
              ? null
              : () => ref
                    .read(denialBridgeProvider)
                    .moveWindowToWorkspace(
                      nativeWin,
                      monitorId: widget.monitorId,
                      workspaceId: ws,
                      follow: false,
                    ),
          child: Text('Move to workspace $ws'),
        ),
      const Divider(),
      MenuItemButton(
        leadingIcon: const Icon(Icons.dashboard_rounded, size: 18),
        onPressed: windows.any((w) => !w.minimized)
            ? () => _tileAllVisible(windows, shellState, workArea)
            : null,
        child: const Text('Tile all windows'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.view_carousel_rounded, size: 18),
        onPressed: services.toggleDashboard,
        child: const Text('Overview'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.desktop_windows_rounded, size: 18),
        onPressed: services.toggleDesktop,
        child: Text(desktopVisible ? 'Restore windows' : 'Show desktop'),
      ),
    ];

    final appOpen = _openKey == 'app';
    final windowOpen = _openKey == 'window';
    final overflowOpen = _openKey == 'overflow';

    // Partition D-Bus top-level items into visible triggers + `»` overflow.
    final visibleDbus = <GlobalMenuItem>[];
    final overflowDbus = <GlobalMenuItem>[];
    if (hasDbusMenu) {
      final topItems = [
        for (final item in dbusSnapshot.items)
          if (item.visible && !item.isSeparator) item,
      ];
      final estimatedWidths = [
        for (final item in topItems)
          parseMnemonicLabel(item.label).text.length * 7.6 + 20.0,
      ];
      final visibleCount = computeGlobalMenuVisibleCount(
        itemWidths: estimatedWidths,
        maxWidth: widget.maxMenuWidth,
      );
      visibleDbus.addAll(topItems.take(visibleCount));
      overflowDbus.addAll(topItems.skip(visibleCount));
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: metrics.gap),
        MouseRegion(
          onEnter: (_) => _scrubTo('app', _appMenu),
          child: ShellMenuAnchor(
            controller: _appMenu,
            debugLabel: 'Focused app menu',
            alignmentOffset: const Offset(0, 6),
            onOpen: () => setState(() => _openKey = 'app'),
            onClose: () {
              if (_openKey == 'app') setState(() => _openKey = null);
            },
            menuChildren: appMenuItems,
            builder: (context, controller, child) => BarButton(
              surface: BarButtonSurface.tinted,
              onScrim: widget.onScrim,
              selected: appOpen,
              label: '$displayName menu',
              padding: const EdgeInsets.only(left: 5, right: 6),
              onPressed: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  _closeAllExcept('app');
                  controller.open();
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: metrics.icon + 2,
                    child: services.buildApplicationIcon(
                      context,
                      focused!.appId,
                    ),
                  ),
                  const SizedBox(width: 7),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      displayName,
                      style: const TextStyle(
                        fontVariations: [FontVariation('wght', 650)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  SpringValue(
                    value: appOpen ? 1.0 : 0.0,
                    spring: LiquidSprings.stretch,
                    builder: (context, t, icon) =>
                        Transform.rotate(angle: t * math.pi, child: icon),
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 16,
                      color: widget.onScrim
                          ? Colors.white.withValues(alpha: appOpen ? 1 : 0.90)
                          : appOpen
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        if (hasDbusMenu) ...[
          for (final item in visibleDbus) ...[
            _buildDbusTopTrigger(dbusSnapshot, item),
            const SizedBox(width: 2),
          ],
          if (overflowDbus.isNotEmpty)
            MouseRegion(
              onEnter: (_) => _scrubTo('overflow', _overflowMenu),
              child: ShellMenuAnchor(
                controller: _overflowMenu,
                debugLabel: 'Global menu overflow',
                alignmentOffset: const Offset(0, 6),
                onOpen: () => setState(() => _openKey = 'overflow'),
                onClose: () {
                  if (_openKey == 'overflow') setState(() => _openKey = null);
                },
                menuChildren: _buildDbusMenuChildren(
                  dbusSnapshot,
                  overflowDbus,
                ),
                builder: (context, controller, child) => BarButton(
                  surface: BarButtonSurface.bare,
                  onScrim: widget.onScrim,
                  selected: overflowOpen,
                  label: 'More menus',
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  onPressed: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      _closeAllExcept('overflow');
                      controller.open();
                    }
                  },
                  child: const Text('»'),
                ),
              ),
            ),
        ] else
          MouseRegion(
            onEnter: (_) => _scrubTo('window', _windowMenu),
            child: ShellMenuAnchor(
              controller: _windowMenu,
              debugLabel: 'Window menu',
              alignmentOffset: const Offset(0, 6),
              onOpen: () => setState(() => _openKey = 'window'),
              onClose: () {
                if (_openKey == 'window') setState(() => _openKey = null);
              },
              menuChildren: windowMenuItems,
              builder: (context, controller, child) => BarButton(
                surface: BarButtonSurface.bare,
                onScrim: widget.onScrim,
                selected: windowOpen,
                label: 'Window menu',
                padding: const EdgeInsets.symmetric(horizontal: 10),
                onPressed: () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    _closeAllExcept('window');
                    controller.open();
                  }
                },
                child: const Text('Window'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDbusTopTrigger(
    GlobalMenuSnapshot snapshot,
    GlobalMenuItem item,
  ) {
    final key = 'dbus:${item.id}';
    final controller = _controllerForDbus(item.id);
    final isOpen = _openKey == key;
    final parsed = parseMnemonicLabel(item.label);
    return MouseRegion(
      onEnter: (_) => _scrubTo(key, controller),
      child: ShellMenuAnchor(
        controller: controller,
        debugLabel: 'Global menu ${parsed.text}',
        alignmentOffset: const Offset(0, 6),
        onOpen: () => setState(() => _openKey = key),
        onClose: () {
          if (_openKey == key) setState(() => _openKey = null);
        },
        menuChildren: _buildDbusMenuChildren(snapshot, item.children),
        builder: (context, ctrl, child) => BarButton(
          surface: BarButtonSurface.bare,
          onScrim: widget.onScrim,
          selected: isOpen,
          label: parsed.text,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: item.enabled
              ? () {
                  if (ctrl.isOpen) {
                    ctrl.close();
                  } else {
                    _closeAllExcept(key);
                    ctrl.open();
                  }
                }
              : null,
          child: _MnemonicText(parsed: parsed, showUnderline: _altHeld),
        ),
      ),
    );
  }
}

class _MnemonicText extends StatelessWidget {
  const _MnemonicText({required this.parsed, required this.showUnderline});

  final MnemonicLabel parsed;
  final bool showUnderline;

  @override
  Widget build(BuildContext context) {
    final idx = parsed.mnemonicIndex;
    if (!showUnderline || idx == null || idx < 0 || idx >= parsed.text.length) {
      return Text(parsed.text);
    }
    return Text.rich(
      TextSpan(
        children: [
          if (idx > 0) TextSpan(text: parsed.text.substring(0, idx)),
          TextSpan(
            text: parsed.text.substring(idx, idx + 1),
            style: const TextStyle(decoration: TextDecoration.underline),
          ),
          if (idx + 1 < parsed.text.length)
            TextSpan(text: parsed.text.substring(idx + 1)),
        ],
      ),
    );
  }
}
