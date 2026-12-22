import 'dart:math' as math;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/dismiss_all.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'bar_math.dart';
import 'shelf_components.dart';

/// Controls open/close state of the floating Edit Taskbar sheet so any
/// monitor's taskbar right-click menu or `ShellAction` can toggle it.
final class ShelfCustomizerRegistry {
  ShelfCustomizerRegistry._();

  static final Map<int, VoidCallback> _togglers = {};
  static int? _activeMonitorId;

  static void register(int monitorId, VoidCallback toggle) {
    _togglers[monitorId] = toggle;
  }

  static void unregister(int monitorId, VoidCallback toggle) {
    if (_togglers[monitorId] == toggle) {
      _togglers.remove(monitorId);
      if (_activeMonitorId == monitorId) _activeMonitorId = null;
    }
  }

  static void markOpen(int monitorId, bool open) {
    if (open) {
      _activeMonitorId = monitorId;
    } else if (_activeMonitorId == monitorId) {
      _activeMonitorId = null;
    }
  }

  /// Toggles the editor on the active monitor (or the first registered).
  static bool toggleAny() {
    if (_togglers.isEmpty) return false;
    final id = _activeMonitorId ?? _togglers.keys.first;
    final fn = _togglers[id] ?? _togglers.values.first;
    fn();
    return true;
  }
}

/// Pages inside the Edit Taskbar sheet.
enum ShelfCustomizerTab { layout, icons, motion }

/// Material 3 Expressive taskbar editor matching `QuickSettingsPanel` and
/// `QsEditPage`: solid `sys.panel` sheet (`32 px` corners), centered Google
/// Sans Flex header with Undo / Reset / Done, `StadiumBorder` pills, `3 px`
/// grouped cards (`26 px` outer / `6 px` inner radius), and a true 3-zone
/// (`Left | Centre | Right`) mirror synced 1:1 with the real bar below.
class ShelfCustomizerOverlay extends ConsumerStatefulWidget {
  const ShelfCustomizerOverlay({
    required this.monitorId,
    required this.initialTab,
    required this.editMode,
    required this.onEditModeChanged,
    required this.onClose,
    required this.onTestAnimation,
    super.key,
  });

  final int monitorId;
  final ShelfCustomizerTab initialTab;
  final bool editMode;
  final ValueChanged<bool> onEditModeChanged;
  final VoidCallback onClose;
  final VoidCallback onTestAnimation;

  static const double panelWidth = 488.0;
  static const double maxPanelHeight = 560.0;

  @override
  ConsumerState<ShelfCustomizerOverlay> createState() =>
      _ShelfCustomizerOverlayState();
}

class _ShelfCustomizerOverlayState
    extends ConsumerState<ShelfCustomizerOverlay> {
  late ShelfCustomizerTab _tab = widget.initialTab;
  double _slideDirection = 1.0;
  (ShelfZone zone, int index)? _selected;
  final List<MaterialYouPreferences> _undo = [];
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    OpenSurfaces.register(this, widget.onClose);
  }

  @override
  void dispose() {
    OpenSurfaces.unregister(this);
    _scroll.dispose();
    super.dispose();
  }

  void _selectTab(ShelfCustomizerTab next) {
    if (next == _tab) return;
    setState(() {
      _slideDirection = next.index > _tab.index ? 1.0 : -1.0;
      _tab = next;
      _selected = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (next == ShelfCustomizerTab.layout && !widget.editMode) {
      widget.onEditModeChanged(true);
    } else if (next == ShelfCustomizerTab.motion && widget.editMode) {
      widget.onEditModeChanged(false);
    }
  }

  void _edit(
    MaterialYouPreferences Function(MaterialYouPreferences) update, {
    bool recordUndo = true,
  }) {
    final current = ref.read(materialYouPreferencesProvider);
    final next = update(current);
    if (next == current) return;
    if (recordUndo) {
      _undo.add(current);
      if (_undo.length > 30) _undo.removeAt(0);
    }
    ref.read(materialYouPreferencesProvider.notifier).update(next);
  }

  void _popUndo() {
    if (_undo.isEmpty) return;
    final previous = _undo.removeLast();
    setState(() => _selected = null);
    ref.read(materialYouPreferencesProvider.notifier).update(previous);
  }

  void _resetTaskbar() {
    const defaults = MaterialYouPreferences();
    setState(() => _selected = null);
    _edit(
      (p) => p.copyWith(
        shelfAlignment: defaults.shelfAlignment,
        shelfIconSize: defaults.shelfIconSize,
        shelfShowPhone: defaults.shelfShowPhone,
        shelfShowWorkspaces: defaults.shelfShowWorkspaces,
        shelfIconSpacing: defaults.shelfIconSpacing,
        shelfIconShape: defaults.shelfIconShape,
        shelfIndicatorStyle: defaults.shelfIndicatorStyle,
        shelfLauncherStyle: defaults.shelfLauncherStyle,
        shelfShowLauncher: defaults.shelfShowLauncher,
        shelfShowDivider: defaults.shelfShowDivider,
        shelfShowLabels: defaults.shelfShowLabels,
        shelfShowBadges: defaults.shelfShowBadges,
        shelfShowClock: defaults.shelfShowClock,
        shelfShowDesktop: defaults.shelfShowDesktop,
        shelfAutoHide: defaults.shelfAutoHide,
        shelfHoverEffect: defaults.shelfHoverEffect,
        shelfLaunchAnimation: defaults.shelfLaunchAnimation,
        shelfMotionPreset: defaults.shelfMotionPreset,
        shelfClickAction: defaults.shelfClickAction,
        shelfScrollAction: defaults.shelfScrollAction,
        shelfZones: ShelfZones.defaults,
        hoverWindowPreviews: defaults.hoverWindowPreviews,
      ),
    );
  }

  void _removeSelected(ShelfZones zones) {
    final sel = _selected;
    if (sel == null) return;
    final list = zones.itemsIn(sel.$1);
    if (sel.$2 < 0 || sel.$2 >= list.length || list[sel.$2] == 'apps') return;
    setState(() => _selected = null);
    _edit(
      (p) => p.copyWith(
        shelfZones: removeShelfComponentInZone(
          p.shelfZones,
          zone: sel.$1,
          index: sel.$2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    final prefs = ref.watch(materialYouPreferencesProvider);
    final zones = prefs.shelfZones;

    (ShelfZone, int)? validSelected;
    if (_selected case final sel?) {
      final list = zones.itemsIn(sel.$1);
      if (sel.$2 >= 0 && sel.$2 < list.length) validSelected = sel;
    }
    final canRemoveSelected =
        validSelected != null &&
        zones.itemsIn(validSelected.$1)[validSelected.$2] != 'apps';

    final monitorBounds = ref.watch(services.monitorBounds(widget.monitorId));
    final screen = MediaQuery.sizeOf(context);
    final output = monitorBounds ?? (Offset.zero & screen);
    final width = math.min(
      ShelfCustomizerOverlay.panelWidth,
      math.max(320.0, output.width - 24),
    );
    final left = (output.center.dx - width / 2).clamp(
      output.left + 12,
      math.max(output.left + 12, output.right - width - 12),
    );
    final shelfBottomGap = screen.height - output.bottom;
    final bottom = shelfBottomGap + ShelfMetrics.height + 14;
    final maxHeight = math.min(
      ShelfCustomizerOverlay.maxPanelHeight,
      math.max(240.0, output.height - ShelfMetrics.height - 48),
    );

    final Widget page = switch (_tab) {
      ShelfCustomizerTab.layout => _LayoutPage(
        zones: zones,
        selected: validSelected,
        onSelect: (sel) => setState(() => _selected = sel),
        edit: _edit,
        onEnableEditMode: () => widget.onEditModeChanged(true),
      ),
      ShelfCustomizerTab.icons => _IconsPage(prefs: prefs, edit: _edit),
      ShelfCustomizerTab.motion => _MotionPage(
        prefs: prefs,
        edit: _edit,
        onTestAnimation: widget.onTestAnimation,
      ),
    };

    return Stack(
      children: [
        // Dismiss barrier stops ABOVE the taskbar so the real bar stays 100%
        // live for direct 3-zone drag-and-drop and animation testing.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: shelfBottomGap + ShelfMetrics.height,
          child: ShellInputRegion(
            debugLabel: 'Edit taskbar barrier',
            pointerPolicy: ShellPointerPolicy.fullScene,
            keyboardPolicy: ShellKeyboardPolicy.capture,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape):
                    widget.onClose,
              },
              child: Focus(
                autofocus: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.onClose,
                  onSecondaryTap: widget.onClose,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: left.toDouble(),
          bottom: bottom,
          width: width,
          child: ShellInputRegion(
            debugLabel: 'Edit taskbar sheet',
            child: SpringValue(
              from: 0.0,
              value: 1.0,
              spring: LiquidSprings.growIn,
              builder: (context, t, child) {
                final scale = (0.90 + 0.10 * t).clamp(0.84, 1.05);
                final dy = (1.0 - t) * 20.0;
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                );
              },
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: GlassBox(
                  tier: GlassTier.panel,
                  solidFill: sys.panel,
                  radius: 32,
                  shadow: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 44,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Text(
                                'Edit taskbar',
                                style: text.titleMedium?.copyWith(
                                  fontSize: 18,
                                  color: sys.onPanel,
                                  fontVariations: const [
                                    FontVariation('wght', 500),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  _CircleIconButton(
                                    sys: sys,
                                    icon: Icons.restart_alt_rounded,
                                    tooltip: 'Reset taskbar to defaults',
                                    onPressed: _resetTaskbar,
                                  ),
                                  if (_undo.isNotEmpty)
                                    _CircleIconButton(
                                      sys: sys,
                                      icon: Icons.undo_rounded,
                                      tooltip: 'Undo',
                                      onPressed: _popUndo,
                                    ),
                                  const Spacer(),
                                  if (canRemoveSelected)
                                    _HeaderStadiumButton(
                                      sys: sys,
                                      label: 'Remove',
                                      accent: true,
                                      onPressed: () => _removeSelected(zones),
                                    )
                                  else
                                    _HeaderStadiumButton(
                                      sys: sys,
                                      label: 'Done',
                                      accent: true,
                                      onPressed: widget.onClose,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SegmentedTabs(active: _tab, onChanged: _selectTab),
                        const SizedBox(height: 12),
                        Flexible(
                          child: ClipRect(
                            child: SingleChildScrollView(
                              controller: _scroll,
                              physics: const ClampingScrollPhysics(),
                              child: SpringHeight(
                                spring: LiquidSprings.layout,
                                animateOn: _tab,
                                child: _TabSlidePage(
                                  key: ValueKey(_tab),
                                  fromOffsetX: _slideDirection * 36.0,
                                  child: page,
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
          ),
        ),
      ],
    );
  }
}

class _TabSlidePage extends StatelessWidget {
  const _TabSlidePage({
    required this.fromOffsetX,
    required this.child,
    super.key,
  });

  final double fromOffsetX;
  final Widget child;

  @override
  Widget build(BuildContext context) => SpringValue(
    from: fromOffsetX,
    value: 0,
    spring: LiquidSprings.layout,
    builder: (context, dx, inner) =>
        Transform.translate(offset: Offset(dx, 0), child: inner),
    child: child,
  );
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({required this.active, required this.onChanged});

  final ShelfCustomizerTab active;
  final ValueChanged<ShelfCustomizerTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    const tabs = [
      (ShelfCustomizerTab.layout, Icons.drag_indicator_rounded, 'Layout'),
      (ShelfCustomizerTab.icons, Icons.apps_rounded, 'Icons'),
      (ShelfCustomizerTab.motion, Icons.auto_awesome_rounded, 'Motion'),
    ];
    return Material(
      color: sys.control,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (tab, icon, label) in tabs)
              Expanded(
                child: Squash(
                  scaleX: 0.03,
                  scaleY: 0.05,
                  child: SpringValue(
                    value: active == tab ? 1.0 : 0.0,
                    spring: LiquidSprings.layout,
                    builder: (context, t, _) {
                      final k = t.clamp(0.0, 1.0);
                      final fill = Color.lerp(
                        Colors.transparent,
                        sys.controlOn,
                        k,
                      )!;
                      final ink = Color.lerp(
                        sys.onPanel,
                        sys.onControlOn,
                        k,
                      )!;
                      return Material(
                        color: fill,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onChanged(tab),
                          hoverColor: sys.onPanel.withValues(alpha: 0.08),
                          child: SizedBox(
                            height: 38,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon, size: 17, color: ink),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          fontSize: 13.5,
                                          color: ink,
                                          fontVariations: [
                                            FontVariation(
                                              'wght',
                                              active == tab ? 600 : 480,
                                            ),
                                          ],
                                        ),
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
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 1. Layout tab — true 3-zone (`Left | Centre | Right`) live mirror + palette.

class _LayoutPage extends StatelessWidget {
  const _LayoutPage({
    required this.zones,
    required this.selected,
    required this.onSelect,
    required this.edit,
    required this.onEnableEditMode,
  });

  final ShelfZones zones;
  final (ShelfZone zone, int index)? selected;
  final ValueChanged<(ShelfZone, int)?> onSelect;
  final void Function(
    MaterialYouPreferences Function(MaterialYouPreferences), {
    bool recordUndo,
  })
  edit;
  final VoidCallback onEnableEditMode;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    final labelStyle = (text.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 13.5,
      height: 1.22,
      color: sys.onPanel,
      fontVariations: const [FontVariation('wght', 450)],
    );
    final boxFill = Color.alphaBlend(
      sys.controlOn.withValues(alpha: 0.13),
      sys.panel,
    );
    final cardFill = Color.lerp(sys.panel, sys.control, 0.55)!;

    void handleDrop(ShelfComponentDragData data, ShelfZone toZone, int toIndex) {
      onSelect(null);
      edit((p) {
        final current = p.shelfZones;
        final next = data.isOnBar
            ? moveShelfComponent(
                current,
                fromZone: data.fromZone!,
                fromIndex: data.fromIndex!,
                toZone: toZone,
                toIndex: toIndex,
              )
            : insertShelfComponentInZone(
                current,
                componentId: data.type,
                toZone: toZone,
                toIndex: toIndex,
              );
        return p.copyWith(shelfZones: next);
      });
    }

    void handleAdd(ShelfComponentMeta meta) {
      if (meta.required) return;
      onSelect(null);
      final targetZone = defaultZoneForComponent(meta.id);
      edit((p) {
        final current = p.shelfZones;
        return p.copyWith(
          shelfZones: insertShelfComponentInZone(
            current,
            componentId: meta.id,
            toZone: targetZone,
            toIndex: current.itemsIn(targetZone).length,
          ),
        );
      });
    }

    void handleRemove(ShelfZone zone, int index) {
      onSelect(null);
      edit(
        (p) => p.copyWith(
          shelfZones: removeShelfComponentInZone(
            p.shelfZones,
            zone: zone,
            index: index,
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Outlined 3-zone mirror matching the actual Left | Centre | Right
        // positions of the edge-to-edge taskbar below.
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: boxFill,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: sys.controlOn, width: 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, zone) in ShelfZone.values.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _MirrorZoneColumn(
                        sys: sys,
                        zone: zone,
                        items: zones.itemsIn(zone),
                        selected: selected,
                        onSelect: onSelect,
                        onDrop: (data, idx) => handleDrop(data, zone, idx),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Drag components across Left, Centre, or Right — here or directly on the bar',
                textAlign: TextAlign.center,
                style: text.labelSmall?.copyWith(
                  color: sys.onPanelVariant,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Quick 3-zone presets.
        Row(
          children: [
            for (final (i, preset) in const [
              ('centred', 'Centred'),
              ('split', '3-Zone'),
              ('desktop', 'Desktop'),
              ('minimal', 'Minimal'),
            ].indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: _StadiumChoice(
                  sys: sys,
                  label: preset.$2,
                  selected: zones == shelfZonePresets[preset.$1],
                  onTap: () {
                    onSelect(null);
                    edit(
                      (p) => p.copyWith(
                        shelfZones: shelfZonePresets[preset.$1]!,
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        // Dropping any on-bar pill onto the available sections removes it.
        DragTarget<ShelfComponentDragData>(
          onWillAcceptWithDetails: (d) => d.data.isOnBar && d.data.type != 'apps',
          onAcceptWithDetails: (d) {
            if (d.data.isOnBar) {
              handleRemove(d.data.fromZone!, d.data.fromIndex!);
            }
          },
          builder: (context, removing, _) {
            final isRemoving = removing.isNotEmpty;
            return Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (sIdx, section)
                        in shelfComponentSections.indexed)
                      _ExpressiveCard(
                        fill: cardFill,
                        index: sIdx,
                        total: shelfComponentSections.length,
                        icon: section.icon,
                        title: section.title,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            const columns = 4;
                            const gap = 8.0;
                            final cell =
                                (constraints.maxWidth - gap * (columns - 1)) /
                                columns;
                            final sectionItems = [
                              for (final meta in shelfComponentCatalog)
                                if (meta.section == section.title) meta,
                            ];
                            return Wrap(
                              spacing: gap,
                              runSpacing: 14,
                              children: [
                                for (final meta in sectionItems)
                                  SizedBox(
                                    width: cell,
                                    child: _AvailableComponentTile(
                                      sys: sys,
                                      meta: meta,
                                      labelStyle: labelStyle,
                                      added:
                                          !meta.repeatable &&
                                          zones.contains(meta.id),
                                      onAdd: () => handleAdd(meta),
                                      onDragStarted: onEnableEditMode,
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
                if (isRemoving)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.errorContainer.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(26),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.error,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 22,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Drop to remove from taskbar',
                                style: text.titleSmall?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onErrorContainer,
                                  fontVariations: const [
                                    FontVariation('wght', 600),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One of the three physical zone columns (`Left`, `Centre`, `Right`) inside
/// the outlined bar mirror.
class _MirrorZoneColumn extends StatelessWidget {
  const _MirrorZoneColumn({
    required this.sys,
    required this.zone,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onDrop,
  });

  final SystemRoles sys;
  final ShelfZone zone;
  final List<String> items;
  final (ShelfZone, int)? selected;
  final ValueChanged<(ShelfZone, int)?> onSelect;
  final void Function(ShelfComponentDragData data, int targetIndex) onDrop;

  @override
  Widget build(BuildContext context) {
    final title = switch (zone) {
      ShelfZone.left => 'Left',
      ShelfZone.center => 'Centre',
      ShelfZone.right => 'Right',
    };
    final align = switch (zone) {
      ShelfZone.left => CrossAxisAlignment.start,
      ShelfZone.center => CrossAxisAlignment.center,
      ShelfZone.right => CrossAxisAlignment.end,
    };

    return DragTarget<ShelfComponentDragData>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => onDrop(
        d.data,
        d.data.fromZone == zone ? math.max(0, items.length - 1) : items.length,
      ),
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.fromLTRB(7, 6, 7, 7),
          decoration: BoxDecoration(
            color: hovering
                ? sys.controlOn.withValues(alpha: 0.16)
                : sys.panel.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: hovering
                  ? sys.controlOn
                  : sys.onPanel.withValues(alpha: 0.10),
              width: hovering ? 1.6 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: align,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: sys.onPanelVariant,
                  fontSize: 11,
                  fontVariations: const [FontVariation('wght', 600)],
                ),
              ),
              const SizedBox(height: 6),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    hovering ? 'Drop here' : 'Empty',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: hovering
                          ? sys.controlOn
                          : sys.onPanelVariant.withValues(alpha: 0.55),
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 4,
                  runSpacing: 5,
                  alignment: switch (zone) {
                    ShelfZone.left => WrapAlignment.start,
                    ShelfZone.center => WrapAlignment.center,
                    ShelfZone.right => WrapAlignment.end,
                  },
                  children: [
                    for (var i = 0; i < items.length; i++)
                      _MirrorComponentPill(
                        key: ValueKey('mirror:${zone.name}:$i:${items[i]}'),
                        sys: sys,
                        zone: zone,
                        index: i,
                        meta: shelfComponentMeta(items[i]),
                        selected:
                            selected != null &&
                            selected!.$1 == zone &&
                            selected!.$2 == i,
                        onTap: () => onSelect(
                          selected != null &&
                                  selected!.$1 == zone &&
                                  selected!.$2 == i
                              ? null
                              : (zone, i),
                        ),
                        onDrop: (data) => onDrop(data, i),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MirrorComponentPill extends StatelessWidget {
  const _MirrorComponentPill({
    required this.sys,
    required this.zone,
    required this.index,
    required this.meta,
    required this.selected,
    required this.onTap,
    required this.onDrop,
    super.key,
  });

  final SystemRoles sys;
  final ShelfZone zone;
  final int index;
  final ShelfComponentMeta meta;
  final bool selected;
  final VoidCallback onTap;
  final ValueChanged<ShelfComponentDragData> onDrop;

  @override
  Widget build(BuildContext context) {
    final pill = Material(
      color: sys.control,
      shape: StadiumBorder(
        side: selected
            ? BorderSide(color: sys.controlOn, width: 2)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: sys.onPanel.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(meta.icon, size: 15, color: sys.onPanel),
              const SizedBox(width: 4),
              Text(
                meta.label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: sys.onPanel,
                  fontSize: 12,
                  fontVariations: const [FontVariation('wght', 500)],
                ),
              ),
            ],
          ),
        ),
      ),
    );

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

    return DragTarget<ShelfComponentDragData>(
      onWillAcceptWithDetails: (d) =>
          d.data.fromZone != zone || d.data.fromIndex != index,
      onAcceptWithDetails: (d) => onDrop(d.data),
      builder: (context, candidates, _) => Draggable<ShelfComponentDragData>(
        data: ShelfComponentDragData(
          type: meta.id,
          fromZone: zone,
          fromIndex: index,
        ),
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: feedback,
        ),
        childWhenDragging: Opacity(opacity: 0.3, child: pill),
        child: candidates.isEmpty
            ? pill
            : DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: ShapeDecoration(
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: sys.onPanel.withValues(alpha: 0.72),
                      width: 1.8,
                    ),
                  ),
                ),
                child: pill,
              ),
      ),
    );
  }
}

class _AvailableComponentTile extends StatelessWidget {
  const _AvailableComponentTile({
    required this.sys,
    required this.meta,
    required this.labelStyle,
    required this.added,
    required this.onAdd,
    required this.onDragStarted,
  });

  final SystemRoles sys;
  final ShelfComponentMeta meta;
  final TextStyle labelStyle;
  final bool added;
  final VoidCallback onAdd;
  final VoidCallback onDragStarted;

  @override
  Widget build(BuildContext context) {
    final ink = sys.onPanel.withValues(alpha: added ? 0.38 : 1.0);
    final tile = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 68,
          height: 50,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Material(
                  color: sys.control.withValues(alpha: added ? 0.55 : 1.0),
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: added ? null : onAdd,
                    hoverColor: sys.onPanel.withValues(alpha: 0.08),
                    child: Center(child: Icon(meta.icon, size: 22, color: ink)),
                  ),
                ),
              ),
              if (!added)
                Positioned(
                  top: -2,
                  right: -4,
                  child: Tooltip(
                    message: 'Add ${meta.label}',
                    child: Material(
                      color: sys.controlOn,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onAdd,
                        child: SizedBox.square(
                          dimension: 24,
                          child: Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: sys.onControlOn,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Text(
          meta.label,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: labelStyle.copyWith(color: ink),
        ),
      ],
    );

    if (added) return tile;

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

    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Draggable<ShelfComponentDragData>(
        data: ShelfComponentDragData(type: meta.id),
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: onDragStarted,
        feedback: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: feedback,
        ),
        childWhenDragging: Opacity(opacity: 0.38, child: tile),
        child: tile,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. Icons tab — icons, indicators, launcher button, visibility, strip details.

class _IconsPage extends StatelessWidget {
  const _IconsPage({required this.prefs, required this.edit});

  final MaterialYouPreferences prefs;
  final void Function(
    MaterialYouPreferences Function(MaterialYouPreferences), {
    bool recordUndo,
  })
  edit;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final cardFill = Color.lerp(sys.panel, sys.control, 0.55)!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ExpressiveCard(
          fill: cardFill,
          index: 0,
          total: 2,
          icon: Icons.apps_rounded,
          title: 'Icons & indicators',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SubLabel(sys: sys, text: 'Icon size'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfIconSize,
                options: const [
                  ('compact', 'XS'),
                  ('small', 'S'),
                  ('default', 'M'),
                  ('large', 'L'),
                  ('xlarge', 'XL'),
                ],
                onSelected: (v) => edit((p) => p.copyWith(shelfIconSize: v)),
              ),
              const SizedBox(height: 12),
              _SubLabel(sys: sys, text: 'Spacing'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfIconSpacing,
                options: const [
                  ('tight', 'Tight'),
                  ('normal', 'Normal'),
                  ('relaxed', 'Relaxed'),
                  ('airy', 'Airy'),
                ],
                onSelected: (v) =>
                    edit((p) => p.copyWith(shelfIconSpacing: v)),
              ),
              const SizedBox(height: 12),
              _SubLabel(sys: sys, text: 'Icon plate'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfIconShape,
                options: const [
                  ('circle', 'Circle'),
                  ('squircle', 'Squircle'),
                  ('rounded', 'Square'),
                  ('bare', 'Bare'),
                  ('tinted', 'Tinted'),
                ],
                onSelected: (v) => edit((p) => p.copyWith(shelfIconShape: v)),
              ),
              const SizedBox(height: 12),
              _SubLabel(sys: sys, text: 'Running indicator'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfIndicatorStyle,
                options: const [
                  ('dash', 'Dash'),
                  ('dot', 'Dot'),
                  ('pill', 'Pill'),
                  ('halo', 'Halo'),
                  ('none', 'Off'),
                ],
                onSelected: (v) =>
                    edit((p) => p.copyWith(shelfIndicatorStyle: v)),
              ),
              const SizedBox(height: 12),
              _SubLabel(sys: sys, text: 'Launcher button'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfLauncherStyle,
                options: const [
                  ('pill', 'Wide pill'),
                  ('circle', 'Round'),
                  ('icon', 'Minimal'),
                ],
                onSelected: (v) =>
                    edit((p) => p.copyWith(shelfLauncherStyle: v)),
              ),
            ],
          ),
        ),
        _ExpressiveCard(
          fill: cardFill,
          index: 1,
          total: 2,
          icon: Icons.view_stream_rounded,
          title: 'Visibility & app strip',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SubLabel(sys: sys, text: 'Auto-hide'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfAutoHide,
                options: const [
                  ('never', 'Always show'),
                  ('auto', 'Auto-hide'),
                  ('intellihide', 'Smart hide'),
                ],
                onSelected: (v) => edit((p) => p.copyWith(shelfAutoHide: v)),
              ),
              const SizedBox(height: 10),
              _ExpressiveToggle(
                sys: sys,
                label: 'App labels on running pills',
                value: prefs.shelfShowLabels,
                onChanged: (v) => edit((p) => p.copyWith(shelfShowLabels: v)),
              ),
              _ExpressiveToggle(
                sys: sys,
                label: 'Hover window previews',
                value: prefs.hoverWindowPreviews,
                onChanged: (v) =>
                    edit((p) => p.copyWith(hoverWindowPreviews: v)),
              ),
              _ExpressiveToggle(
                sys: sys,
                label: 'Notification badges',
                value: prefs.shelfShowBadges,
                onChanged: (v) => edit((p) => p.copyWith(shelfShowBadges: v)),
              ),
              _ExpressiveToggle(
                sys: sys,
                label: 'Pinned / running divider',
                value: prefs.shelfShowDivider,
                onChanged: (v) =>
                    edit((p) => p.copyWith(shelfShowDivider: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 3. Motion tab — hover effects, launch/alert animations, springs, clicks.

class _MotionPage extends StatelessWidget {
  const _MotionPage({
    required this.prefs,
    required this.edit,
    required this.onTestAnimation,
  });

  final MaterialYouPreferences prefs;
  final void Function(
    MaterialYouPreferences Function(MaterialYouPreferences), {
    bool recordUndo,
  })
  edit;
  final VoidCallback onTestAnimation;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final cardFill = Color.lerp(sys.panel, sys.control, 0.55)!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ExpressiveCard(
          fill: cardFill,
          index: 0,
          total: 3,
          icon: Icons.waves_rounded,
          title: 'Hover motion',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (value, label, icon) in const [
                ('magnify', 'Wave magnify', Icons.waves_rounded),
                ('lift', 'Float lift', Icons.north_rounded),
                ('scale', 'Classic', Icons.zoom_out_map_rounded),
                ('glow', 'Accent glow', Icons.flare_rounded),
                ('tilt', '3D tilt', Icons.threed_rotation_rounded),
                ('none', 'None', Icons.block_rounded),
              ])
                _StadiumIconChip(
                  sys: sys,
                  icon: icon,
                  label: label,
                  selected: prefs.shelfHoverEffect == value,
                  onTap: () => edit((p) => p.copyWith(shelfHoverEffect: value)),
                ),
            ],
          ),
        ),
        _ExpressiveCard(
          fill: cardFill,
          index: 1,
          total: 3,
          icon: Icons.auto_awesome_rounded,
          title: 'Launch & alerts',
          trailing: _HeaderStadiumButton(
            sys: sys,
            label: 'Preview',
            icon: Icons.play_arrow_rounded,
            accent: false,
            height: 34,
            onPressed: onTestAnimation,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfLaunchAnimation,
                options: const [
                  ('bounce', 'Bounce'),
                  ('pulse', 'Pulse'),
                  ('wiggle', 'Wiggle'),
                  ('none', 'Off'),
                ],
                onSelected: (v) {
                  edit((p) => p.copyWith(shelfLaunchAnimation: v));
                  if (v != 'none') onTestAnimation();
                },
              ),
              const SizedBox(height: 12),
              _SubLabel(sys: sys, text: 'Spring feel'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfMotionPreset,
                options: const [
                  ('fluid', 'Fluid'),
                  ('snappy', 'Snappy'),
                  ('bouncy', 'Bouncy'),
                  ('reduced', 'Calm'),
                ],
                onSelected: (v) =>
                    edit((p) => p.copyWith(shelfMotionPreset: v)),
              ),
            ],
          ),
        ),
        _ExpressiveCard(
          fill: cardFill,
          index: 2,
          total: 3,
          icon: Icons.touch_app_rounded,
          title: 'Interactions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SubLabel(sys: sys, text: 'Clicking active app'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfClickAction,
                options: const [
                  ('toggle', 'Minimize'),
                  ('cycle', 'Cycle'),
                  ('preview', 'Preview'),
                ],
                onSelected: (v) => edit((p) => p.copyWith(shelfClickAction: v)),
              ),
              const SizedBox(height: 12),
              _SubLabel(sys: sys, text: 'Scroll wheel on apps'),
              const SizedBox(height: 6),
              _StadiumChoiceRow(
                sys: sys,
                current: prefs.shelfScrollAction,
                options: const [
                  ('cycle', 'Cycle windows'),
                  ('workspace', 'Workspaces'),
                  ('none', 'Off'),
                ],
                onSelected: (v) =>
                    edit((p) => p.copyWith(shelfScrollAction: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Shared M3 Expressive primitives matching `QuickSettingsPanel` & `QsEditPage`.

class _ExpressiveCard extends StatelessWidget {
  const _ExpressiveCard({
    required this.fill,
    required this.index,
    required this.total,
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final Color fill;
  final int index;
  final int total;
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: EdgeInsets.only(top: index == 0 ? 0 : 3),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(index == 0 ? 26 : 6),
          bottom: Radius.circular(index == total - 1 ? 26 : 6),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 21, color: sys.onPanel),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: text.titleMedium?.copyWith(
                    fontSize: 16.5,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 500)],
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _SubLabel extends StatelessWidget {
  const _SubLabel({required this.sys, required this.text});

  final SystemRoles sys;
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      color: sys.onPanelVariant,
      fontSize: 12.5,
      fontVariations: const [FontVariation('wght', 500)],
    ),
  );
}

class _StadiumChoiceRow extends StatelessWidget {
  const _StadiumChoiceRow({
    required this.sys,
    required this.current,
    required this.options,
    required this.onSelected,
  });

  final SystemRoles sys;
  final String current;
  final List<(String value, String label)> options;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, opt) in options.indexed) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: _StadiumChoice(
            sys: sys,
            label: opt.$2,
            selected: current == opt.$1,
            onTap: () => onSelected(opt.$1),
          ),
        ),
      ],
    ],
  );
}

class _StadiumChoice extends StatelessWidget {
  const _StadiumChoice({
    required this.sys,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final SystemRoles sys;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Squash(
    scaleX: 0.04,
    scaleY: 0.06,
    child: SpringValue(
      value: selected ? 1.0 : 0.0,
      spring: LiquidSprings.layout,
      builder: (context, t, _) {
        final k = t.clamp(0.0, 1.0);
        final fill = Color.lerp(sys.control, sys.controlOn, k)!;
        final ink = Color.lerp(sys.onPanel, sys.onControlOn, k)!;
        return Material(
          color: fill,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: ink.withValues(alpha: 0.08),
            child: SizedBox(
              height: 36,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontSize: 13,
                      color: ink,
                      fontVariations: [
                        FontVariation('wght', selected ? 600 : 460),
                      ],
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

class _StadiumIconChip extends StatelessWidget {
  const _StadiumIconChip({
    required this.sys,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final SystemRoles sys;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Squash(
    scaleX: 0.04,
    scaleY: 0.06,
    child: SpringValue(
      value: selected ? 1.0 : 0.0,
      spring: LiquidSprings.layout,
      builder: (context, t, _) {
        final k = t.clamp(0.0, 1.0);
        final fill = Color.lerp(sys.control, sys.controlOn, k)!;
        final ink = Color.lerp(sys.onPanel, sys.onControlOn, k)!;
        return Material(
          color: fill,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: ink.withValues(alpha: 0.08),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 17, color: ink),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontSize: 13.5,
                      color: ink,
                      fontVariations: [
                        FontVariation('wght', selected ? 600 : 480),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.sys,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final SystemRoles sys;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      type: MaterialType.transparency,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        hoverColor: sys.onPanel.withValues(alpha: 0.08),
        child: SizedBox.square(
          dimension: 40,
          child: Icon(icon, size: 22, color: sys.onPanel),
        ),
      ),
    ),
  );
}

class _HeaderStadiumButton extends StatelessWidget {
  const _HeaderStadiumButton({
    required this.sys,
    required this.label,
    required this.accent,
    required this.onPressed,
    this.icon,
    this.height = 40,
  });

  final SystemRoles sys;
  final String label;
  final bool accent;
  final VoidCallback onPressed;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fill = accent ? sys.controlOn : sys.control;
    final ink = accent ? sys.onControlOn : sys.onPanel;
    return Squash(
      scaleX: 0.04,
      scaleY: 0.06,
      child: Material(
        color: fill,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          hoverColor: ink.withValues(alpha: 0.08),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: icon == null ? 18 : 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon case final i?) ...[
                    Icon(i, size: 17, color: ink),
                    const SizedBox(width: 5),
                  ],
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 14.5,
                      color: ink,
                      fontVariations: const [FontVariation('wght', 520)],
                    ),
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

class _ExpressiveToggle extends StatelessWidget {
  const _ExpressiveToggle({
    required this.sys,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final SystemRoles sys;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 42,
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: 14.5,
              color: sys.onPanel,
              fontVariations: const [FontVariation('wght', 450)],
            ),
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: sys.onControlOn,
          activeTrackColor: sys.controlOn,
          inactiveTrackColor: sys.control,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}
