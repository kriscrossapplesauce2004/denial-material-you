import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'bar.dart';
import 'bar_button.dart';
import 'bar_math.dart';

/// Left-zone focused application menu bar (`.mbar`):
/// `[App Icon] [Focused App Name] [v]` + `Window`.
///
/// Clicking either item opens a real M3 `MenuAnchor` (`ShellMenuAnchor`) with
/// window lifecycle, snap, workspace, tile-all, overview, and desktop actions.
/// Smoothly collapses on a spring when no window is focused on this monitor.
class FocusedAppMenuBar extends ConsumerStatefulWidget {
  const FocusedAppMenuBar({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<FocusedAppMenuBar> createState() => _FocusedAppMenuBarState();
}

class _FocusedAppMenuBarState extends ConsumerState<FocusedAppMenuBar> {
  final MenuController _appMenu = MenuController();
  final MenuController _windowMenu = MenuController();
  bool _appMenuOpen = false;
  bool _windowMenuOpen = false;

  /// Retains the last focused app metadata while collapsing smoothly on spring
  /// so the pill slides out without popping empty.
  ApplicationWindow? _lastFocused;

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
    final bridge = ref.read(denialBridgeProvider);
    bridge.configureWindow(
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

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final windows = ref.watch(services.windows(widget.monitorId));
    final apps = ref.watch(services.applications);
    final workspacesEnabled = ref.watch(services.workspacesEnabled);
    final workspace = ref.watch(services.workspace(widget.monitorId));
    final monitorBounds = ref.watch(services.monitorBounds(widget.monitorId));
    final desktopVisible = ref.watch(services.desktopVisible);
    final shellState = ref.watch(shellControllerProvider);

    ApplicationWindow? focused;
    for (final w in windows) {
      if (w.active && !w.minimized) {
        focused = w;
        break;
      }
    }
    if (focused != null) {
      _lastFocused = focused;
    }

    final shown = focused ?? _lastFocused;
    final visible = focused != null;

    if (!visible && _appMenu.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _appMenu.isOpen) _appMenu.close();
      });
    }
    if (!visible && _windowMenu.isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _windowMenu.isOpen) _windowMenu.close();
      });
    }

    if (shown == null) return const SizedBox.shrink();

    final match = _catalogMatch(apps, shown.appId);
    final displayName = formatAppDisplayName(
      catalogName: match?.name,
      appId: shown.appId,
      windowTitle: shown.title,
    );
    final nativeWin = shellState.windowByWindowId(shown.id);
    final workArea = _workArea(monitorBounds, metrics.thickness);
    final otherWorkspaces = workspacesEnabled && workspace.count > 1
        ? [
            for (var n = 1; n <= workspace.count; n++)
              if (n != workspace.active) n,
          ]
        : const <int>[];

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
        onPressed: () => services.minimizeWindow(shown.id),
        child: const Text('Minimise'),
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
        child: Text(nativeWin?.maximized ?? false ? 'Restore' : 'Maximise'),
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
      const Divider(height: 9),
      MenuItemButton(
        leadingIcon: Icon(Icons.close_rounded, size: 18, color: scheme.error),
        style: MenuItemButton.styleFrom(foregroundColor: scheme.error),
        onPressed: nativeWin == null
            ? null
            : () => ref
                  .read(shellControllerProvider.notifier)
                  .closeWindow(nativeWin),
        child: Text('Close $displayName'),
      ),
    ];

    final windowMenuItems = <Widget>[
      MenuItemButton(
        leadingIcon: const Icon(Icons.remove_rounded, size: 18),
        onPressed: () => services.minimizeWindow(shown.id),
        child: const Text('Minimise'),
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
        child: Text(nativeWin?.maximized ?? false ? 'Restore' : 'Maximise'),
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
      const Divider(height: 9),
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

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: metrics.gap),
        MouseRegion(
          onEnter: (_) {
            if (_windowMenuOpen) {
              _windowMenu.close();
              _appMenu.open();
            }
          },
          child: ShellMenuAnchor(
            controller: _appMenu,
            debugLabel: 'Focused app menu',
            alignmentOffset: const Offset(0, 6),
            onOpen: () => setState(() => _appMenuOpen = true),
            onClose: () => setState(() => _appMenuOpen = false),
            menuChildren: appMenuItems,
            builder: (context, controller, child) => BarButton(
              surface: BarButtonSurface.tinted,
              selected: _appMenuOpen,
              label: '$displayName menu',
              padding: const EdgeInsets.only(left: 5, right: 6),
              onPressed: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  _windowMenu.close();
                  controller.open();
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: metrics.icon + 2,
                    child: services.buildApplicationIcon(context, shown.appId),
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
                    value: _appMenuOpen ? 1.0 : 0.0,
                    spring: LiquidSprings.stretch,
                    builder: (context, t, icon) =>
                        Transform.rotate(angle: t * math.pi, child: icon),
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 16,
                      color: _appMenuOpen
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
        MouseRegion(
          onEnter: (_) {
            if (_appMenuOpen) {
              _appMenu.close();
              _windowMenu.open();
            }
          },
          child: ShellMenuAnchor(
            controller: _windowMenu,
            debugLabel: 'Window menu',
            alignmentOffset: const Offset(0, 6),
            onOpen: () => setState(() => _windowMenuOpen = true),
            onClose: () => setState(() => _windowMenuOpen = false),
            menuChildren: windowMenuItems,
            builder: (context, controller, child) => BarButton(
              surface: BarButtonSurface.bare,
              selected: _windowMenuOpen,
              label: 'Window menu',
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  _appMenu.close();
                  controller.open();
                }
              },
              child: const Text('Window'),
            ),
          ),
        ),
      ],
    );

    return SpringValue(
      value: visible ? 1.0 : 0.0,
      from: visible ? 1.0 : 0.0,
      spring: LiquidSprings.layout,
      builder: (context, t, child) {
        if (t <= 0.01) return const SizedBox.shrink();
        final factor = t.clamp(0.0, 1.0);
        final full = factor >= 0.999;
        return ClipRect(
          clipBehavior: full ? Clip.none : Clip.hardEdge,
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: full ? 1.0 : factor,
            child: child,
          ),
        );
      },
      child: row,
    );
  }
}
