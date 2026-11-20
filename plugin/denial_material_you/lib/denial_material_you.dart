@Plugin()
library;

import 'package:denial_flutter_sdk/actions.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_sdk/composition.dart';
import 'package:flutter/widgets.dart';

import 'src/bar/bar.dart';
import 'src/launcher/launcher.dart';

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
    return MaterialYouBar(
      monitorId: surface.environment.output.monitorId,
      services: services,
      thickness: barThickness(surface.environment.settings.layout),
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
