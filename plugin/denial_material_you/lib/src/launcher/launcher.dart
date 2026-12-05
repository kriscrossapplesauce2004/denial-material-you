import 'dart:async';

import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/shell_theme.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/shell.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/dismiss_all.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'launcher_body.dart';
import 'launcher_math.dart';

/// Host hook assigned when the shell launcher builds, allowing the top bar
/// launcher trigger to open/focus the application drawer.
VoidCallback? showHostLauncher;

/// Set of lowercase application IDs with an active user window, used to render
/// Material You running indicators on launcher tiles and rows.
final launcherRunningAppIdsProvider = Provider<Set<String>>((ref) {
  final windows = ref.watch(userAppWindowsProvider);
  return <String>{
    for (final w in windows)
      if (w.appId.isNotEmpty) w.appId.toLowerCase(),
  };
});

/// Material You launcher presentation implementing [ShellLauncher].
/// A `546 px` drawer under the bar's Apps button, or one filling the display.
/// Denial positions it and draws the glass behind it; the drawer keeps that
/// position in step with the full-screen choice through the launcher's
/// placement setting.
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

  /// 0 is the bead under the Apps button, 1 the open drawer. The drawer stays
  /// built while it springs back into the bead after the host hides it.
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

  @override
  void initState() {
    super.initState();
    OpenSurfaces.register(this, () {
      if (widget.launcher.visible) widget.launcher.onDismiss();
    });
    showHostLauncher = widget.launcher.onEnter;
    if (widget.launcher.visible) {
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
      if (!_closing) _bodyKey.currentState?.reset();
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

  @override
  Widget build(BuildContext context) {
    final visible = widget.launcher.visible;
    if (!visible && !_closing) {
      return const SizedBox.shrink();
    }

    final prefs = ref.watch(materialYouPreferencesProvider);
    final fullScreen = prefs.launcherFullScreen;
    final windows = ref.watch(userAppWindowsProvider);
    final runningIds = ref.watch(launcherRunningAppIdsProvider);
    final media = ref.watch(mediaPlaybackProvider).value;
    final notifications = ref.watch(desktopNotificationsProvider);
    final clockNow = ref.watch(clockProvider).value ?? DateTime.now();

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

    final footerSubtitle = _buildFooterSubtitle(
      clockNow: clockNow,
      unreadCount: notifications.unreadCount,
      runningCount: windows.length,
    );

    final data = LauncherData.of(
      widget.launcher,
      runningAppIds: runningIds,
      media: mediaSnapshot,
      notifications: notificationSnapshots,
      runningWindows: windowSnapshots,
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

    // Denial places the drawer and draws its glass around the box it gives
    // us; _keepPlacement points that box at the bar's Apps button (or the
    // whole display), and the drawer fills it.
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
                  // Denial's own glass is already behind the box.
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
                      onToggleFullScreen: () => ref
                          .read(materialYouPreferencesProvider.notifier)
                          .update(
                            prefs.copyWith(launcherFullScreen: !fullScreen),
                          ),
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

  /// Moves Denial's launcher box to where this drawer belongs, once the
  /// settings have loaded, and only when it is somewhere else.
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

/// Where Denial should put the launcher box: the panel just under the bar
/// at the Apps button's corner, or full screen with the same gap on every
/// side. The margin is shared by both axes, so it clears the bar. Keeps the
/// user's hover-trigger choice from [current].
ShellPopupPlacement launcherPlacement({
  required ShellPopupPlacement current,
  required double screenWidth,
  required double screenHeight,
  required double barHeight,
  required bool fullScreen,
}) {
  if (fullScreen) {
    // Denial clamps an oversized box to the display minus the margin.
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
    margin: barHeight + 10,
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
