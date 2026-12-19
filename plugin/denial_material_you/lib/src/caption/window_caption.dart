import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../color/theme.dart';
import '../widgets/app_icon_disc.dart';
import '../widgets/dismiss_all.dart';
import '../widgets/expressive_shape.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'caption_context.dart';
import 'mosaic_tiler_math.dart';
import 'snap_layout_math.dart';
import 'snap_layout_popup.dart';

/// Googlebook OS + Material 3 Expressive server-side window caption bar
/// (`36 px` pointer / `44 px` touch):
/// - Solid `sys.header` / `sys.headerInactive` chrome with smooth focus morph
/// - Leading Googlebook app menu pill (`AppIconDisc` + app name + rotating `▾`)
/// - Centered document subtitle (redundant app suffix stripped)
/// - Tactile M3E window controls (`−`, `□`/`❐`, `×`) with hover/right-click/
///   long-press 3 × 2 Snap Layout picker and right-click Minimise-others
/// - Middle-click minimize, scroll-wheel same-app window cycling, double-click
///   maximize, and full multi-monitor / multi-workspace window menu.
class MaterialYouWindowCaption extends StatefulWidget {
  const MaterialYouWindowCaption({required this.caption, super.key});

  final WindowCaptionContext caption;

  @override
  State<MaterialYouWindowCaption> createState() =>
      _MaterialYouWindowCaptionState();
}

class _MaterialYouWindowCaptionState extends State<MaterialYouWindowCaption> {
  final MenuController _menuController = MenuController();
  final GlobalKey _maximizeKey = GlobalKey();
  final GlobalKey _snapKey = GlobalKey();
  final GlobalKey _captionKey = GlobalKey();
  final _doubleClick = _CaptionDoubleClick();

  OverlayEntry? _snapEntry;
  Timer? _hoverOpenTimer;
  Timer? _hoverCloseTimer;
  Timer? _touchHoldTimer;
  bool _pointerOverMaximize = false;
  bool _pointerOverSnapPopup = false;
  bool _snapOpenedByHover = false;

  WindowCaptionContext get _c => widget.caption;

  String get _appLabel {
    final named = _c.appName?.trim() ?? '';
    if (named.isNotEmpty) return named;
    if (_c.title.trim().isNotEmpty) return _c.title.trim();
    if (_c.appId.trim().isNotEmpty) return _c.appId.trim();
    return 'Window';
  }

  String get _documentSubtitle =>
      formatCaptionDocumentTitle(appName: _appLabel, windowTitle: _c.title);

  String get _fullTitle =>
      _c.title.trim().isNotEmpty ? _c.title.trim() : _appLabel;

  @override
  void initState() {
    super.initState();
    OpenSurfaces.register(this, () {
      _dismissSnapPopup();
      if (_menuController.isOpen) _menuController.close();
    });
  }

  @override
  void didUpdateWidget(covariant MaterialYouWindowCaption oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.caption.windowId != _c.windowId || _c.onSnapZone == null) {
      _dismissSnapPopup();
    }
  }

  @override
  void deactivate() {
    _dismissSnapPopup(notifySetState: false);
    super.deactivate();
  }

  @override
  void dispose() {
    OpenSurfaces.unregister(this);
    _hoverOpenTimer?.cancel();
    _hoverCloseTimer?.cancel();
    _touchHoldTimer?.cancel();
    _snapEntry?.remove();
    _snapEntry = null;
    super.dispose();
  }

  void _openMenuAtGlobal(Offset globalPosition) {
    _dismissSnapPopup();
    final box = _captionKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      _menuController.open();
      return;
    }
    final local = box.globalToLocal(globalPosition);
    _menuController.open(
      position: Offset(local.dx.clamp(0.0, box.size.width), _c.height - 2),
    );
  }

  void _toggleMenuFromPill() {
    _dismissSnapPopup();
    if (_menuController.isOpen) {
      _menuController.close();
      return;
    }
    _menuController.open();
  }

  void _scheduleSnapPopupOnHover() {
    if (_c.onSnapZone == null) return;
    _pointerOverMaximize = true;
    _hoverCloseTimer?.cancel();
    if (_snapEntry != null) return;
    _hoverOpenTimer?.cancel();
    _hoverOpenTimer = Timer(const Duration(milliseconds: 360), () {
      if (mounted && _pointerOverMaximize) {
        _showSnapPopup(openedByHover: true);
      }
    });
  }

  void _startMaximizeTouchHold() {
    if (_c.onSnapZone == null) return;
    _touchHoldTimer?.cancel();
    _touchHoldTimer = Timer(const Duration(milliseconds: 420), () {
      if (mounted) _showSnapPopup();
    });
  }

  void _cancelMaximizeTouchHold() {
    _touchHoldTimer?.cancel();
  }

  void _scheduleSnapDismissOnExit() {
    _pointerOverMaximize = false;
    _hoverOpenTimer?.cancel();
    _scheduleCloseIfOutside();
  }

  void _scheduleCloseIfOutside() {
    if (!_snapOpenedByHover) return;
    _hoverCloseTimer?.cancel();
    _hoverCloseTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted &&
          _snapOpenedByHover &&
          !_pointerOverMaximize &&
          !_pointerOverSnapPopup) {
        _dismissSnapPopup();
      }
    });
  }

  void _showSnapPopup({GlobalKey? anchorKey, bool openedByHover = false}) {
    final onSnapZone = _c.onSnapZone;
    if (!mounted || onSnapZone == null) return;
    _hoverOpenTimer?.cancel();
    _hoverCloseTimer?.cancel();
    if (_snapEntry != null) {
      if (!openedByHover && _snapOpenedByHover) {
        _snapOpenedByHover = false;
      }
      return;
    }

    final maxBox =
        (anchorKey ?? _maximizeKey).currentContext?.findRenderObject()
            as RenderBox?;
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (maxBox == null || !maxBox.hasSize || overlayState == null) return;

    final overlayBox = overlayState.context.findRenderObject() as RenderBox?;
    final origin = maxBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final anchorGlobalRect = origin & maxBox.size;
    final screenSize = overlayBox?.size ?? MediaQuery.sizeOf(context);
    _snapOpenedByHover = openedByHover;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => MaterialYouScope(
        touch: _c.touchFirst,
        child: SnapLayoutPopup(
          anchorGlobalRect: anchorGlobalRect,
          screenSize: screenSize,
          windowTitle: _appLabel,
          maximized: _c.maximized,
          fullscreen: _c.fullscreen,
          onSelectZone: onSnapZone,
          onToggleMaximize: _c.onToggleMaximize,
          onToggleFullscreen: _c.onToggleFullscreen,
          onCenterWindow: _c.onCenterWindow,
          onTileAll: _c.onTileWorkspace != null
              ? () => _c.onTileWorkspace!(MosaicLayout.smartMosaic)
              : null,
          onDismiss: _dismissSnapPopup,
          onPointerEntered: () {
            _pointerOverSnapPopup = true;
            _hoverCloseTimer?.cancel();
          },
          onPointerExited: () {
            _pointerOverSnapPopup = false;
            _scheduleCloseIfOutside();
          },
        ),
      ),
    );
    _snapEntry = entry;
    overlayState.insert(entry);
    setState(() {});
  }

  void _dismissSnapPopup({bool notifySetState = true}) {
    _hoverOpenTimer?.cancel();
    _hoverCloseTimer?.cancel();
    _pointerOverSnapPopup = false;
    _snapOpenedByHover = false;
    final entry = _snapEntry;
    if (entry == null) return;
    _snapEntry = null;
    entry.remove();
    if (notifySetState && mounted) {
      setState(() {});
    }
  }

  void _handleDragSurfacePointerDown(PointerDownEvent event) {
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    _dismissSnapPopup();
    if (_doubleClick.press(
      event.timeStamp,
      event.position.dx,
      event.position.dy,
    )) {
      _c.onToggleMaximize();
      return;
    }
    // Hand off immediately to the compositor for zero-slop native drag while
    // recording the exact grab point for live edge/corner snap previews.
    if (_c.onMoveStartAt != null) {
      _c.onMoveStartAt!(event.position);
    } else {
      _c.onMoveStart();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final metrics = computeCaptionMetrics(
      touchFirst: _c.touchFirst,
      maximized: _c.maximized,
    );
    final buttonExtent = metrics.controlExtent;
    final subtitle = _documentSubtitle;
    final snapOpen = _snapEntry != null;
    final hasSnapButton = _c.onSnapZone != null;

    return SizedBox(
      key: _captionKey,
      height: _c.height,
      // A press anywhere on the bar, its buttons included, focuses the
      // window first: until a drag began, a click left the keyboard (and
      // Super+Q) on whichever window had it before.
      child: Listener(
        onPointerDown: (event) {
          _c.onActivate?.call();
          if (event.buttons == kMiddleMouseButton) {
            _handleMiddleClick();
          }
        },
        onPointerSignal: (signal) {
          if (signal is PointerScrollEvent &&
              _c.scrollAction != CaptionScrollAction.none) {
            _c.onScroll?.call(signal.scrollDelta.dy);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onSecondaryTapUp: (details) =>
              _openMenuAtGlobal(details.globalPosition),
          onLongPressStart: _c.touchFirst
              ? (details) => _openMenuAtGlobal(details.globalPosition)
              : null,
          child: SpringValue(
            value: _c.active ? 1.0 : 0.0,
            spring: LiquidSprings.layout,
            builder: (context, activeT, _) {
              final k = activeT.clamp(0.0, 1.0);
              final bg = Color.lerp(sys.headerInactive, sys.header, k)!;
              final inkAlpha = 0.60 + 0.40 * k;
              final ink = sys.onPanel.withValues(alpha: inkAlpha);
              final subtleInk = sys.onPanelVariant.withValues(
                alpha: 0.66 + 0.34 * k,
              );
              final bottomHairline = sys.onPanel.withValues(
                alpha: (sys.dark ? 0.08 : 0.09) * (0.55 + 0.45 * k),
              );

              return DecoratedBox(
                decoration: BoxDecoration(color: bg),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 1,
                      child: ColoredBox(color: bottomHairline),
                    ),
                    Padding(
                      padding: EdgeInsets.only(
                        left: metrics.horizontalPadding,
                        right: 6,
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final controlCount = hasSnapButton ? 4 : 3;
                          final controlsWidth =
                              buttonExtent * controlCount +
                              (controlCount - 1) * 2 +
                              8;
                          final showCenterSubtitle =
                              subtitle.isNotEmpty &&
                              constraints.maxWidth >= 360;
                          final maxPillWidth = showCenterSubtitle
                              ? (constraints.maxWidth * 0.32).clamp(
                                  106.0,
                                  230.0,
                                )
                              : (constraints.maxWidth - controlsWidth - 12)
                                    .clamp(80.0, 420.0);

                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              // Full-bar zero-slop drag & double-click surface
                              // sitting cleanly behind the interactive controls.
                              Positioned.fill(
                                child: Listener(
                                  behavior: HitTestBehavior.opaque,
                                  onPointerDown: _handleDragSurfacePointerDown,
                                  child: const SizedBox.expand(),
                                ),
                              ),
                              if (showCenterSubtitle)
                                IgnorePointer(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal:
                                          math.max(
                                            maxPillWidth,
                                            controlsWidth,
                                          ) +
                                          12,
                                    ),
                                    child: Text(
                                      subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.15,
                                        color: subtleInk,
                                        fontVariations: const [
                                          FontVariation('wght', 480),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              Row(
                                children: <Widget>[
                                  ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: maxPillWidth,
                                    ),
                                    child: MenuAnchor(
                                      controller: _menuController,
                                      onOpen: () {
                                        if (mounted) setState(() {});
                                      },
                                      onClose: () {
                                        if (mounted) setState(() {});
                                      },
                                      menuChildren: _buildMenuChildren(context),
                                      child: _CaptionAppPill(
                                        caption: _c,
                                        label: _appLabel,
                                        ink: ink,
                                        subtleInk: subtleInk,
                                        activeStrength: k,
                                        menuOpen: _menuController.isOpen,
                                        onPressed: _toggleMenuFromPill,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (hasSnapButton) ...[
                                    _CaptionControlButton(
                                      key: _snapKey,
                                      icon: const Icon(
                                        Icons.grid_view_rounded,
                                        size: 14.5,
                                      ),
                                      ink: subtleInk,
                                      activeStrength: k,
                                      highlighted: snapOpen,
                                      tooltip: 'Snap layouts',
                                      semanticLabel: 'Snap layouts',
                                      extent: buttonExtent,
                                      captionHeight: _c.height,
                                      hoverScale: 1.08,
                                      onPressed: () {
                                        if (snapOpen) {
                                          _dismissSnapPopup();
                                        } else {
                                          _showSnapPopup(anchorKey: _snapKey);
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 2),
                                  ],
                                  GestureDetector(
                                    onSecondaryTap: _c.onMinimizeOthers,
                                    child: _CaptionControlButton(
                                      icon: const Icon(
                                        Icons.remove_rounded,
                                        size: 16,
                                      ),
                                      ink: ink,
                                      activeStrength: k,
                                      tooltip: _c.onMinimizeOthers != null
                                          ? 'Minimise (right-click: hide others)'
                                          : 'Minimise',
                                      semanticLabel: 'Minimise',
                                      extent: buttonExtent,
                                      captionHeight: _c.height,
                                      hoverOffsetY: 1.5,
                                      onPressed: _c.onMinimize,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  MouseRegion(
                                    onEnter: (_) => _scheduleSnapPopupOnHover(),
                                    onExit: (_) => _scheduleSnapDismissOnExit(),
                                    child: Listener(
                                      onPointerDown: (e) {
                                        if (e.kind == PointerDeviceKind.touch) {
                                          _startMaximizeTouchHold();
                                        }
                                      },
                                      onPointerUp: (_) =>
                                          _cancelMaximizeTouchHold(),
                                      onPointerCancel: (_) =>
                                          _cancelMaximizeTouchHold(),
                                      child: GestureDetector(
                                        onLongPress: _c.onSnapZone != null
                                            ? _showSnapPopup
                                            : null,
                                        onSecondaryTap: _c.onSnapZone != null
                                            ? _showSnapPopup
                                            : null,
                                        child: _CaptionControlButton(
                                          key: _maximizeKey,
                                          icon: Icon(
                                            _c.maximized
                                                ? Icons.filter_none_rounded
                                                : Icons.crop_square_rounded,
                                            size: _c.maximized ? 13.5 : 14.5,
                                          ),
                                          ink: ink,
                                          activeStrength: k,
                                          highlighted: snapOpen,
                                          tooltip: _c.onSnapZone != null
                                              ? '${_c.maximized ? 'Restore' : 'Maximise'} (hover/right-click: snap)'
                                              : (_c.maximized
                                                    ? 'Restore'
                                                    : 'Maximise'),
                                          semanticLabel: _c.maximized
                                              ? 'Restore'
                                              : 'Maximise',
                                          extent: buttonExtent,
                                          captionHeight: _c.height,
                                          hoverScale: 1.08,
                                          onPressed: () {
                                            _dismissSnapPopup();
                                            _c.onToggleMaximize();
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  _CaptionCloseButton(
                                    ink: ink,
                                    activeStrength: k,
                                    extent: buttonExtent,
                                    captionHeight: _c.height,
                                    onPressed: _c.onClose,
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _handleMiddleClick() {
    switch (_c.middleClickAction) {
      case CaptionMiddleClickAction.none:
        return;
      case CaptionMiddleClickAction.close:
        _c.onClose();
      case CaptionMiddleClickAction.minimize:
        _c.onMinimize();
      case CaptionMiddleClickAction.lower:
        _c.onMiddleClick?.call();
    }
  }

  List<Widget> _buildMenuChildren(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onSnapZone = _c.onSnapZone;
    final onTileWorkspace = _c.onTileWorkspace;
    final onToggleAlwaysOnTop = _c.onToggleAlwaysOnTop;
    final onMoveToWorkspace = _c.onMoveToWorkspace;
    final onMoveToWorkspaceQuiet = _c.onMoveToWorkspaceQuiet;
    final showWorkspaces =
        _c.workspaceCount > 1 &&
        (onMoveToWorkspace != null || onMoveToWorkspaceQuiet != null);
    final showOutputs = _c.outputs.length > 1 && _c.onMoveToOutput != null;
    final showSiblings =
        _c.siblingWindows.length > 1 && _c.onFocusSibling != null;

    return shellMenu('material_you_window_menu', <Widget>[
      if (showSiblings) ...<Widget>[
        SubmenuButton(
          leadingIcon: const Icon(Icons.layers_outlined, size: 18),
          menuChildren: <Widget>[
            for (final sibling in _c.siblingWindows)
              MenuItemButton(
                leadingIcon: sibling.current
                    ? const Icon(Icons.check_rounded, size: 16)
                    : Icon(
                        sibling.minimized
                            ? Icons.minimize_rounded
                            : Icons.web_asset_rounded,
                        size: 16,
                      ),
                onPressed: sibling.current
                    ? null
                    : () => _c.onFocusSibling!(sibling.objectId),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: Text(
                    sibling.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
          child: Text('Windows (${_c.siblingWindows.length})'),
        ),
      ],
      if (_c.onNewWindow != null)
        MenuItemButton(
          leadingIcon: const Icon(Icons.add_box_outlined, size: 18),
          onPressed: _c.onNewWindow,
          child: const Text('New window'),
        ),
      if (showSiblings || _c.onNewWindow != null) const Divider(height: 8),
      if (onSnapZone != null) ...<Widget>[
        MenuItemButton(
          leadingIcon: const Icon(
            Icons.align_horizontal_left_rounded,
            size: 18,
          ),
          onPressed: () => onSnapZone(const Rect.fromLTWH(0, 0, 0.5, 1)),
          child: const Text('Snap left'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(
            Icons.align_horizontal_right_rounded,
            size: 18,
          ),
          onPressed: () => onSnapZone(const Rect.fromLTWH(0.5, 0, 0.5, 1)),
          child: const Text('Snap right'),
        ),
        if (_c.onCenterWindow != null)
          MenuItemButton(
            leadingIcon: const Icon(
              Icons.center_focus_strong_rounded,
              size: 18,
            ),
            onPressed: _c.onCenterWindow,
            child: const Text('Center window'),
          ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.grid_view_rounded, size: 18),
          onPressed: _showSnapPopup,
          child: const Text('Snap layouts…'),
        ),
      ],
      if (onTileWorkspace != null)
        SubmenuButton(
          leadingIcon: const Icon(Icons.dashboard_rounded, size: 18),
          menuChildren: <Widget>[
            MenuItemButton(
              onPressed: () => onTileWorkspace(MosaicLayout.smartMosaic),
              child: const Text('Grid'),
            ),
            MenuItemButton(
              onPressed: () => onTileWorkspace(MosaicLayout.masterStack),
              child: const Text('Main and side'),
            ),
            MenuItemButton(
              onPressed: () => onTileWorkspace(MosaicLayout.equalColumns),
              child: const Text('Columns'),
            ),
          ],
          child: const Text('Tile workspace'),
        ),
      MenuItemButton(
        leadingIcon: Icon(
          _c.maximized
              ? Icons.close_fullscreen_rounded
              : Icons.open_in_full_rounded,
          size: 18,
        ),
        onPressed: _c.onToggleMaximize,
        child: Text(_c.maximized ? 'Restore' : 'Maximise'),
      ),
      if (_c.onToggleFullscreen != null)
        MenuItemButton(
          leadingIcon: Icon(
            _c.fullscreen
                ? Icons.fullscreen_exit_rounded
                : Icons.fullscreen_rounded,
            size: 18,
          ),
          trailingIcon: Text(
            'F11',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          onPressed: _c.onToggleFullscreen,
          child: Text(_c.fullscreen ? 'Exit fullscreen' : 'Fullscreen'),
        ),
      if (_c.onMinimizeOthers != null)
        MenuItemButton(
          leadingIcon: const Icon(Icons.filter_center_focus_rounded, size: 18),
          onPressed: _c.onMinimizeOthers,
          child: const Text('Focus only this window'),
        ),
      if (onToggleAlwaysOnTop != null)
        MenuItemButton(
          leadingIcon: Icon(
            _c.alwaysOnTop == true
                ? Icons.push_pin_rounded
                : Icons.push_pin_outlined,
            size: 18,
          ),
          onPressed: onToggleAlwaysOnTop,
          child: Text(
            _c.alwaysOnTop == true ? 'Unpin from top' : 'Always on top',
          ),
        ),
      if (showWorkspaces || showOutputs) ...<Widget>[
        const Divider(height: 8),
        if (showWorkspaces)
          SubmenuButton(
            leadingIcon: const Icon(Icons.workspaces_outline, size: 18),
            menuChildren: <Widget>[
              for (var i = 1; i <= _c.workspaceCount; i++)
                MenuItemButton(
                  leadingIcon: i == _c.workspaceId
                      ? const Icon(Icons.check_rounded, size: 16)
                      : const SizedBox(width: 16),
                  onPressed: i == _c.workspaceId
                      ? null
                      : () => (onMoveToWorkspaceQuiet ?? onMoveToWorkspace)!(i),
                  child: Text('Workspace $i'),
                ),
              if (onMoveToWorkspace != null &&
                  onMoveToWorkspaceQuiet != null) ...[
                const Divider(height: 8),
                for (var i = 1; i <= _c.workspaceCount; i++)
                  if (i != _c.workspaceId)
                    MenuItemButton(
                      leadingIcon: const Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                      ),
                      onPressed: () => onMoveToWorkspace(i),
                      child: Text('Move & switch to $i'),
                    ),
              ],
            ],
            child: const Text('Move to workspace'),
          ),
        if (showOutputs)
          SubmenuButton(
            leadingIcon: const Icon(Icons.monitor_rounded, size: 18),
            menuChildren: <Widget>[
              for (final out in _c.outputs)
                MenuItemButton(
                  leadingIcon: out.current
                      ? const Icon(Icons.check_rounded, size: 16)
                      : const SizedBox(width: 16),
                  onPressed: out.current
                      ? null
                      : () => _c.onMoveToOutput!(out.monitorId),
                  child: Text(out.label),
                ),
            ],
            child: const Text('Move to display'),
          ),
      ],
      const Divider(height: 8),
      if (_c.onNavigateBack != null)
        MenuItemButton(
          leadingIcon: const Icon(Icons.arrow_back_rounded, size: 18),
          onPressed: _c.onNavigateBack,
          child: const Text('Back'),
        ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.content_copy_rounded, size: 18),
        onPressed: () =>
            unawaited(Clipboard.setData(ClipboardData(text: _fullTitle))),
        child: const Text('Copy title'),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.remove_rounded, size: 18),
        onPressed: _c.onMinimize,
        child: const Text('Minimise'),
      ),
      MenuItemButton(
        leadingIcon: Icon(Icons.close_rounded, size: 18, color: scheme.error),
        trailingIcon: Text(
          'Alt F4',
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        onPressed: _c.onClose,
        child: Text('Close', style: TextStyle(color: scheme.error)),
      ),
    ]);
  }
}

class _CaptionAppPill extends StatelessWidget {
  const _CaptionAppPill({
    required this.caption,
    required this.label,
    required this.ink,
    required this.subtleInk,
    required this.activeStrength,
    required this.menuOpen,
    required this.onPressed,
  });

  final WindowCaptionContext caption;
  final String label;
  final Color ink;
  final Color subtleInk;
  final double activeStrength;
  final bool menuOpen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    const iconSize = 18.0;
    final siblingCount = caption.siblingWindows.length;
    final rawIcon = caption.buildAppIcon?.call(context, iconSize);
    final Widget iconWidget = rawIcon != null
        ? AppIconDisc(id: 'cap-${caption.appId}', size: iconSize, icon: rawIcon)
        : ExpressiveShapeBox(
            shape: ExpressiveShape.circle,
            size: iconSize,
            color: sys.control,
            child: Center(
              child: Icon(
                Icons.web_asset_rounded,
                size: 11,
                color: sys.onPanel,
              ),
            ),
          );
    final restPillFill = sys.onPanel.withValues(
      alpha: (sys.dark ? 0.09 : 0.06) * (0.45 + 0.55 * activeStrength),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: caption.height - 8),
      child: Squash(
        scaleX: 0.04,
        scaleY: 0.06,
        child: SpringValue(
          value: menuOpen ? 1.0 : 0.0,
          spring: LiquidSprings.layout,
          builder: (context, t, _) {
            final k = t.clamp(0.0, 1.0);
            final pillFill = Color.lerp(restPillFill, sys.controlOn, k)!;
            final fg = Color.lerp(ink, sys.onControlOn, k)!;
            final caretColor = Color.lerp(subtleInk, sys.onControlOn, k)!;
            return Material(
              color: pillFill,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                customBorder: const StadiumBorder(),
                hoverColor: ink.withValues(alpha: 0.09),
                splashFactory: NoSplash.splashFactory,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: caption.touchFirst ? 9 : 7,
                    vertical: caption.touchFirst ? 5 : 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(
                        width: iconSize,
                        height: iconSize,
                        child: Center(child: iconWidget),
                      ),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: caption.touchFirst ? 13.5 : 12.5,
                            height: 1.15,
                            color: fg,
                            fontVariations: <FontVariation>[
                              FontVariation('wght', caption.active ? 580 : 480),
                            ],
                          ),
                        ),
                      ),
                      if (siblingCount > 1) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: fg.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$siblingCount',
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.1,
                              color: fg,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              fontVariations: const [
                                FontVariation('wght', 620),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 2),
                      Transform.rotate(
                        angle: k * math.pi,
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 15,
                          color: caretColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CaptionControlButton extends StatefulWidget {
  const _CaptionControlButton({
    required this.icon,
    required this.ink,
    required this.activeStrength,
    required this.tooltip,
    required this.semanticLabel,
    required this.extent,
    required this.captionHeight,
    required this.onPressed,
    this.highlighted = false,
    this.hoverOffsetY = 0.0,
    this.hoverScale = 1.0,
    super.key,
  });

  final Widget icon;
  final Color ink;
  final double activeStrength;
  final String tooltip;
  final String semanticLabel;
  final double extent;
  final double captionHeight;
  final VoidCallback onPressed;
  final bool highlighted;
  final double hoverOffsetY;
  final double hoverScale;

  @override
  State<_CaptionControlButton> createState() => _CaptionControlButtonState();
}

class _CaptionControlButtonState extends State<_CaptionControlButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final pillSize = (widget.captionHeight - 8).clamp(26.0, 34.0);
    final active = _hovered || widget.highlighted;
    final restFill = widget.ink.withValues(
      alpha: 0.06 * (0.4 + 0.6 * widget.activeStrength),
    );

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 520),
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: SizedBox(
            width: widget.extent,
            height: widget.captionHeight,
            child: Center(
              child: Squash(
                scaleX: 0.06,
                scaleY: 0.08,
                child: SpringValue(
                  value: active ? 1.0 : 0.0,
                  spring: LiquidSprings.layout,
                  builder: (context, t, icon) {
                    final k = t.clamp(0.0, 1.0);
                    final fill = widget.highlighted
                        ? Color.lerp(restFill, sys.controlOn, k)!
                        : Color.lerp(
                            restFill,
                            widget.ink.withValues(alpha: 0.16),
                            k,
                          )!;
                    final fg = widget.highlighted
                        ? Color.lerp(widget.ink, sys.onControlOn, k)!
                        : widget.ink;
                    final radius = (pillSize / 2) - 4.0 * k;
                    final dy = widget.hoverOffsetY * k;
                    final scale = 1.0 + (widget.hoverScale - 1.0) * k;
                    return Material(
                      color: fill,
                      borderRadius: BorderRadius.circular(radius),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: widget.onPressed,
                        splashFactory: NoSplash.splashFactory,
                        child: SizedBox.square(
                          dimension: pillSize,
                          child: Center(
                            child: Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..translateByDouble(0.0, dy, 0.0, 1.0)
                                ..scaleByDouble(scale, scale, 1.0, 1.0),
                              child: IconTheme.merge(
                                data: IconThemeData(color: fg),
                                child: icon!,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  child: widget.icon,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptionCloseButton extends StatefulWidget {
  const _CaptionCloseButton({
    required this.ink,
    required this.activeStrength,
    required this.extent,
    required this.captionHeight,
    required this.onPressed,
  });

  final Color ink;
  final double activeStrength;
  final double extent;
  final double captionHeight;
  final VoidCallback onPressed;

  @override
  State<_CaptionCloseButton> createState() => _CaptionCloseButtonState();
}

class _CaptionCloseButtonState extends State<_CaptionCloseButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pillSize = (widget.captionHeight - 8).clamp(26.0, 34.0);
    final restFill = widget.ink.withValues(
      alpha: 0.07 * (0.4 + 0.6 * widget.activeStrength),
    );

    return Tooltip(
      message: 'Close',
      waitDuration: const Duration(milliseconds: 520),
      child: Semantics(
        button: true,
        label: 'Close',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: SizedBox(
            width: widget.extent,
            height: widget.captionHeight,
            child: Center(
              child: Squash(
                scaleX: 0.06,
                scaleY: 0.08,
                child: SpringValue(
                  value: _hovered ? 1.0 : 0.0,
                  spring: LiquidSprings.bouncy,
                  builder: (context, t, _) {
                    final k = t.clamp(0.0, 1.0);
                    final fill = Color.lerp(
                      restFill,
                      scheme.errorContainer,
                      k,
                    )!;
                    final fg = Color.lerp(
                      widget.ink,
                      scheme.onErrorContainer,
                      k,
                    )!;
                    final radius = (pillSize / 2) - 4.5 * k;
                    return Material(
                      color: fill,
                      borderRadius: BorderRadius.circular(radius),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: widget.onPressed,
                        splashFactory: NoSplash.splashFactory,
                        child: SizedBox.square(
                          dimension: pillSize,
                          child: Center(
                            child: Transform.rotate(
                              angle: t * (math.pi / 2),
                              child: Icon(
                                Icons.close_rounded,
                                size: 15.5,
                                color: fg,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Detects double-click directly on pointer-down so single presses hand off
/// immediately to the native compositor move without drag slop.
final class _CaptionDoubleClick {
  static const _interval = Duration(milliseconds: 380);
  static const _slop = 6.0;

  Duration? _lastTime;
  double _lastX = 0.0;
  double _lastY = 0.0;

  bool press(Duration time, double x, double y) {
    final prev = _lastTime;
    if (prev != null &&
        time >= prev &&
        time - prev <= _interval &&
        (x - _lastX).abs() <= _slop &&
        (y - _lastY).abs() <= _slop) {
      _lastTime = null;
      return true;
    }
    _lastTime = time;
    _lastX = x;
    _lastY = y;
    return false;
  }
}
