import 'dart:async';

import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/shell.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../caption/mosaic_tiler.dart';
import '../color/scheme.dart';
import '../color/theme.dart';
import '../omnibox/omnibox_controller.dart';
import '../omnibox/omnibox_models.dart';
import '../preferences.dart';
import '../widgets/dismiss_all.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'launcher_body.dart';
import 'launcher_math.dart';

/// Host hook assigned when the shell launcher builds, allowing the top bar
/// launcher trigger and `ShellAction`s to open/focus the Omnibox.
VoidCallback? showHostLauncher;

/// Optional hook for `captureRegion` / `ocr` / `pickColor` commands once the
/// Capture overlay is wired in.
void Function(String mode)? onTriggerCapture;

/// Optional hook for toggling dark/light theme or reloading `dmy-daemon` config.
VoidCallback? onTriggerReloadConfig;

/// Set of lowercase application IDs with an active user window, used to render
/// `6x3px` (`14x3px` focused) running indicator bars beneath launcher icons.
final launcherRunningAppIdsProvider = Provider<Set<String>>((ref) {
  final windows = ref.watch(userAppWindowsProvider);
  return <String>{
    for (final w in windows)
      if (w.appId.isNotEmpty) w.appId.toLowerCase(),
  };
});

/// Material You Omnibox Launcher implementing [ShellLauncher].
///
/// Opens as a `560x640px` Liquid Glass popup (`topLeft`, `8px` from left,
/// `barThickness + 8px` from top) with true spring bead reveal, and smoothly
/// morphs into a centered `1040px` full-screen mode **without unmounting
/// `TextEditingController` or losing query/selection state**.
class MaterialYouLauncher extends ConsumerStatefulWidget {
  const MaterialYouLauncher({required this.launcher, super.key});

  final LauncherContext launcher;

  @override
  ConsumerState<MaterialYouLauncher> createState() =>
      _MaterialYouLauncherState();
}

class _MaterialYouLauncherState extends ConsumerState<MaterialYouLauncher>
    with SingleTickerProviderStateMixin {
  final GlobalKey<LauncherBodyState> _bodyKey = GlobalKey<LauncherBodyState>();

  /// 0 is the bead under the Apps button, 1 the open Omnibox.
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
  );
  var _closing = false;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _growTo(double target) {
    if (_reduceMotion) {
      _grow.value = target;
      if (target == 0 && mounted) setState(() => _closing = false);
      return;
    }
    springTo(
      _grow,
      target,
      velocity: _grow.velocity,
      spring: target > 0 ? LiquidSprings.growIn : LiquidSprings.growOut,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: target > 0
          ? 'material_you_launcher_open'
          : 'material_you_launcher_close',
    ).whenCompleteOrCancel(() {
      if (mounted && target == 0 && !widget.launcher.visible) {
        setState(() => _closing = false);
      }
    });
  }

  void _applyPendingModeIfAny() {
    final mode = pendingOmniboxMode;
    if (mode != null) {
      pendingOmniboxMode = null;
      ref.read(omniboxSessionProvider).openMode(mode);
    }
  }

  @override
  void initState() {
    super.initState();
    OpenSurfaces.register(this, () {
      if (widget.launcher.visible) widget.launcher.onDismiss();
    });
    showHostLauncher = widget.launcher.onEnter;
    if (widget.launcher.visible) {
      _applyPendingModeIfAny();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _growTo(1);
        widget.launcher.searchFocusNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant MaterialYouLauncher oldWidget) {
    super.didUpdateWidget(oldWidget);
    showHostLauncher = widget.launcher.onEnter;
    if (widget.launcher.visible && !oldWidget.launcher.visible) {
      final mode = pendingOmniboxMode;
      if (mode != null) {
        pendingOmniboxMode = null;
        ref.read(omniboxSessionProvider).openMode(mode);
      } else if (!_closing) {
        _bodyKey.currentState?.reset();
      }
      _closing = false;
      _growTo(1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.launcher.searchFocusNode.requestFocus();
      });
    } else if (!widget.launcher.visible && oldWidget.launcher.visible) {
      _closing = true;
      _growTo(0);
      widget.launcher.onExit();
    }
  }

  @override
  void dispose() {
    OpenSurfaces.unregister(this);
    if (identical(showHostLauncher, widget.launcher.onEnter)) {
      showHostLauncher = null;
    }
    _grow.dispose();
    super.dispose();
  }

  void _executeCommand(String commandId) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final prefsNotifier = ref.read(materialYouPreferencesProvider.notifier);
    final power = ref.read(sessionPowerProvider.notifier);

    switch (commandId) {
      case 'system.lock':
        power.request(SessionPowerAction.lock);
      case 'system.sleep':
        power.request(SessionPowerAction.suspend);
      case 'system.reboot':
        power.request(SessionPowerAction.reboot);
      case 'system.shutdown':
        power.request(SessionPowerAction.powerOff);
      case 'theme.toggleDark':
        final pref = ref
            .read(shellSettingsProvider)
            .appearance
            .colorSchemePreference;
        ref
            .read(shellSettingsProvider.notifier)
            .setColorSchemePreference(
              pref.effectiveBrightness == Brightness.dark
                  ? DesktopColorSchemePreference.preferLight
                  : DesktopColorSchemePreference.preferDark,
            );
      case 'theme.style.tonalSpot':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.tonalSpot));
      case 'theme.style.vibrant':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.vibrant));
      case 'theme.style.expressive':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.expressive));
      case 'theme.style.fidelity':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.fidelity));
      case 'theme.style.neutral':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.neutral));
      case 'theme.style.monochrome':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.monochrome));
      case 'theme.style.rainbow':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.rainbow));
      case 'theme.style.fruitSalad':
        prefsNotifier.update(prefs.copyWith(colorStyle: ColorStyle.fruitSalad));
      case 'window.tile.mosaic':
        unawaited(tileActiveWorkspace(ref, layout: MosaicLayout.smartMosaic));
      case 'window.tile.masterStack':
        unawaited(tileActiveWorkspace(ref, layout: MosaicLayout.masterStack));
      case 'window.tile.columns':
        unawaited(tileActiveWorkspace(ref, layout: MosaicLayout.equalColumns));
      case 'capture.region':
        onTriggerCapture?.call('region');
      case 'capture.ocr':
        onTriggerCapture?.call('ocr');
      case 'capture.pickColor':
        onTriggerCapture?.call('pickColor');
      case 'daemon.reloadConfig':
        onTriggerReloadConfig?.call();
      default:
        ref
            .read(omniboxSessionProvider)
            .router
            .daemonBridge
            ?.runDaemonCommand(commandId);
    }
    widget.launcher.onDismiss();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.launcher.visible;
    if (!visible && !_closing) {
      return const SizedBox.shrink();
    }

    final prefs = ref.watch(materialYouPreferencesProvider);
    final fullScreen = prefs.launcherFullScreen;
    final windows = ref.watch(userAppWindowsProvider);
    final foregroundId = ref.watch(
      shellControllerProvider.select((s) => s.foregroundWindow?.windowId),
    );
    final runningIds = ref.watch(launcherRunningAppIdsProvider);
    final media = ref.watch(mediaPlaybackProvider).value;
    final notifications = ref.watch(desktopNotificationsProvider);
    final clockNow = ref.watch(clockProvider).value ?? DateTime.now();
    final bridge = ref.read(denialBridgeProvider);

    final focusedAppIds = <String>{
      for (final w in windows)
        if (w.windowId == foregroundId && w.appId.isNotEmpty)
          w.appId.toLowerCase(),
    };

    final mediaSnapshot = (media != null && media.available)
        ? LauncherMediaSnapshot(
            title: media.title,
            artist: media.artistLabel,
            playing: media.playing,
            identity: media.identity,
          )
        : null;

    final notificationSnapshots = <LauncherNotificationSnapshot>[
      for (final record in notifications.history)
        if (record.unread)
          LauncherNotificationSnapshot(
            id: record.notification.id,
            title: record.notification.summary,
            body: record.notification.body,
            appName: record.notification.appName,
            desktopEntry: record.notification.desktopEntry,
          ),
      for (final record in notifications.history)
        if (!record.unread)
          LauncherNotificationSnapshot(
            id: record.notification.id,
            title: record.notification.summary,
            body: record.notification.body,
            appName: record.notification.appName,
            desktopEntry: record.notification.desktopEntry,
          ),
    ];

    final windowSnapshots = <LauncherWindowSnapshot>[
      for (final w in windows)
        if (w.appId.isNotEmpty || w.title.isNotEmpty)
          LauncherWindowSnapshot(
            windowId: w.windowId,
            appId: w.appId,
            title: w.title,
          ),
    ];

    final omniboxWindows = <OmniboxWindowItem>[
      for (final w in windows)
        if (w.appId.isNotEmpty || w.title.isNotEmpty)
          OmniboxWindowItem(
            windowId: w.windowId,
            appId: w.appId,
            title: w.title,
            workspaceId: w.workspaceId,
            focused: w.windowId == foregroundId,
            minimized: w.minimized,
          ),
    ];

    final footerSubtitle = _buildFooterSubtitle(
      clockNow: clockNow,
      unreadCount: notifications.unreadCount,
      runningCount: windows.length,
    );

    final data = LauncherData.of(
      widget.launcher,
      runningAppIds: runningIds,
      focusedAppIds: focusedAppIds,
      media: mediaSnapshot,
      notifications: notificationSnapshots,
      runningWindows: windowSnapshots,
      omniboxWindows: omniboxWindows,
      now: clockNow,
      footerSubtitle: footerSubtitle,
      onToggleMedia: mediaSnapshot == null
          ? null
          : () => unawaited(ref.read(mediaPlayerServiceProvider).playPause()),
      onFocusWindow: (windowId) {
        for (final w in windows) {
          if (w.windowId == windowId) {
            ref.read(shellControllerProvider.notifier).focusWindow(w);
            widget.launcher.onDismiss();
            return;
          }
        }
      },
      onCloseWindow: (windowId) {
        for (final w in windows) {
          if (w.windowId == windowId) {
            bridge.closeWindow(w);
            return;
          }
        }
      },
      onSnapWindow: (windowId, rightHalf) {
        for (final w in windows) {
          if (w.windowId == windowId) {
            unawaited(
              bridge.placeWindow(
                w,
                DenialWindowPlace.area(
                  rightHalf
                      ? const Rect.fromLTWH(0.5, 0, 0.5, 1)
                      : const Rect.fromLTWH(0, 0, 0.5, 1),
                ),
              ),
            );
            return;
          }
        }
      },
      onExecuteCommand: _executeCommand,
      onActivateNotification: (notificationId, appId) {
        ref
            .read(desktopNotificationsProvider.notifier)
            .invokeDefaultAction(notificationId);
        if (appId != null && appId.isNotEmpty) {
          final lower = appId.toLowerCase();
          for (final app in widget.launcher.applications) {
            if (app.id.toLowerCase() == lower ||
                app.id.toLowerCase().contains(lower)) {
              widget.launcher.onLaunch(app.id);
              return;
            }
          }
        }
        widget.launcher.onDismiss();
      },
    );

    return MaterialYouScope(
      child: Builder(
        builder: (context) {
          final density = MaterialYouScope.of(context).density;
          _keepPlacement(
            screen: MediaQuery.sizeOf(context),
            barHeight: density.barHeight,
            fullScreen: fullScreen,
          );
          final radius = context.shellTheme.panelRadius;
          return IgnorePointer(
            ignoring: !visible,
            child: BeadRevealScope(
              grow: _grow,
              child: SizedBox.expand(
                child: GlassBox(
                  radius: radius,
                  tier: GlassTier.panel,
                  // Denial's host already blurs behind the launcher box; avoid
                  // double-glass backdrop passes.
                  blur: false,
                  borderRadius: BorderRadius.circular(radius),
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: LauncherBody(
                      key: _bodyKey,
                      data: data,
                      searchFocusNode: widget.launcher.searchFocusNode,
                      onDismissed: () {
                        unawaited(
                          Future<void>.microtask(widget.launcher.onDismiss),
                        );
                      },
                      fullScreen: fullScreen,
                      onToggleFullScreen: () {
                        final next = !fullScreen;
                        ref.read(omniboxSessionProvider).setFullScreen(next);
                        ref
                            .read(materialYouPreferencesProvider.notifier)
                            .update(prefs.copyWith(launcherFullScreen: next));
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Coordinates Denial's `overlays.launcher` placement cleanly: `560x640px`
  /// popup at `topLeft` (`barHeight + 8`), or centered full-screen mode.
  void _keepPlacement({
    required Size screen,
    required double barHeight,
    required bool fullScreen,
  }) {
    if (ref.read(shellSettingsSyncStatusProvider).phase !=
        ShellSettingsSyncPhase.ready) {
      return;
    }
    final current = ref.read(shellSettingsProvider).overlays.launcher;
    final wanted = launcherPlacement(
      current: current,
      screenWidth: screen.width,
      screenHeight: screen.height,
      barHeight: barHeight,
      fullScreen: fullScreen,
    );
    if (wanted == current) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = ref.read(shellSettingsProvider);
      if (settings.overlays.launcher == wanted) return;
      ref
          .read(shellSettingsProvider.notifier)
          .setOverlayPlacement(ShellOverlaySurface.launcher, wanted);
    });
  }
}

/// Computes Denial's host placement for the Omnibox (`560x640px` popup at
/// `topLeft`, `barHeight + 8`, or centered full-screen).
ShellPopupPlacement launcherPlacement({
  required ShellPopupPlacement current,
  required double screenWidth,
  required double screenHeight,
  required double barHeight,
  required bool fullScreen,
}) {
  if (fullScreen) {
    return current.copyWith(
      anchor: ShellPopupAnchor.center,
      width: 100000,
      height: 100000,
      margin: barHeight + 8,
    );
  }
  final bounds = launcherDrawerBounds(
    screenWidth: screenWidth,
    screenHeight: screenHeight,
    barHeight: barHeight,
    fullScreen: false,
  );
  return current.copyWith(
    anchor: ShellPopupAnchor.topLeft,
    width: bounds.width,
    height: bounds.height,
    margin: barHeight + 8,
  );
}

String _buildFooterSubtitle({
  required DateTime clockNow,
  required int unreadCount,
  required int runningCount,
}) {
  final clock = formatLauncherClock(clockNow);
  if (unreadCount > 0) {
    return '$clock · $unreadCount unread';
  }
  if (runningCount > 0) {
    return '$clock · $runningCount open';
  }
  return clock;
}
