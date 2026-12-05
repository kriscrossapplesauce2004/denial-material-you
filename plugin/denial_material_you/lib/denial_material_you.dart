@Plugin()
library;

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_flutter_sdk/window_frames.dart';
import 'package:denial_sdk/composition.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'src/bar/bar.dart';
import 'src/caption/window_frame.dart';
import 'src/cursor/accent_cursor.dart';
import 'src/desktop_watch.dart';
import 'src/launcher/launcher.dart';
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
        // colours for the whole shell.
        ref.watch(materialYouCursorProvider);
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

/// For a shortcut in Settings, under Denial actions.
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
      'Show the app launcher, as a panel or full screen';

  @override
  void invoke(ShellActionContext context) => context.services.toggleLauncher();
}

/// For a shortcut: the status pill's quick settings, as Opal's Super+X.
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

/// For a shortcut: the clock's notifications and calendar, as Opal's Super+N.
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

/// Android-desktop style title bar with window menu and snap layouts, drawn
/// as Denial's window frame.
@Provides(ShellWindowFrame)
final class MaterialYouWindowFrameProvider extends MaterialYouWindowFrame {
  const MaterialYouWindowFrameProvider();
}
