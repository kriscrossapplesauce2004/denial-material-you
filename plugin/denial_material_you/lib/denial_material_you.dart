@Plugin()
library;

import 'dart:async';

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/dashboard.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_flutter_sdk/window_frames.dart';
import 'package:denial_sdk/composition.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/ai/ai_assistant.dart';
import 'src/ai/ai_desktop.dart';
import 'src/bar/bar.dart';
import 'src/bar/media_card.dart';
import 'src/caption/mosaic_tiler.dart';
import 'src/caption/snap_preview_overlay.dart';
import 'src/caption/window_frame.dart';
import 'src/cursor/accent_cursor.dart';
import 'src/desktop/app_widgets.dart';
import 'src/desktop/desktop_clock.dart';
import 'src/desktop_watch.dart';
import 'src/launcher/launcher.dart';
import 'src/omnibox/omnibox_controller.dart';
import 'src/omnibox/omnibox_models.dart';
import 'src/panels/qs_catalog.dart';
import 'src/panels/qs_plugin_cards.dart';
import 'src/widgets/flyout.dart';

/// The top bar, on every output the bar settings choose.
@Provides(ShellSurface)
final class MaterialYouBarSurface implements ShellSurface {
  const MaterialYouBarSurface({
    this.quickTiles = const [],
    this.dashboardCards = const [],
    this.actions = const [],
  });

  /// The quick settings tiles of every plugin, injected by Denial.
  final List<ShellQuickTile> quickTiles;

  /// The dashboard cards of every plugin, injected by Denial.
  final List<ShellDashboardCard> dashboardCards;

  /// The actions of every plugin, injected by Denial: the assistant can run
  /// them.
  final List<ShellAction> actions;

  @override
  String get id => 'denial_material_you.bar';

  @override
  ShellSurfaceLayer get layer => ShellSurfaceLayer.desktopControls;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) {
    final layout = environment.settings.layout;
    if (layout.systemBarSide == PanelEdge.hidden ||
        !environment.outputSelected(layout.systemBarOutputNames)) {
      return null;
    }
    return ShellSurfacePlacement(
      // The glass and the foreground fade separately.
      fade: ShellSurfaceFade.custom,
      bounds: ShellSurfacePlacement.edgeBounds(
        environment.output.logicalRect,
        PanelEdge.top,
        barThickness(layout),
      ),
      visible:
          !environment.locked &&
          !environment.wallpaperSelectorVisible &&
          (!environment.fullscreen ||
              environment.overview ||
              environment.desktopVisible),
    );
  }

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) {
    final services = surface.services;
    showHostLauncher = services.toggleLauncher;
    shellQuickTiles = quickTiles;
    shellDashboardCards = dashboardCards;
    shellActions = actions;
    return Consumer(
      builder: (context, ref, child) {
        // The bar is always up, so it keeps the cursor in the scheme's
        // colours for the whole shell and wires Super+T workspace tiling.
        ref.watch(materialYouCursorProvider);
        onTileWorkspaceAction =
            ({MosaicLayout layout = MosaicLayout.smartMosaic}) async {
              await tileActiveWorkspace(ref, layout: layout);
            };
        ref.watch(desktopMcpProvider);
        showAssistant = () {
          if (launcherShowing) {
            ref.read(omniboxSessionProvider).openMode(OmniboxMode.assistant);
          } else {
            pendingOmniboxMode = OmniboxMode.assistant;
            services.toggleLauncher();
          }
        };
        final assisting = ref.watch(aiAssistantProvider.select((s) => s.busy));
        return Stack(
          fit: StackFit.passthrough,
          children: [
            child!,
            if (assisting)
              AiDesktopHost(
                services: services,
                monitorId: surface.environment.output.monitorId,
              ),
          ],
        );
      },
      child: DesktopWatch(
        environment: surface.environment,
        child: MaterialYouBar(
          monitorId: surface.environment.output.monitorId,
          services: services,
          thickness: barThickness(surface.environment.settings.layout),
          desktopShowing:
              surface.environment.overview ||
              surface.environment.desktopVisible,
        ),
      ),
    );
  }
}

/// Mirror the status strip's output and fullscreen rules at the bottom.
@Provides(ShellSurface)
final class MaterialYouShelfSurface implements ShellSurface {
  const MaterialYouShelfSurface();
  @override
  String get id => 'denial_material_you.shelf';
  @override
  ShellSurfaceLayer get layer => ShellSurfaceLayer.desktopControls;
  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) {
    final status = const MaterialYouBarSurface().place(environment);
    if (status == null) return null;
    return ShellSurfacePlacement(
      bounds: ShellSurfacePlacement.edgeBounds(
        environment.output.logicalRect,
        PanelEdge.bottom,
        shelfHeight,
      ),
      visible: status.visible,
      occupiesDesktop: true,
    );
  }

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) =>
      MaterialYouShelf(
        monitorId: surface.environment.output.monitorId,
        services: surface.services,
      );
}

/// The Google Sans desktop clock.
@Provides(ShellSurface)
final class MaterialYouDesktopClockProvider
    extends MaterialYouDesktopClockSurface {
  const MaterialYouDesktopClockProvider();
}

/// Widgets of installed apps, on the desktop.
@Provides(ShellSurface)
final class MaterialYouAppWidgetsProvider extends MaterialYouAppWidgetsSurface {
  const MaterialYouAppWidgetsProvider();
}

@Provides(ShellSurface)
final class MaterialYouMediaCardSurfaceProvider implements ShellSurface {
  const MaterialYouMediaCardSurfaceProvider();

  static const _inner = MaterialYouMediaCardSurface();

  @override
  String get id => _inner.id;

  @override
  ShellSurfaceLayer get layer => _inner.layer;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) =>
      _inner.place(environment);

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) =>
      _inner.build(context, surface: surface);
}

@Provides(ShellSurface)
final class MaterialYouSnapOverlaySurfaceProvider implements ShellSurface {
  const MaterialYouSnapOverlaySurfaceProvider();

  static const _inner = MaterialYouSnapOverlaySurface();

  @override
  String get id => _inner.id;

  @override
  ShellSurfaceLayer get layer => _inner.layer;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) =>
      _inner.place(environment);

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) =>
      _inner.build(context, surface: surface);
}

@Provides(ShellWorkArea)
final class MaterialYouShelfWorkArea implements ShellWorkArea {
  const MaterialYouShelfWorkArea();
  @override
  ShellWorkAreaReservation? reserve(ShellLayoutSettings settings) =>
      settings.systemBarSide == PanelEdge.hidden
      ? null
      : ShellWorkAreaReservation(
          edge: PanelEdge.bottom,
          thickness: shelfHeight,
          outputNames: settings.systemBarOutputNames,
        );
}

/// Keeps maximised windows below the bar. The bar always sits at the top.
@Provides(ShellWorkArea)
final class MaterialYouWorkArea implements ShellWorkArea {
  const MaterialYouWorkArea();

  @override
  ShellWorkAreaReservation? reserve(ShellLayoutSettings settings) =>
      settings.systemBarSide == PanelEdge.hidden
      ? null
      : ShellWorkAreaReservation(
          edge: PanelEdge.top,
          thickness: barThickness(settings),
          outputNames: settings.systemBarOutputNames,
        );
}

@Provides(ShellLauncher)
final class MaterialYouLauncherProvider implements ShellLauncher {
  const MaterialYouLauncherProvider();

  @override
  Widget build(BuildContext context, {required LauncherContext launcher}) =>
      MaterialYouLauncher(launcher: launcher);
}

/// 1. Toggle Omnibox Launcher.
@Provides(ShellAction)
final class OpenAppsAction implements ShellAction {
  const OpenAppsAction();

  @override
  String get id => 'denial_material_you.openApps';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Open apps';

  @override
  String description(BuildContext context) =>
      'Search and open apps, in a panel or full screen';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = null;
    context.services.toggleLauncher();
  }
}

/// Opens the launcher on the conversation with the assistant.
@Provides(ShellAction)
final class OpenAssistantAction implements ShellAction {
  const OpenAssistantAction();

  @override
  String get id => 'denial_material_you.assistant';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Ask the assistant';

  @override
  String description(BuildContext context) =>
      'Ask a question or have something done on this computer';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = OmniboxMode.assistant;
    context.services.toggleLauncher();
  }
}

/// 2. Open Omnibox directly in Emoji & Symbol Picker (`Super+.`).
@Provides(ShellAction)
final class OpenEmojiAction implements ShellAction {
  const OpenEmojiAction();

  @override
  String get id => 'denial_material_you.emoji';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Emoji and symbols';

  @override
  String description(BuildContext context) => 'Pick an emoji or symbol';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = OmniboxMode.emoji;
    context.services.toggleLauncher();
  }
}

/// 3. Open Omnibox directly in Window Switcher.
@Provides(ShellAction)
final class OpenWindowSwitcherAction implements ShellAction {
  const OpenWindowSwitcherAction();

  @override
  String get id => 'denial_material_you.windowSwitcher';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Switch windows';

  @override
  String description(BuildContext context) =>
      'Find an open window on any workspace';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = OmniboxMode.windows;
    context.services.toggleLauncher();
  }
}

/// 4. Toggle Quick Settings flyout (`Super+X`).
@Provides(ShellAction)
final class OpenQuickSettingsAction implements ShellAction {
  const OpenQuickSettingsAction();

  @override
  String get id => 'denial_material_you.quickSettings';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Quick settings';

  @override
  String description(BuildContext context) =>
      'Open or close Wi-Fi, Bluetooth, sound and the other controls';

  @override
  void invoke(ShellActionContext context) =>
      BarFlyout.toggleNamed('quickSettings');
}

/// 5. Toggle Notifications & Calendar flyout (`Super+N`).
@Provides(ShellAction)
final class OpenNotificationsAction implements ShellAction {
  const OpenNotificationsAction();

  @override
  String get id => 'denial_material_you.notifications';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Notifications';

  @override
  String description(BuildContext context) =>
      'Open or close notifications and the calendar';

  @override
  void invoke(ShellActionContext context) =>
      BarFlyout.toggleNamed('notifications');
}

/// 6. Mosaic Auto-Tile active workspace (`Super+T`).
@Provides(ShellAction)
final class TileWorkspaceAction implements ShellAction {
  const TileWorkspaceAction();

  @override
  String get id => 'denial_material_you.tileWorkspace';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Tile windows';

  @override
  String description(BuildContext context) =>
      'Fit the open windows on this workspace into a grid';

  @override
  void invoke(ShellActionContext context) {
    final fn = onTileWorkspaceAction;
    if (fn != null) unawaited(fn(layout: MosaicLayout.smartMosaic));
  }
}

/// 7. Open the live Customise Taskbar studio.
@Provides(ShellAction)
final class CustomiseTaskbarAction implements ShellAction {
  const CustomiseTaskbarAction();

  @override
  String get id => 'denial_material_you.customiseTaskbar';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Customise taskbar';

  @override
  String description(BuildContext context) =>
      'Adjust taskbar layout, icons, auto-hide and animations';

  @override
  void invoke(ShellActionContext context) =>
      ShelfCustomizerRegistry.toggleAny();
}

/// 8. Add, move and remove app widgets on the desktop.
@Provides(ShellAction)
final class EditDesktopWidgetsAction implements ShellAction {
  const EditDesktopWidgetsAction();

  @override
  String get id => 'denial_material_you.desktopWidgets';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Desktop widgets';

  @override
  String description(BuildContext context) =>
      'Add, move and remove app widgets on the desktop';

  @override
  void invoke(ShellActionContext context) => AppWidgetsLauncher.open();
}

/// Touch-adaptive server-side title bar (`36 px` mouse / `44 px` touch) with
/// window menu, snap layouts, drag-to-edge snap ghosts, and mosaic tiling.
@Provides(ShellWindowFrame)
final class MaterialYouWindowFrameProvider extends MaterialYouWindowFrame {
  const MaterialYouWindowFrameProvider();
}
