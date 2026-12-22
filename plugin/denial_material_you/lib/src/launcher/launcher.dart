import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/launcher.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/shell.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_catalog.dart';
import '../bar/bar.dart' show shelfHeight;
import '../caption/mosaic_tiler.dart';
import '../color/theme.dart';
import '../omnibox/omnibox_controller.dart';
import '../omnibox/omnibox_models.dart';
import '../preferences.dart';
import '../widgets/dismiss_all.dart';
import '../widgets/motion.dart';
import 'launcher_body.dart';
import 'launcher_math.dart';

/// Host hook assigned when the shell launcher builds, allowing the top bar
/// launcher trigger and `ShellAction`s to open/focus the Omnibox.
VoidCallback? showHostLauncher;

/// Set of lowercase application IDs with an active user window, used to render
/// `6x3px` (`14x3px` focused) running indicator bars beneath launcher icons.
final launcherRunningAppIdsProvider = Provider<Set<String>>((ref) {
  final windows = ref.watch(userAppWindowsProvider);
  return <String>{
    for (final w in windows)
      if (w.appId.isNotEmpty) w.appId.toLowerCase(),
  };
});

/// The Googlebook launcher: a solid sheet in the middle of the screen, just
/// above the shelf, with a search pill and every app in six columns. The
/// desktop dims behind it. Typing searches the Omnibox.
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

  /// 0 is behind the shelf, 1 open.
  late final AnimationController _grow = AnimationController.unbounded(
    vsync: this,
  );
  final _portal = OverlayPortalController()..show();
  var _closing = false;

  /// Quick, and settles without bouncing: the sheet travels its full height.
  static final _rise = LiquidSprings.of(300, 0.95);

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
      spring: target > 0 ? _rise : LiquidSprings.growOut,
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
      // Denial builds the launcher anew for each opening, so start it clean.
      // After the frame: listeners can't rebuild during this one.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (pendingOmniboxMode == null) {
          ref.read(omniboxSessionProvider).reset();
        } else {
          _applyPendingModeIfAny();
        }
      });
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
        if (!mounted) return;
        widget.launcher.searchFocusNode.requestFocus();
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
      case 'settings.wifi' ||
          'settings.bluetooth' ||
          'settings.display' ||
          'settings.power':
        openSettingsPage(ref.read, commandId.substring('settings.'.length));
      case 'desktop.wallpaper':
        unawaited(ref.read(denialBridgeProvider).openWallpaperSelector());
      case 'capture.screenshot':
        final bridge = ref.read(denialBridgeProvider);
        // Once the launcher is out of the picture.
        Timer(const Duration(milliseconds: 450), bridge.takeScreenshot);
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

    final windows = ref.watch(userAppWindowsProvider);
    final foregroundId = ref.watch(
      shellControllerProvider.select((s) => s.foregroundWindow?.windowId),
    );
    final runningIds = ref.watch(launcherRunningAppIdsProvider);
    final clockNow = ref.watch(clockProvider).value ?? DateTime.now();
    final bridge = ref.read(denialBridgeProvider);

    final focusedAppIds = <String>{
      for (final w in windows)
        if (w.windowId == foregroundId && w.appId.isNotEmpty)
          w.appId.toLowerCase(),
    };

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

    final desktopApps = ref.watch(desktopAppsProvider);
    final data = LauncherData.of(
      widget.launcher,
      runningAppIds: runningIds,
      focusedAppIds: focusedAppIds,
      omniboxWindows: omniboxWindows,
      now: clockNow,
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
      shortcuts: {
        for (final MapEntry(:key, value: app) in desktopApps.entries)
          if (app.actions.isNotEmpty)
            key: [
              for (final action in app.actions)
                (id: action.id, name: action.name),
            ],
      },
      onShortcut: (appId, shortcutId) {
        final app = desktopApps[appId];
        final action = app?.actions
            .where((action) => action.id == shortcutId)
            .firstOrNull;
        if (app != null && action != null)
          runAppShortcut(ref.read, app, action);
        widget.launcher.onDismiss();
      },
      onOpenFile: (path) {
        bridge.launchApplication(['xdg-open', path]);
        widget.launcher.onDismiss();
      },
      onShowFile: (path) {
        unawaited(showInFolder(ref.read, path));
        widget.launcher.onDismiss();
      },
      onSearchWeb: (query) {
        bridge.launchApplication([
          'xdg-open',
          Uri.https('www.google.com', '/search', {'q': query}).toString(),
        ]);
        widget.launcher.onDismiss();
      },
    );

    final layout = ref.watch(displayLayoutProvider);
    final output = layout?.systemBarOutput;
    final scale = output == null ? 1.0 : layout!.shellScaleOf(output.monitorId);
    final screen =
        output?.logicalRect ?? Offset.zero & MediaQuery.sizeOf(context);
    final size = screen.size / scale;
    _keepPlacement(screen: size);

    // The sheet rises from behind the shelf and dims the desktop, which
    // Denial's own launcher box can't do, so it has its own layer and
    // Denial's box has nothing to show.
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (context) => Stack(
        children: [
          Positioned.fromRect(
            rect: screen,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox.fromSize(
                size: size,
                child: MaterialYouScope(
                  child: Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        right: 0,
                        bottom: shelfHeight,
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _grow,
                            builder: (context, _) => ColoredBox(
                              color: Colors.black.withValues(
                                alpha:
                                    LauncherSheetMetrics.dim *
                                    _grow.value.clamp(0.0, 1.0),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fromRect(
                        rect: launcherSheetRect(size),
                        child: IgnorePointer(
                          ignoring: !visible,
                          child: ShellInputRegion(
                            debugLabel: 'Material You launcher',
                            active: visible,
                            keyboardPolicy: visible
                                ? ShellKeyboardPolicy.capture
                                : ShellKeyboardPolicy.none,
                            child: MouseRegion(
                              // Keeps the launcher open when hovering the
                              // screen edge opened it.
                              onEnter: (_) => widget.launcher.onEnter(),
                              child: BeadRevealScope(
                                grow: _grow,
                                child: _LauncherSheet(
                                  grow: _grow,
                                  child: LauncherBody(
                                    key: _bodyKey,
                                    data: data,
                                    searchFocusNode:
                                        widget.launcher.searchFocusNode,
                                    onDismissed: () {
                                      unawaited(
                                        Future<void>.microtask(
                                          widget.launcher.onDismiss,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      child: _ClearHostBox(visible: visible),
    );
  }

  /// Keeps Denial's `overlays.launcher` box the size of the sheet.
  void _keepPlacement({required Size screen}) {
    if (ref.read(shellSettingsSyncStatusProvider).phase !=
        ShellSettingsSyncPhase.ready) {
      return;
    }
    final current = ref.read(shellSettingsProvider).overlays.launcher;
    final wanted = launcherPlacement(
      current: current,
      screenWidth: screen.width,
      screenHeight: screen.height,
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

/// Where the sheet sits on a [screen]: in the middle, just above the shelf.
Rect launcherSheetRect(Size screen) {
  const side = LauncherSheetMetrics.sideMargin;
  const bottom = shelfHeight + LauncherSheetMetrics.aboveShelf;
  final width = math.max(
    0.0,
    math.min(LauncherSheetMetrics.width, screen.width - 2 * side),
  );
  final height = math.max(
    0.0,
    math.min(LauncherSheetMetrics.height, screen.height - 2 * bottom),
  );
  final left = (screen.width - width) / 2;
  return Rect.fromLTWH(left, screen.height - bottom - height, width, height);
}

/// Denial's own launcher box. Nothing is drawn in it, but it keeps the
/// sheet's size so Denial's stock launcher fits there too.
ShellPopupPlacement launcherPlacement({
  required ShellPopupPlacement current,
  required double screenWidth,
  required double screenHeight,
}) {
  final sheet = launcherSheetRect(Size(screenWidth, screenHeight));
  return current.copyWith(
    anchor: ShellPopupAnchor.bottomCenter,
    width: sheet.width,
    height: sheet.height,
    margin: shelfHeight + 12,
  );
}

/// Fills Denial's launcher box and turns off the blur Denial puts behind it.
/// If Denial ever builds the box another way this does nothing.
class _ClearHostBox extends LeafRenderObjectWidget {
  const _ClearHostBox({required this.visible});

  /// Denial rebuilds its blur when this changes.
  final bool visible;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderClearHostBox();

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      renderObject.markNeedsLayout();
}

class _RenderClearHostBox extends RenderBox {
  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    // The blur sits a few levels up, inside the same panel.
    RenderObject? box = parent;
    for (var i = 0; i < 12 && box != null; i++, box = box.parent) {
      if (box is RenderBackdropFilter) {
        box.enabled = false;
        return;
      }
    }
  }
}

/// The solid sheet. It rises from behind the shelf, so it is cut off at the shelf's top edge.
class _LauncherSheet extends StatelessWidget {
  const _LauncherSheet({required this.grow, required this.child});

  final Animation<double> grow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final sheet = Material(
      color: sys.launcher,
      child: SizedBox.expand(child: child),
    );
    return ClipRect(
      clipper: const _AboveShelf(),
      child: AnimatedBuilder(
        animation: grow,
        builder: (context, child) => FractionalTranslation(
          translation: Offset(0, 1 - grow.value),
          child: Transform.translate(
            offset: Offset(
              0,
              LauncherSheetMetrics.aboveShelf * (1 - grow.value),
            ),
            child: child,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(LauncherSheetMetrics.radius),
          child: sheet,
        ),
      ),
    );
  }
}

/// Everything from well above the sheet down to the shelf.
class _AboveShelf extends CustomClipper<Rect> {
  const _AboveShelf();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    -LauncherSheetMetrics.aboveShelf,
    size.width,
    size.height + LauncherSheetMetrics.aboveShelf,
  );

  @override
  bool shouldReclip(_AboveShelf oldClipper) => false;
}
