import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/shell.dart' show userAppWindowsProvider;
import 'package:denial_flutter_sdk/state.dart'
    show desktopNotificationsProvider;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../apps/app_catalog.dart';
import '../apps/app_menu.dart';
import '../caption/mosaic_tiler.dart' show onTileWorkspaceAction;
import '../color/theme.dart';
import '../desktop/app_widgets.dart' show AppWidgetsLauncher;
import '../panels/clock_math.dart';
import '../preferences.dart';
import '../widgets/flyout.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import 'app_pills.dart';
import 'app_signals.dart';
import 'bar_math.dart';
import 'shelf_animations.dart';
import 'shelf_components.dart';
import 'shelf_customizer.dart';
import 'workspaces_button.dart';

export 'shelf_components.dart' show ShelfComponentDragData;
export 'shelf_customizer.dart' show ShelfCustomizerRegistry;

/// Shelf bar height.
const double shelfDockHeight = ShelfMetrics.dockHeight;

/// Kept for callers; the bar has no floating margin.
const double shelfBottomMargin = ShelfMetrics.bottomMargin;

/// Kept for callers; the bar has no headroom.
const double shelfTopPadding = ShelfMetrics.topPadding;

/// Shelf height and work-area reservation.
const double shelfHeight = ShelfMetrics.height;

/// Edge-to-edge solid Material You taskbar with three live drag-and-drop zones
/// (`left`, `center`, `right`), spring hover & launch animations, smart
/// auto-hide, and an M3 Expressive Edit Taskbar sheet.
class MaterialYouShelf extends StatelessWidget {
  const MaterialYouShelf({
    required this.monitorId,
    required this.services,
    super.key,
  });

  final int monitorId;
  final ShellServices services;

  @override
  Widget build(BuildContext context) => ShellServicesScope(
    services: services,
    child: MaterialYouScope(child: _ShelfSurface(monitorId: monitorId)),
  );
}

class _ShelfSurface extends ConsumerStatefulWidget {
  const _ShelfSurface({required this.monitorId});

  final int monitorId;

  @override
  ConsumerState<_ShelfSurface> createState() => _ShelfSurfaceState();
}

class _ShelfSurfaceState extends ConsumerState<_ShelfSurface> {
  final _menu = MenuController();
  final _customizerPortal = OverlayPortalController();
  final _waveController = ShelfWaveController();
  bool _customizerOpen = false;
  bool _menuOpen = false;
  bool _editMode = false;
  ShelfCustomizerTab _initialTab = ShelfCustomizerTab.layout;

  @override
  void initState() {
    super.initState();
    ShelfCustomizerRegistry.register(widget.monitorId, _toggleCustomizer);
  }

  @override
  void dispose() {
    ShelfCustomizerRegistry.unregister(widget.monitorId, _toggleCustomizer);
    _waveController.dispose();
    super.dispose();
  }

  void _openCustomizer({ShelfCustomizerTab tab = ShelfCustomizerTab.layout}) {
    if (_menu.isOpen) _menu.close();
    setState(() {
      _initialTab = tab;
      _customizerOpen = true;
      _editMode = tab == ShelfCustomizerTab.layout;
    });
    ShelfCustomizerRegistry.markOpen(widget.monitorId, true);
    if (!_customizerPortal.isShowing) _customizerPortal.show();
  }

  void _closeCustomizer() {
    if (!_customizerOpen) return;
    setState(() {
      _customizerOpen = false;
      _editMode = false;
    });
    ShelfCustomizerRegistry.markOpen(widget.monitorId, false);
    if (_customizerPortal.isShowing) _customizerPortal.hide();
  }

  void _toggleCustomizer() {
    if (_customizerOpen) {
      _closeCustomizer();
    } else {
      _openCustomizer();
    }
  }

  void _update(MaterialYouPreferences Function(MaterialYouPreferences) edit) {
    final prefs = ref.read(materialYouPreferencesProvider);
    ref.read(materialYouPreferencesProvider.notifier).update(edit(prefs));
  }

  void _handleDropComponent(
    ShelfComponentDragData data,
    ShelfZone toZone,
    int toIndex,
  ) {
    _update((p) {
      final zones = p.shelfZones;
      final next = data.isOnBar
          ? moveShelfComponent(
              zones,
              fromZone: data.fromZone!,
              fromIndex: data.fromIndex!,
              toZone: toZone,
              toIndex: toIndex,
            )
          : insertShelfComponentInZone(
              zones,
              componentId: data.type,
              toZone: toZone,
              toIndex: toIndex,
            );
      return p.copyWith(shelfZones: next);
    });
  }

  void _handleRemoveComponent(ShelfZone zone, int index) {
    _update(
      (p) => p.copyWith(
        shelfZones: removeShelfComponentInZone(
          p.shelfZones,
          zone: zone,
          index: index,
        ),
      ),
    );
  }

  Widget _buildComponentWidget({
    required String type,
    required ShellServices services,
    required MaterialYouPreferences prefs,
    required bool workspacesEnabled,
    required bool editMode,
  }) => switch (type) {
    'launcher' => _LauncherButton(
      style: prefs.shelfLauncherStyle,
      onPressed: services.toggleLauncher,
    ),
    'phone' => const _PhoneButton(),
    'workspaces' =>
      workspacesEnabled
          ? WorkspacesButton(monitorId: widget.monitorId)
          : (editMode
                ? const _EditPlaceholderChip(
                    icon: Icons.workspaces_rounded,
                    label: 'Workspaces',
                  )
                : const SizedBox.shrink()),
    'apps' => AppPills(monitorId: widget.monitorId),
    'clock' => const _ShelfClockButton(),
    'quick_settings' => const _ShelfQuickSettingsButton(),
    'notifications' => const _ShelfNotificationsButton(),
    'media' => _ShelfMediaButton(editMode: editMode),
    'show_desktop' => const _ShowDesktopButton(),
    'divider' => const ShelfDivider(),
    _ => const SizedBox.shrink(),
  };

  Widget _buildZoneStrip({
    required ShelfZone zone,
    required List<String> items,
    required ShellServices services,
    required MaterialYouPreferences prefs,
    required ShelfSizes sizes,
    required bool workspacesEnabled,
    required bool editMode,
  }) {
    if (items.isEmpty) {
      if (!editMode) return const SizedBox.shrink();
      return _EmptyZoneDropSlot(
        zone: zone,
        motionPreset: prefs.shelfMotionPreset,
        onDrop: (data) => _handleDropComponent(data, zone, 0),
      );
    }

    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final type = items[i];
      if (i > 0) {
        final prev = items[i - 1];
        final gap = (type == 'apps' || prev == 'apps')
            ? (ShelfMetrics.appsGap - (sizes.slot - sizes.disc) / 2).clamp(
                6.0,
                20.0,
              )
            : (type == 'divider' || prev == 'divider')
            ? 2.0
            : ShelfMetrics.utilityGap;
        children.add(SizedBox(width: gap));
      }

      Widget piece = _buildComponentWidget(
        type: type,
        services: services,
        prefs: prefs,
        workspacesEnabled: workspacesEnabled,
        editMode: editMode,
      );

      if (editMode) {
        piece = _EditableBarSlot(
          key: ValueKey('bar:${zone.name}:$i:$type'),
          zone: zone,
          index: i,
          type: type,
          motionPreset: prefs.shelfMotionPreset,
          onDrop: (data) => _handleDropComponent(data, zone, i),
          onRemove: type == 'apps'
              ? null
              : () => _handleRemoveComponent(zone, i),
          child: piece,
        );
      }

      if (type == 'apps') {
        children.add(Flexible(child: piece));
      } else {
        children.add(piece);
      }
    }

    if (editMode) {
      children.add(
        _ZoneAppendDropSlot(
          zone: zone,
          motionPreset: prefs.shelfMotionPreset,
          onDrop: (data) => _handleDropComponent(
            data,
            zone,
            data.fromZone == zone ? items.length - 1 : items.length,
          ),
        ),
      );
    }

    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final prefs = ref.watch(materialYouPreferencesProvider);
    final sizes = ShelfSizes.named(
      prefs.shelfIconSize,
      spacing: prefs.shelfIconSpacing,
    );
    final workspaces = ref.watch(services.workspacesEnabled);
    final zones = prefs.shelfZones;
    final editMode = _editMode;

    final nativeWindows = ref.watch(userAppWindowsProvider);
    final activeWorkspace = ref.watch(services.workspace(widget.monitorId));
    final monitorBounds = ref.watch(services.monitorBounds(widget.monitorId));
    final signals = ref.watch(appSignalsProvider);
    final anyAttention = signals.values.any((s) => s.needsAttention);

    final intellihideTriggered =
        prefs.shelfAutoHide == 'intellihide' &&
        shouldIntellihideShelf(
          windows: [
            for (final w in nativeWindows)
              ShelfWindowFootprint(
                monitorId: w.monitorId,
                workspaceId: w.workspaceId,
                minimized: w.minimized,
                maximized: w.maximized,
                fullscreen: w.fullscreen,
                top: w.geometryY.toDouble(),
                height: w.geometryHeight.toDouble(),
              ),
          ],
          monitorId: widget.monitorId,
          activeWorkspaceId: activeWorkspace.active,
          outputBottom: monitorBounds?.bottom ?? 1080.0,
          shelfHeight: ShelfMetrics.height,
        );

    final shelfBody = ColoredBox(
      color: sys.shelf,
      child: SizedBox.expand(
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: editMode
              ? BoxDecoration(
                  border: Border(
                    top: BorderSide(color: sys.controlOn, width: 2.0),
                  ),
                )
              : const BoxDecoration(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: CustomMultiChildLayout(
              delegate: _ShelfThreeZoneDelegate(minGap: 10),
              children: [
                LayoutId(
                  id: ShelfZone.left,
                  child: _buildZoneStrip(
                    zone: ShelfZone.left,
                    items: zones.left,
                    services: services,
                    prefs: prefs,
                    sizes: sizes,
                    workspacesEnabled: workspaces,
                    editMode: editMode,
                  ),
                ),
                LayoutId(
                  id: ShelfZone.center,
                  child: _buildZoneStrip(
                    zone: ShelfZone.center,
                    items: zones.center,
                    services: services,
                    prefs: prefs,
                    sizes: sizes,
                    workspacesEnabled: workspaces,
                    editMode: editMode,
                  ),
                ),
                LayoutId(
                  id: ShelfZone.right,
                  child: _buildZoneStrip(
                    zone: ShelfZone.right,
                    items: zones.right,
                    services: services,
                    prefs: prefs,
                    sizes: sizes,
                    workspacesEnabled: workspaces,
                    editMode: editMode,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final menuAnchored = ShellMenuAnchor(
      controller: _menu,
      debugLabel: 'Taskbar menu',
      onOpen: () => setState(() => _menuOpen = true),
      onClose: () => setState(() => _menuOpen = false),
      menuChildren: [
        MenuEntry(
          'Show desktop',
          Icons.desktop_windows_outlined,
          services.toggleDesktop,
        ),
        MenuEntry(
          'Tile windows',
          Icons.dashboard_outlined,
          () => unawaited(onTileWorkspaceAction?.call() ?? Future.value()),
          hint: 'Super+T',
        ),
        MenuEntry(
          'Settings',
          Icons.settings_outlined,
          () => openSettingsPage(ref.read),
        ),
        const Divider(),
        MenuItemButton(
          leadingIcon: const Icon(Icons.drag_indicator_rounded, size: 18),
          onPressed: () => _openCustomizer(tab: ShelfCustomizerTab.layout),
          child: const Text('Edit taskbar…'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.auto_awesome_rounded, size: 18),
          onPressed: () => _openCustomizer(tab: ShelfCustomizerTab.motion),
          child: const Text('Animations & feel…'),
        ),
        const MenuItemButton(
          leadingIcon: Icon(Icons.widgets_rounded, size: 18),
          onPressed: AppWidgetsLauncher.open,
          child: Text('Desktop widgets…'),
        ),
        const Divider(),
        for (final (presetKey, label) in const [
          ('centred', 'Centered layout'),
          ('split', '3-zone split'),
          ('desktop', 'Left apps, right controls'),
        ])
          MenuItemButton(
            leadingIcon: Icon(
              zones == shelfZonePresets[presetKey]
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 18,
            ),
            onPressed: () => _update(
              (p) => p.copyWith(shelfZones: shelfZonePresets[presetKey]!),
            ),
            child: Text(label),
          ),
        const Divider(),
        MenuItemButton(
          leadingIcon: Icon(
            prefs.shelfHoverEffect == 'magnify'
                ? Icons.check_box_rounded
                : Icons.check_box_outline_blank_rounded,
            size: 18,
          ),
          onPressed: () => _update(
            (p) => p.copyWith(
              shelfHoverEffect: p.shelfHoverEffect == 'magnify'
                  ? 'scale'
                  : 'magnify',
            ),
          ),
          child: const Text('Wave magnification'),
        ),
        MenuItemButton(
          leadingIcon: Icon(
            prefs.shelfAutoHide != 'never'
                ? Icons.check_box_rounded
                : Icons.check_box_outline_blank_rounded,
            size: 18,
          ),
          onPressed: () => _update(
            (p) => p.copyWith(
              shelfAutoHide: p.shelfAutoHide == 'never' ? 'auto' : 'never',
            ),
          ),
          child: const Text('Auto-hide taskbar'),
        ),
      ],
      builder: (context, menu, child) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (d) =>
            menu.isOpen ? menu.close() : menu.open(position: d.localPosition),
        child: child,
      ),
      child: shelfBody,
    );

    return ShelfWaveScope(
      controller: _waveController,
      child: ShelfSizesScope(
        sizes: sizes,
        child: OverlayPortal(
          controller: _customizerPortal,
          overlayChildBuilder: (context) => ShelfCustomizerOverlay(
            monitorId: widget.monitorId,
            initialTab: _initialTab,
            editMode: _editMode,
            onEditModeChanged: (v) => setState(() => _editMode = v),
            onClose: _closeCustomizer,
            onTestAnimation: _waveController.triggerPreview,
          ),
          child: ShelfAutoHideShell(
            mode: prefs.shelfAutoHide,
            intellihideTriggered: intellihideTriggered,
            forceVisible:
                _customizerOpen || _menuOpen || _editMode || anyAttention,
            motionPreset: prefs.shelfMotionPreset,
            height: ShelfMetrics.height,
            child: menuAnchored,
          ),
        ),
      ),
    );
  }
}

/// Places Left flush left, Centre at exact visual centre (clamping cleanly
/// between Left and Right on narrow screens), and Right flush right.
class _ShelfThreeZoneDelegate extends MultiChildLayoutDelegate {
  _ShelfThreeZoneDelegate({required this.minGap});

  final double minGap;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(
      minHeight: 0,
      maxHeight: size.height,
      minWidth: 0,
      maxWidth: size.width,
    );

    final leftSize = hasChild(ShelfZone.left)
        ? layoutChild(ShelfZone.left, loose)
        : Size.zero;

    final rightMax = (size.width - leftSize.width - minGap).clamp(
      0.0,
      size.width,
    );
    final rightSize = hasChild(ShelfZone.right)
        ? layoutChild(
            ShelfZone.right,
            BoxConstraints(
              minHeight: 0,
              maxHeight: size.height,
              minWidth: 0,
              maxWidth: rightMax,
            ),
          )
        : Size.zero;

    final provisional = computeBarZoneLayout(
      totalWidth: size.width,
      leftWidth: leftSize.width,
      centerWidth: 0,
      rightWidth: rightSize.width,
      minGap: minGap,
    );

    final centerSize = hasChild(ShelfZone.center)
        ? layoutChild(
            ShelfZone.center,
            BoxConstraints(
              minHeight: 0,
              maxHeight: size.height,
              minWidth: 0,
              maxWidth: provisional.centerMaxWidth,
            ),
          )
        : Size.zero;

    final resolved = computeBarZoneLayout(
      totalWidth: size.width,
      leftWidth: leftSize.width,
      centerWidth: centerSize.width,
      rightWidth: rightSize.width,
      minGap: minGap,
    );

    if (hasChild(ShelfZone.left)) {
      positionChild(
        ShelfZone.left,
        Offset(resolved.leftX, (size.height - leftSize.height) / 2),
      );
    }
    if (hasChild(ShelfZone.center)) {
      positionChild(
        ShelfZone.center,
        Offset(resolved.centerX, (size.height - centerSize.height) / 2),
      );
    }
    if (hasChild(ShelfZone.right)) {
      positionChild(
        ShelfZone.right,
        Offset(resolved.rightX, (size.height - rightSize.height) / 2),
      );
    }
  }

  @override
  bool shouldRelayout(_ShelfThreeZoneDelegate oldDelegate) =>
      oldDelegate.minGap != minGap;
}

/// Drop target shown in an empty Left, Centre, or Right zone on the real bar
/// during Edit Mode so users can drag components to any region directly.
class _EmptyZoneDropSlot extends StatelessWidget {
  const _EmptyZoneDropSlot({
    required this.zone,
    required this.motionPreset,
    required this.onDrop,
  });

  final ShelfZone zone;
  final String motionPreset;
  final ValueChanged<ShelfComponentDragData> onDrop;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final label = switch (zone) {
      ShelfZone.left => 'Left',
      ShelfZone.center => 'Centre',
      ShelfZone.right => 'Right',
    };
    return DragTarget<ShelfComponentDragData>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidates, _) {
        final active = candidates.isNotEmpty;
        return SpringValue(
          value: active ? 112.0 : 88.0,
          spring: shelfMotionSpring(motionPreset),
          builder: (context, w, _) => Container(
            width: w.clamp(76.0, 124.0),
            height: 36,
            decoration: ShapeDecoration(
              color: active
                  ? sys.controlOn.withValues(alpha: 0.26)
                  : sys.control.withValues(alpha: 0.55),
              shape: StadiumBorder(
                side: BorderSide(
                  color: active
                      ? sys.controlOn
                      : sys.controlOn.withValues(alpha: 0.35),
                  width: active ? 2.0 : 1.2,
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add_rounded,
                  size: 15,
                  color: active
                      ? sys.controlOn
                      : sys.onShelf.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: active
                        ? sys.onShelf
                        : sys.onShelf.withValues(alpha: 0.72),
                    fontVariations: const [FontVariation('wght', 520)],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Compact trailing drop slot on a populated zone during Edit Mode.
class _ZoneAppendDropSlot extends StatelessWidget {
  const _ZoneAppendDropSlot({
    required this.zone,
    required this.motionPreset,
    required this.onDrop,
  });

  final ShelfZone zone;
  final String motionPreset;
  final ValueChanged<ShelfComponentDragData> onDrop;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return DragTarget<ShelfComponentDragData>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidates, _) {
        final active = candidates.isNotEmpty;
        return SpringValue(
          value: active ? 44.0 : 28.0,
          spring: shelfMotionSpring(motionPreset),
          builder: (context, w, _) => Container(
            width: w.clamp(24.0, 52.0),
            height: 34,
            margin: const EdgeInsets.only(left: 6),
            decoration: ShapeDecoration(
              color: active
                  ? sys.controlOn.withValues(alpha: 0.28)
                  : sys.control.withValues(alpha: 0.45),
              shape: StadiumBorder(
                side: BorderSide(
                  color: active
                      ? sys.controlOn
                      : sys.controlOn.withValues(alpha: 0.30),
                  width: active ? 2.0 : 1.0,
                ),
              ),
            ),
            child: Icon(
              Icons.add_rounded,
              size: 15,
              color: active
                  ? sys.controlOn
                  : sys.onShelf.withValues(alpha: 0.65),
            ),
          ),
        );
      },
    );
  }
}

/// Wraps a live bar component during Edit Mode so it can be grabbed, moved to
/// any zone/slot, receive drops from other slots or the palette, or be removed.
class _EditableBarSlot extends StatefulWidget {
  const _EditableBarSlot({
    required this.zone,
    required this.index,
    required this.type,
    required this.motionPreset,
    required this.onDrop,
    required this.child,
    this.onRemove,
    super.key,
  });

  final ShelfZone zone;
  final int index;
  final String type;
  final String motionPreset;
  final ValueChanged<ShelfComponentDragData> onDrop;
  final VoidCallback? onRemove;
  final Widget child;

  @override
  State<_EditableBarSlot> createState() => _EditableBarSlotState();
}

class _EditableBarSlotState extends State<_EditableBarSlot> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final meta = shelfComponentMeta(widget.type);

    final feedback = Material(
      type: MaterialType.transparency,
      child: Material(
        color: sys.controlOn,
        shape: const StadiumBorder(),
        elevation: 8,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(meta.icon, size: 17, color: sys.onControlOn),
              const SizedBox(width: 6),
              Text(
                meta.label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: sys.onControlOn,
                  fontSize: 13.5,
                  fontVariations: const [FontVariation('wght', 600)],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final framed = MouseRegion(
      cursor: SystemMouseCursors.grab,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: ShapeDecoration(
              color: _hovered
                  ? sys.controlOn.withValues(alpha: 0.18)
                  : sys.controlOn.withValues(alpha: 0.08),
              shape: StadiumBorder(
                side: BorderSide(
                  color: _hovered
                      ? sys.controlOn
                      : sys.controlOn.withValues(alpha: 0.42),
                  width: _hovered ? 2.0 : 1.2,
                ),
              ),
            ),
            child: IgnorePointer(child: widget.child),
          ),
          if (widget.onRemove case final remove?)
            Positioned(
              top: 0,
              right: -4,
              child: _BarRemoveDot(sys: sys, label: meta.label, onTap: remove),
            ),
        ],
      ),
    );

    final draggable = Draggable<ShelfComponentDragData>(
      data: ShelfComponentDragData(
        type: widget.type,
        fromZone: widget.zone,
        fromIndex: widget.index,
      ),
      maxSimultaneousDrags: 1,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: feedback,
      ),
      childWhenDragging: Opacity(opacity: 0.28, child: framed),
      child: framed,
    );

    return DragTarget<ShelfComponentDragData>(
      onWillAcceptWithDetails: (details) =>
          details.data.fromZone != widget.zone ||
          details.data.fromIndex != widget.index,
      onAcceptWithDetails: (details) => widget.onDrop(details.data),
      builder: (context, candidates, _) {
        final active = candidates.isNotEmpty;
        final fromSameZone =
            active && candidates.first!.fromZone == widget.zone;
        final fromIdx = active ? candidates.first!.fromIndex : null;
        final insertAfter =
            fromSameZone && fromIdx != null && fromIdx < widget.index;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            SpringValue(
              value: active ? (insertAfter ? -7.0 : 7.0) : 0.0,
              spring: shelfMotionSpring(widget.motionPreset),
              builder: (context, dx, inner) =>
                  Transform.translate(offset: Offset(dx, 0), child: inner),
              child: draggable,
            ),
            if (active)
              PositionedDirectional(
                start: insertAfter ? null : -2,
                end: insertAfter ? -2 : null,
                top: 8,
                bottom: 8,
                child: IgnorePointer(
                  child: Container(
                    width: 4,
                    decoration: ShapeDecoration(
                      color: sys.controlOn,
                      shape: const StadiumBorder(),
                      shadows: [
                        BoxShadow(
                          color: sys.controlOn.withValues(alpha: 0.65),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BarRemoveDot extends StatefulWidget {
  const _BarRemoveDot({
    required this.sys,
    required this.label,
    required this.onTap,
  });

  final SystemRoles sys;
  final String label;
  final VoidCallback onTap;

  @override
  State<_BarRemoveDot> createState() => _BarRemoveDotState();
}

class _BarRemoveDotState extends State<_BarRemoveDot> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Tooltip(
          message: 'Remove ${widget.label}',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: _hover ? scheme.errorContainer : widget.sys.panel,
              shape: BoxShape.circle,
              border: Border.all(
                color: _hover ? scheme.error : widget.sys.controlOn,
                width: 1.4,
              ),
            ),
            child: Icon(
              Icons.close_rounded,
              size: 11,
              color: _hover ? scheme.onErrorContainer : widget.sys.onPanel,
            ),
          ),
        ),
      ),
    );
  }
}

class _EditPlaceholderChip extends StatelessWidget {
  const _EditPlaceholderChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return SizedBox(
      height: ShelfMetrics.utilityHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: sys.onShelf.withValues(alpha: 0.7)),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: sys.onShelf.withValues(alpha: 0.7)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carries the chosen [ShelfSizes] down to the app slots.
class ShelfSizesScope extends InheritedWidget {
  const ShelfSizesScope({required this.sizes, required super.child, super.key});

  final ShelfSizes sizes;

  static ShelfSizes of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShelfSizesScope>()?.sizes ??
      ShelfSizes.named('default');

  @override
  bool updateShouldNotify(ShelfSizesScope old) =>
      old.sizes.disc != sizes.disc ||
      old.sizes.slotPadding != sizes.slotPadding ||
      old.sizes.barHeight != sizes.barHeight;
}

class _LauncherButton extends StatelessWidget {
  const _LauncherButton({required this.style, required this.onPressed});

  final String style;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final width = switch (style) {
      'circle' => ShelfMetrics.utilityHeight,
      'icon' => ShelfMetrics.utilityHeight,
      _ => ShelfMetrics.launcherWidth,
    };
    final icon = style == 'icon'
        ? Icon(Icons.apps_rounded, size: 22, color: sys.onShelf)
        : Image.asset(
            'assets/launcher-google.png',
            package: 'denial_material_you',
            width: 22,
            height: 22,
            color: sys.onShelf,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, _, _) =>
                Icon(Icons.apps_rounded, size: 22, color: sys.onShelf),
          );

    return ShelfUtilityButton(
      label: 'Launcher',
      width: width,
      radius: ShelfMetrics.utilityHeight / 2,
      transparentFill: style == 'icon',
      onPressed: onPressed,
      child: icon,
    );
  }
}

/// The phone button. Denial Connect will own it; until then it says so.
class _PhoneButton extends StatelessWidget {
  const _PhoneButton();

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return ShellMenuAnchor(
      debugLabel: 'Phone menu',
      alignmentOffset: const Offset(0, -8),
      menuChildren: const [
        MenuItemButton(
          leadingIcon: Icon(Icons.phonelink_rounded, size: 18),
          child: Text('Phone connection is coming in Denial Connect'),
        ),
      ],
      builder: (context, menu, _) => ShelfUtilityButton(
        label: 'Phone',
        width: ShelfMetrics.phoneWidth,
        radius: ShelfMetrics.phoneRadius,
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        child: Icon(Icons.phone_android_rounded, size: 22, color: sys.onShelf),
      ),
    );
  }
}

/// Compact clock pill directly on the taskbar.
class _ShelfClockButton extends ConsumerWidget {
  const _ShelfClockButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final now = ref.watch(services.clock).value ?? DateTime.now();
    final time = formatBarClockTime(now);
    final date = formatBarClockDate(now);
    return ShelfUtilityButton(
      label: '$time, $date',
      width: 78,
      radius: 14,
      onPressed: () {
        if (!BarFlyout.toggleNamed('calendar')) {
          BarFlyout.toggleNamed('notifications');
        }
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            time,
            maxLines: 1,
            style: TextStyle(
              color: sys.onShelf,
              fontSize: 12.5,
              height: 1.05,
              fontVariations: const [FontVariation('wght', 620)],
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            date,
            maxLines: 1,
            style: TextStyle(
              color: sys.onShelf.withValues(alpha: 0.72),
              fontSize: 10,
              height: 1.05,
              fontVariations: const [FontVariation('wght', 480)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick Settings toggle button on the taskbar.
class _ShelfQuickSettingsButton extends StatelessWidget {
  const _ShelfQuickSettingsButton();

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return ShelfUtilityButton(
      label: 'Quick settings',
      width: ShelfMetrics.utilityHeight,
      radius: ShelfMetrics.utilityHeight / 2,
      onPressed: () => BarFlyout.toggleNamed('quickSettings'),
      child: Icon(Icons.tune_rounded, size: 19, color: sys.onShelf),
    );
  }
}

/// Notifications bell button on the taskbar with live unread badge.
class _ShelfNotificationsButton extends ConsumerWidget {
  const _ShelfNotificationsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final notifState = ref.watch(desktopNotificationsProvider);
    final unread = notifState.unreadCount;
    final dnd = notifState.doNotDisturb;

    return ShelfUtilityButton(
      label: unread > 0 ? 'Notifications ($unread unread)' : 'Notifications',
      width: ShelfMetrics.utilityHeight,
      radius: ShelfMetrics.utilityHeight / 2,
      onPressed: () => BarFlyout.toggleNamed('notifications'),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            dnd
                ? Icons.notifications_off_rounded
                : (unread > 0
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_rounded),
            size: 19,
            color: sys.onShelf,
          ),
          if (unread > 0 && !dnd)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact Now Playing play/pause pill on the taskbar.
class _ShelfMediaButton extends ConsumerWidget {
  const _ShelfMediaButton({required this.editMode});

  final bool editMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final playback = ref.watch(services.media).value;
    final available = playback != null && playback.available;
    if (!available && !editMode) return const SizedBox.shrink();

    final title = available
        ? (playback.title.isEmpty ? playback.identity : playback.title)
        : 'Now playing';
    final playing = available && playback.playing;
    final commands = ref.read(services.mediaCommands);

    return ShelfUtilityButton(
      label: available ? '$title — tap to play or pause' : 'Now playing',
      width: available ? 128 : 108,
      radius: ShelfMetrics.utilityHeight / 2,
      onPressed: available ? () => unawaited(commands.playPause()) : () {},
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              available
                  ? (playing ? Icons.pause_rounded : Icons.play_arrow_rounded)
                  : Icons.music_note_rounded,
              size: 17,
              color: sys.onShelf,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: sys.onShelf,
                  fontSize: 12,
                  fontVariations: const [FontVariation('wght', 540)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quick button to toggle the desktop view.
class _ShowDesktopButton extends ConsumerWidget {
  const _ShowDesktopButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final desktopVisible = ref.watch(services.desktopVisible);
    return ShelfUtilityButton(
      label: desktopVisible ? 'Restore windows' : 'Show desktop',
      width: ShelfMetrics.utilityHeight,
      radius: ShelfMetrics.utilityHeight / 2,
      active: desktopVisible,
      onPressed: services.toggleDesktop,
      child: Icon(
        desktopVisible
            ? Icons.desktop_windows_rounded
            : Icons.desktop_windows_outlined,
        size: 19,
        color: desktopVisible ? sys.onControlOn : sys.onShelf,
      ),
    );
  }
}

/// A pill button on the taskbar: launcher, phone, workspaces, clock, desktop.
class ShelfUtilityButton extends StatefulWidget {
  const ShelfUtilityButton({
    required this.label,
    required this.width,
    required this.radius,
    required this.onPressed,
    required this.child,
    this.active = false,
    this.transparentFill = false,
    super.key,
  });

  final String label;
  final double width;
  final double radius;
  final VoidCallback onPressed;
  final Widget child;
  final bool active;
  final bool transparentFill;

  @override
  State<ShelfUtilityButton> createState() => _ShelfUtilityButtonState();
}

class _ShelfUtilityButtonState extends State<ShelfUtilityButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final Color fill;
    if (widget.active) {
      fill = sys.controlOn;
    } else if (widget.transparentFill) {
      fill = _hovered
          ? sys.onShelf.withValues(alpha: 0.12)
          : Colors.transparent;
    } else {
      fill = _hovered
          ? Color.lerp(sys.shelfButton, sys.onShelf, 0.08)!
          : sys.shelfButton;
    }

    return Tooltip(
      message: widget.label,
      child: Semantics(
        button: true,
        selected: widget.active,
        label: widget.label,
        child: ExcludeSemantics(
          child: MouseRegion(
            cursor: services.linkCursor,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onPressed,
              child: Squash(
                scaleX: 0.05,
                scaleY: 0.07,
                kick: 5,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  width: widget.width,
                  height: ShelfMetrics.utilityHeight,
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(widget.radius),
                  ),
                  alignment: Alignment.center,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
