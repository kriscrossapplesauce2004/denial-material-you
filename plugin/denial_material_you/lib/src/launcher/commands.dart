import 'dart:async';

import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';

import '../apps/app_catalog.dart';
import '../caption/mosaic_tiler.dart';
import '../color/scheme.dart' show ColorStyle;
import '../live/live_activities.dart' show shellTimersProvider;
import '../omnibox/omnibox_controller.dart';
import '../preferences.dart';

/// Runs one of the launcher's commands.
void runLauncherCommand(ProviderRead read, String id) {
  final power = read(sessionPowerProvider.notifier);
  void style(ColorStyle style) => read(materialYouPreferencesProvider.notifier)
      .update(read(materialYouPreferencesProvider).copyWith(colorStyle: style));
  void tile(MosaicLayout layout) =>
      unawaited(onTileWorkspaceAction?.call(layout: layout) ?? Future.value());

  if (id.startsWith('timer:')) {
    final cut = id.indexOf(':', 6);
    read(shellTimersProvider.notifier).start(
      Duration(seconds: int.parse(id.substring(6, cut))),
      id.substring(cut + 1),
    );
    return;
  }
  switch (id) {
    case 'system.lock':
      unawaited(power.request(SessionPowerAction.lock));
    case 'system.sleep':
      unawaited(power.request(SessionPowerAction.suspend));
    case 'system.reboot':
      unawaited(power.request(SessionPowerAction.reboot));
    case 'system.shutdown':
      unawaited(power.request(SessionPowerAction.powerOff));
    case 'settings.wifi' ||
        'settings.bluetooth' ||
        'settings.display' ||
        'settings.power':
      openSettingsPage(read, id.substring('settings.'.length));
    case 'desktop.wallpaper':
      unawaited(read(denialBridgeProvider).openWallpaperSelector());
    case 'capture.screenshot':
      final bridge = read(denialBridgeProvider);
      // Once the launcher is out of the picture.
      Timer(const Duration(milliseconds: 450), bridge.takeScreenshot);
    case 'theme.toggleDark':
      final now = read(shellSettingsProvider).appearance.colorSchemePreference;
      read(shellSettingsProvider.notifier).setColorSchemePreference(
        now.effectiveBrightness == Brightness.dark
            ? DesktopColorSchemePreference.preferLight
            : DesktopColorSchemePreference.preferDark,
      );
    case 'theme.style.tonalSpot':
      style(ColorStyle.tonalSpot);
    case 'theme.style.vibrant':
      style(ColorStyle.vibrant);
    case 'theme.style.expressive':
      style(ColorStyle.expressive);
    case 'theme.style.fidelity':
      style(ColorStyle.fidelity);
    case 'theme.style.neutral':
      style(ColorStyle.neutral);
    case 'theme.style.monochrome':
      style(ColorStyle.monochrome);
    case 'theme.style.rainbow':
      style(ColorStyle.rainbow);
    case 'theme.style.fruitSalad':
      style(ColorStyle.fruitSalad);
    case 'window.tile.mosaic':
      tile(MosaicLayout.smartMosaic);
    case 'window.tile.masterStack':
      tile(MosaicLayout.masterStack);
    case 'window.tile.columns':
      tile(MosaicLayout.equalColumns);
    default:
      read(omniboxSessionProvider).router.daemonBridge?.runDaemonCommand(id);
  }
}
