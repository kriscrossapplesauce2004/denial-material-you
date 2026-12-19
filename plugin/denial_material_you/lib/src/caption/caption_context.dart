import 'package:flutter/widgets.dart';

import 'mosaic_tiler_math.dart';
import 'snap_layout_math.dart';

/// Another open window belonging to the same application, surfaced in the
/// Googlebook window menu and cycled via title-bar scroll.
@immutable
final class CaptionSiblingWindow {
  const CaptionSiblingWindow({
    required this.objectId,
    required this.title,
    required this.current,
    this.minimized = false,
  });

  final int objectId;
  final String title;
  final bool current;
  final bool minimized;
}

/// A display output target for multi-monitor window placement.
@immutable
final class CaptionOutputTarget {
  const CaptionOutputTarget({
    required this.monitorId,
    required this.label,
    required this.current,
  });

  final int monitorId;
  final String label;
  final bool current;
}

/// Current window data and actions for one caption. Rebuilt when any field
/// changes.
@immutable
class WindowCaptionContext {
  const WindowCaptionContext({
    required this.windowId,
    required this.title,
    required this.appId,
    required this.active,
    required this.maximized,
    required this.touchFirst,
    required this.height,
    required this.onMinimize,
    required this.onToggleMaximize,
    required this.onClose,
    required this.onMoveStart,
    this.onActivate,
    required this.onMoveUpdate,
    required this.onMoveEnd,
    required this.onOpenWindowMenu,
    this.appName,
    this.fullscreen = false,
    this.onToggleFullscreen,
    this.onCenterWindow,
    this.onMinimizeOthers,
    this.onNewWindow,
    this.onNavigateBack,
    this.workspaceId = 1,
    this.workspaceCount = 1,
    this.alwaysOnTop,
    this.onToggleAlwaysOnTop,
    this.onSnapZone,
    this.onTileWorkspace,
    this.onMoveToWorkspace,
    this.onMoveToWorkspaceQuiet,
    this.outputs = const <CaptionOutputTarget>[],
    this.onMoveToOutput,
    this.siblingWindows = const <CaptionSiblingWindow>[],
    this.onFocusSibling,
    this.middleClickAction = CaptionMiddleClickAction.none,
    this.onMiddleClick,
    this.scrollAction = CaptionScrollAction.none,
    this.onScroll,
    this.onDragGlobalUpdate,
    this.onMoveStartAt,
    this.buildAppIcon,
  });

  /// Opaque window identity, stable for the window's life.
  final int windowId;

  /// Localized title; may be empty.
  final String title;
  final String appId;

  /// Clean resolved application name (e.g. `Files`, `Terminal`) for the
  /// leading Googlebook app menu pill.
  final String? appName;

  /// Whether the window has keyboard focus.
  final bool active;

  /// Whether the window fills its work area.
  final bool maximized;

  /// Whether the window is currently fullscreen.
  final bool fullscreen;

  /// Whether the shell runs a touch-first profile (`44 px` vs `36 px`).
  final bool touchFirst;

  /// The caption height in logical pixels.
  final double height;

  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximize;
  final VoidCallback? onToggleFullscreen;
  final VoidCallback? onCenterWindow;
  final VoidCallback? onMinimizeOthers;
  final VoidCallback? onNewWindow;
  final VoidCallback? onNavigateBack;
  final VoidCallback onClose;

  /// A move drag: call [onMoveStart] once on pointer down or drag start,
  /// [onMoveUpdate] with each logical-pixel delta, then [onMoveEnd].
  final VoidCallback onMoveStart;

  /// Focuses and raises the window on every press of the title bar.
  final VoidCallback? onActivate;
  final ValueChanged<Offset> onMoveUpdate;
  final VoidCallback onMoveEnd;

  /// Opens the host's window menu at a global position.
  final ValueChanged<Offset> onOpenWindowMenu;

  /// One-based workspace the window is currently on.
  final int workspaceId;

  /// Number of configured workspaces on the window's monitor (1 when disabled).
  final int workspaceCount;

  /// Whether this window is pinned above others (`null` when unsupported).
  final bool? alwaysOnTop;

  /// Toggles always-on-top when supported by the compositor.
  final VoidCallback? onToggleAlwaysOnTop;

  /// Snaps the window into a normalized `(0..1, 0..1)` zone within its
  /// monitor's work area, or null when the active layout owns tile geometry.
  final ValueChanged<Rect>? onSnapZone;

  /// Auto-tiles all visible windows on the active workspace.
  final ValueChanged<MosaicLayout>? onTileWorkspace;

  /// Moves the window to a one-based workspace on its monitor and follows it.
  final ValueChanged<int>? onMoveToWorkspace;

  /// Moves the window to a one-based workspace without switching viewports.
  final ValueChanged<int>? onMoveToWorkspaceQuiet;

  /// Available displays when running multi-monitor.
  final List<CaptionOutputTarget> outputs;

  /// Moves the window to the given [monitorId].
  final ValueChanged<int>? onMoveToOutput;

  /// All open windows belonging to this same application.
  final List<CaptionSiblingWindow> siblingWindows;

  /// Focuses the sibling window matching `objectId`.
  final ValueChanged<int>? onFocusSibling;

  /// Action triggered on middle-click over the caption bar.
  final CaptionMiddleClickAction middleClickAction;
  final VoidCallback? onMiddleClick;

  /// Action triggered on mouse-wheel scroll over the caption bar.
  final CaptionScrollAction scrollAction;
  final ValueChanged<double>? onScroll;

  /// Global pointer position updates during title-bar drag for snap ghosts.
  final ValueChanged<Offset>? onDragGlobalUpdate;

  /// Optional move-start hook receiving the exact global pointer position where
  /// the title-bar drag began, used to reconstruct pixel-accurate cursor coords
  /// during native compositor drags.
  final ValueChanged<Offset>? onMoveStartAt;

  /// Builds the application icon at [size] logical pixels when available.
  final Widget Function(BuildContext context, double size)? buildAppIcon;
}
