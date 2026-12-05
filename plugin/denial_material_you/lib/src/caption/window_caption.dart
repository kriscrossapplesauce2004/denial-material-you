import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:m3e_collection/m3e_collection.dart';

import '../color/theme.dart';
import '../widgets/dismiss_all.dart';
import '../widgets/expressive_shape.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'caption_context.dart';
import 'mosaic_tiler_math.dart';
import 'snap_layout_math.dart';
import 'snap_layout_popup.dart';

/// Material You server-side window caption bar (`36 px` pointer / `44 px` touch)
/// matching Converge's seamless window chrome: leading app menu pill, airy
/// minimal M3E window controls (`-`, `□`, `×`), double-click maximize, drag to
/// move, single-menu right-click, and hover/long-press snap layout popup.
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
  final GlobalKey _captionKey = GlobalKey();

  OverlayEntry? _snapEntry;
  Timer? _hoverOpenTimer;
  Timer? _hoverCloseTimer;
  Timer? _touchHoldTimer;
  bool _pointerOverMaximize = false;
  bool _pointerOverSnapPopup = false;

  WindowCaptionContext get _c => widget.caption;

  String get _displayTitle => _c.title.trim().isNotEmpty
      ? _c.title.trim()
      : (_c.appId.trim().isNotEmpty ? _c.appId.trim() : 'Window');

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
    _hoverOpenTimer = Timer(const Duration(milliseconds: 520), () {
      if (mounted && _pointerOverMaximize) {
        _showSnapPopup();
      }
    });
  }

  void _startMaximizeTouchHold() {
    if (_c.onSnapZone == null) return;
    _touchHoldTimer?.cancel();
    _touchHoldTimer = Timer(const Duration(milliseconds: 450), () {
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
    _hoverCloseTimer?.cancel();
    _hoverCloseTimer = Timer(const Duration(milliseconds: 220), () {
      if (mounted && !_pointerOverMaximize && !_pointerOverSnapPopup) {
        _dismissSnapPopup();
      }
    });
  }

  void _showSnapPopup() {
    final onSnapZone = _c.onSnapZone;
    if (!mounted || onSnapZone == null) return;
    _hoverOpenTimer?.cancel();
    _hoverCloseTimer?.cancel();
    if (_snapEntry != null) return;

    final maxBox =
        _maximizeKey.currentContext?.findRenderObject() as RenderBox?;
    final overlayState = Overlay.maybeOf(context, rootOverlay: true);
    if (maxBox == null || !maxBox.hasSize || overlayState == null) return;

    final anchorGlobalRect = maxBox.localToGlobal(Offset.zero) & maxBox.size;
    final screenSize = MediaQuery.sizeOf(context);

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => MaterialYouScope(
        touch: _c.touchFirst,
        child: SnapLayoutPopup(
          anchorGlobalRect: anchorGlobalRect,
          screenSize: screenSize,
          windowTitle: _displayTitle,
          onSelectZone: onSnapZone,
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
  }

  void _dismissSnapPopup({bool notifySetState = true}) {
    _hoverOpenTimer?.cancel();
    _hoverCloseTimer?.cancel();
    _pointerOverSnapPopup = false;
    final entry = _snapEntry;
    if (entry == null) return;
    _snapEntry = null;
    entry.remove();
    if (notifySetState && mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = _ensureM3ETheme(Theme.of(context));
    final scheme = theme.colorScheme;
    final active = _c.active;
    final bg = active
        ? scheme.surfaceContainerLow
        : Color.lerp(scheme.surfaceContainerLow, scheme.surface, 0.45)!;
    final metrics = computeCaptionMetrics(
      touchFirst: _c.touchFirst,
      maximized: _c.maximized,
    );
    final buttonExtent = metrics.controlExtent;

    return Theme(
      data: theme.copyWith(splashFactory: NoSplash.splashFactory),
      child: SizedBox(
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
            onPanStart: (_) {
              _dismissSnapPopup();
              _c.onMoveStart();
            },
            onPanUpdate: (details) {
              _c.onMoveUpdate(details.delta);
              _c.onDragGlobalUpdate?.call(details.globalPosition);
            },
            onPanEnd: (_) => _c.onMoveEnd(),
            onPanCancel: _c.onMoveEnd,
            onDoubleTap: _c.onToggleMaximize,
            onSecondaryTapUp: (details) =>
                _openMenuAtGlobal(details.globalPosition),
            onLongPressStart: _c.touchFirst
                ? (details) => _openMenuAtGlobal(details.globalPosition)
                : null,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(metrics.cornerRadius),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.only(
                  left: metrics.horizontalPadding,
                  right: 4,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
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
                            title: _displayTitle,
                            menuOpen: _menuController.isOpen,
                            onPressed: _toggleMenuFromPill,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _CaptionControlButton(
                      icon: const Icon(Icons.remove_rounded, size: 16),
                      tooltip: 'Minimise',
                      semanticLabel: 'Minimise',
                      extent: buttonExtent,
                      captionHeight: _c.height,
                      onPressed: _c.onMinimize,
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
                        onPointerUp: (_) => _cancelMaximizeTouchHold(),
                        onPointerCancel: (_) => _cancelMaximizeTouchHold(),
                        child: GestureDetector(
                          onLongPress: _c.onSnapZone != null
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
                            tooltip: _c.maximized ? 'Restore' : 'Maximise',
                            semanticLabel: _c.maximized
                                ? 'Restore'
                                : 'Maximise',
                            extent: buttonExtent,
                            captionHeight: _c.height,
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
                      extent: buttonExtent,
                      captionHeight: _c.height,
                      onPressed: _c.onClose,
                    ),
                  ],
                ),
              ),
            ),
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
    final showWorkspaces = _c.workspaceCount > 1 && onMoveToWorkspace != null;

    return shellMenu('material_you_window_menu', <Widget>[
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
        MenuItemButton(
          leadingIcon: const Icon(Icons.grid_view_rounded, size: 18),
          onPressed: _showSnapPopup,
          child: const Text('Snap picker…'),
        ),
      ],
      if (onTileWorkspace != null)
        SubmenuButton(
          leadingIcon: const Icon(Icons.dashboard_rounded, size: 18),
          menuChildren: <Widget>[
            MenuItemButton(
              onPressed: () => onTileWorkspace(MosaicLayout.smartMosaic),
              child: const Text('Smart Mosaic'),
            ),
            MenuItemButton(
              onPressed: () => onTileWorkspace(MosaicLayout.masterStack),
              child: const Text('Master-Stack'),
            ),
            MenuItemButton(
              onPressed: () => onTileWorkspace(MosaicLayout.equalColumns),
              child: const Text('Equal Columns'),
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
      if (showWorkspaces) ...<Widget>[
        const Divider(height: 8),
        if (_c.workspaceCount <= 4)
          for (var i = 1; i <= _c.workspaceCount; i++)
            if (i != _c.workspaceId)
              MenuItemButton(
                leadingIcon: const Icon(Icons.workspaces_outline, size: 18),
                onPressed: () => onMoveToWorkspace(i),
                child: Text('Move to workspace $i'),
              )
            else
              const SizedBox.shrink()
        else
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
                      : () => onMoveToWorkspace(i),
                  child: Text('Workspace $i'),
                ),
            ],
            child: const Text('Move to workspace'),
          ),
      ],
      const Divider(height: 8),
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
    required this.title,
    required this.menuOpen,
    required this.onPressed,
  });

  final WindowCaptionContext caption;
  final String title;
  final bool menuOpen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = menuOpen
        ? scheme.onSecondaryContainer
        : (caption.active ? scheme.onSurface : scheme.onSurfaceVariant);
    final pillFill = menuOpen
        ? scheme.secondaryContainer.withValues(alpha: 0.78)
        : Colors.transparent;
    const iconSize = 18.0;
    final iconWidget =
        caption.buildAppIcon?.call(context, iconSize) ??
        ExpressiveShapeBox(
          shape: ExpressiveShape.circle,
          size: iconSize,
          color: scheme.secondaryContainer,
          child: Center(
            child: Icon(
              Icons.web_asset_rounded,
              size: 11,
              color: scheme.onSecondaryContainer,
            ),
          ),
        );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: caption.height - 6),
      child: Squash(
        scaleX: 0.04,
        scaleY: 0.06,
        child: Material(
          color: pillFill,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            customBorder: const StadiumBorder(),
            hoverColor: scheme.onSurface.withValues(alpha: 0.08),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: caption.touchFirst ? 8 : 6,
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
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontVariations: <FontVariation>[
                          FontVariation('wght', caption.active ? 600 : 500),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    menuOpen
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 15,
                    color: menuOpen
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptionControlButton extends StatelessWidget {
  const _CaptionControlButton({
    required this.icon,
    required this.tooltip,
    required this.semanticLabel,
    required this.extent,
    required this.captionHeight,
    required this.onPressed,
    super.key,
  });

  final Widget icon;
  final String tooltip;
  final String semanticLabel;
  final double extent;
  final double captionHeight;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: extent,
      height: captionHeight,
      child: Center(
        child: Squash(
          scaleX: 0.06,
          scaleY: 0.08,
          child: OverflowBox(
            maxWidth: 48,
            maxHeight: 48,
            child: IconButtonM3E(
              icon: icon,
              tooltip: tooltip,
              semanticLabel: semanticLabel,
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              shape: IconButtonM3EShapeVariant.round,
              onPressed: onPressed,
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptionCloseButton extends StatefulWidget {
  const _CaptionCloseButton({
    required this.extent,
    required this.captionHeight,
    required this.onPressed,
  });

  final double extent;
  final double captionHeight;
  final VoidCallback onPressed;

  @override
  State<_CaptionCloseButton> createState() => _CaptionCloseButtonState();
}

class _CaptionCloseButtonState extends State<_CaptionCloseButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final buttonTheme = _hovered
        ? theme.copyWith(
            colorScheme: scheme.copyWith(
              onSurfaceVariant: scheme.onErrorContainer,
            ),
          )
        : theme;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SizedBox(
        width: widget.extent,
        height: widget.captionHeight,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            if (_hovered)
              SizedBox(
                width: 28,
                height: 28,
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.errorContainer,
                    shape: const CircleBorder(),
                  ),
                ),
              ),
            Squash(
              scaleX: 0.06,
              scaleY: 0.08,
              child: OverflowBox(
                maxWidth: 48,
                maxHeight: 48,
                child: Theme(
                  data: buttonTheme,
                  child: IconButtonM3E(
                    icon: const Icon(Icons.close_rounded, size: 15.5),
                    tooltip: 'Close',
                    semanticLabel: 'Close',
                    variant: IconButtonM3EVariant.standard,
                    size: IconButtonM3ESize.xs,
                    shape: IconButtonM3EShapeVariant.round,
                    onPressed: widget.onPressed,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

ThemeData _ensureM3ETheme(ThemeData theme) {
  if (theme.extension<M3ETheme>() != null) return theme;
  return withM3ETheme(theme);
}
