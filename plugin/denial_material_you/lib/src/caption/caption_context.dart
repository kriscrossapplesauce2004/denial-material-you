import 'package:flutter/widgets.dart';

import 'mosaic_tiler_math.dart';
import 'snap_layout_math.dart';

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
    this.workspaceId = 1,
    this.workspaceCount = 1,
    this.alwaysOnTop,
    this.onToggleAlwaysOnTop,
    this.onSnapZone,
    this.onTileWorkspace,
    this.onMoveToWorkspace,
    this.middleClickAction = CaptionMiddleClickAction.none,
    this.onMiddleClick,
    this.scrollAction = CaptionScrollAction.none,
    this.onScroll,
    this.onDragGlobalUpdate,
    this.buildAppIcon,
  });

  /// Opaque window identity, stable for the window's life.
  final int windowId;

  /// Localized title; may be empty.
  final String title;
  final String appId;

  /// Whether the window has keyboard focus.
  final bool active;

  /// Whether the window fills its work area.
  final bool maximized;

  /// Whether the shell runs a touch-first profile (`44 px` vs `36 px`).
  final bool touchFirst;

  /// The caption height in logical pixels.
  final double height;

  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximize;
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

  /// Moves the window to a one-based workspace on its monitor.
  final ValueChanged<int>? onMoveToWorkspace;

  /// Action triggered on middle-click over the caption bar.
  final CaptionMiddleClickAction middleClickAction;
  final VoidCallback? onMiddleClick;

  /// Action triggered on mouse-wheel scroll over the caption bar.
  final CaptionScrollAction scrollAction;
  final ValueChanged<double>? onScroll;

  /// Global pointer position updates during title-bar drag for snap ghosts.
  final ValueChanged<Offset>? onDragGlobalUpdate;

  /// Builds the application icon at [size] logical pixels when available.
  final Widget Function(BuildContext context, double size)? buildAppIcon;
}
