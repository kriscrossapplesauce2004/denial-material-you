@Plugin()
library;

import 'dart:async';

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_flutter_sdk/window_frames.dart';
import 'package:denial_sdk/composition.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/bar/bar.dart';
import 'src/caption/mosaic_tiler.dart';
import 'src/caption/window_frame.dart';
import 'src/cursor/accent_cursor.dart';
import 'src/desktop_watch.dart';
import 'src/launcher/launcher.dart';
import 'src/omnibox/omnibox_controller.dart';
import 'src/omnibox/omnibox_models.dart';
import 'src/widgets/flyout.dart';

/// The top bar, on every output the bar settings choose.
@Provides(ShellSurface)
final class MaterialYouBarSurface implements ShellSurface {
  const MaterialYouBarSurface();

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
    return Consumer(
      builder: (context, ref, child) {
        // The bar is always up, so it keeps the cursor in the scheme's
        // colours for the whole shell and wires Super+T workspace tiling.
        ref.watch(materialYouCursorProvider);
        onTileWorkspaceAction =
            ({MosaicLayout layout = MosaicLayout.smartMosaic}) async {
              await tileActiveWorkspace(ref, layout: layout);
            };
        return child!;
      },
      child: DesktopWatch(
        environment: surface.environment,
        child: MaterialYouBar(
          monitorId: surface.environment.output.monitorId,
          services: services,
          thickness: barThickness(surface.environment.settings.layout),
        ),
      ),
    );
  }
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
      'Show the Omnibox launcher, as a panel or full screen';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = null;
    context.services.toggleLauncher();
  }
}

/// 2. Open Omnibox directly in Clipboard & Snippet Vault (`Super+V`).
@Provides(ShellAction)
final class OpenClipboardAction implements ShellAction {
  const OpenClipboardAction();

  @override
  String get id => 'denial_material_you.clipboard';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Clipboard history';

  @override
  String description(BuildContext context) =>
      'Open the clipboard and snippet vault';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = OmniboxMode.clipboard;
    context.services.toggleLauncher();
  }
}

/// 3. Open Omnibox directly in Emoji & Symbol Picker (`Super+.`).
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
  String description(BuildContext context) =>
      'Open the emoji, symbol, NerdFont, and LaTeX picker';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = OmniboxMode.emoji;
    context.services.toggleLauncher();
  }
}

/// 4. Open Omnibox directly in Window Switcher.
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
      'Search, focus, snap, or close open windows across workspaces';

  @override
  void invoke(ShellActionContext context) {
    pendingOmniboxMode = OmniboxMode.windows;
    context.services.toggleLauncher();
  }
}

/// 5. Toggle Quick Settings flyout (`Super+X`).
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

/// 6. Toggle Notifications & Calendar flyout (`Super+N`).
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

/// 7. Launch Glass Region Capture / OCR (`Print` / `Super+Shift+S`).
@Provides(ShellAction)
final class CaptureRegionAction implements ShellAction {
  const CaptureRegionAction();

  @override
  String get id => 'denial_material_you.captureRegion';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Capture region';

  @override
  String description(BuildContext context) =>
      'Freeze the screen to capture a region, window, or extract text';

  @override
  void invoke(ShellActionContext context) => onTriggerCapture?.call('region');
}

/// 8. Mosaic Auto-Tile active workspace (`Super+T`).
@Provides(ShellAction)
final class TileWorkspaceAction implements ShellAction {
  const TileWorkspaceAction();

  @override
  String get id => 'denial_material_you.tileWorkspace';

  @override
  String get provider => 'Material You';

  @override
  String label(BuildContext context) => 'Tile workspace';

  @override
  String description(BuildContext context) =>
      'Arrange visible windows on the current workspace in a smart mosaic';

  @override
  void invoke(ShellActionContext context) {
    final fn = onTileWorkspaceAction;
    if (fn != null) unawaited(fn(layout: MosaicLayout.smartMosaic));
  }
}

/// Touch-adaptive server-side title bar (`36 px` mouse / `44 px` touch) with
/// window menu, snap layouts, drag-to-edge snap ghosts, and mosaic tiling.
@Provides(ShellWindowFrame)
final class MaterialYouWindowFrameProvider extends MaterialYouWindowFrame {
  const MaterialYouWindowFrameProvider();
}
