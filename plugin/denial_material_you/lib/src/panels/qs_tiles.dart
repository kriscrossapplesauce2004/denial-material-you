import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/motion.dart';
import 'qs_catalog.dart';
import 'qs_math.dart';

/// The 4-column grid under the Wi-Fi and Bluetooth tiles: Denial's own quick
/// settings and the ones plugins add, in the user's order.
class QsToggleGridSection extends ConsumerStatefulWidget {
  const QsToggleGridSection({this.onOpen, super.key});

  /// Opens a tile's page of settings.
  final ValueChanged<String>? onOpen;

  @override
  ConsumerState<QsToggleGridSection> createState() =>
      _QsToggleGridSectionState();
}

class _QsToggleGridSectionState extends ConsumerState<QsToggleGridSection> {
  @override
  void initState() {
    super.initState();
    // Other programs change the power profile while the panel is closed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(qsPowerProfileProvider.notifier).refresh());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(materialYouPreferencesProvider);
    final tiles = {for (final t in watchQsTiles(context, ref)) t.id: t};
    final layout = resolveQsTiles(
      saved: prefs.quickTiles,
      compact: prefs.compactTiles,
      hidden: prefs.hiddenTiles,
      available: tiles.keys.toList(),
    );
    final rows = packQsTileRows([
      for (final id in layout.order)
        if (tiles.containsKey(id)) id,
    ], layout.compact);

    return LayoutBuilder(
      builder: (context, constraints) {
        const columns = QsLayoutMetrics.gridColumns;
        const gap = QsLayoutMetrics.gridGap;
        final cell = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0) const SizedBox(height: gap),
              Row(
                children: [
                  for (final (j, placed) in row.tiles.indexed) ...[
                    if (j > 0) const SizedBox(width: gap),
                    SizedBox(
                      key: ValueKey(placed.key),
                      width: cell * placed.span + gap * (placed.span - 1),
                      height: QsLayoutMetrics.gridTileHeight,
                      child: QsPillTile(
                        tile: tiles[placed.key]!,
                        wide: placed.span > 1,
                        onOpen:
                            tiles[placed.key]!.hasPage && widget.onOpen != null
                            ? () => widget.onOpen!(placed.key)
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

/// A Quick Settings tile: a solid stadium, darker than the panel, that turns
/// into a rounded square and fills with the accent when it is on.
/// Compact tiles show only the icon (the label is the tooltip); wide tiles
/// show the icon in its chip with the label beside it. As on a Googlebook,
/// the icon switches and the name opens the settings; a compact tile has no
/// name, so a right click or a long press does.
class QsPillTile extends StatelessWidget {
  const QsPillTile({
    required this.tile,
    this.wide = false,
    this.onOpen,
    super.key,
  });

  final QsTileView tile;
  final bool wide;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final QsTileView(:icon, :label, :subtitle, :on, :busy, :onTap) = tile;
    final enabled = tile.enabled && !busy;
    if (wide) {
      return QsWideTile(
        icon: icon,
        title: label,
        subtitle: busy ? 'Working…' : subtitle,
        on: on,
        onToggle: enabled ? onTap : null,
        onOpen: onOpen,
      );
    }
    final sys = MaterialYouScope.of(context).sys;
    return Tooltip(
      message: subtitle.isEmpty ? label : '$label: $subtitle',
      child: Semantics(
        button: true,
        toggled: on,
        enabled: enabled,
        label: busy ? '$label, working' : label,
        child: SpringValue(
          value: on ? 1.0 : 0.0,
          spring: LiquidSprings.layout,
          builder: (context, t, _) {
            final k = t.clamp(0.0, 1.0);
            final fill = Color.lerp(sys.control, sys.controlOn, k)!;
            final ink = Color.lerp(
              sys.onPanel,
              sys.onControlOn,
              k,
            )!.withValues(alpha: tile.enabled ? 1 : 0.38);
            return Material(
              color: fill,
              shape: _tileShape(QsLayoutMetrics.compactTileHeight, k),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: enabled ? onTap : null,
                onLongPress: onOpen,
                onSecondaryTap: onOpen,
                hoverColor: ink.withValues(alpha: 0.08),
                highlightColor: ink.withValues(alpha: 0.12),
                splashFactory: NoSplash.splashFactory,
                child: Center(
                  child: busy
                      ? SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: ink,
                          ),
                        )
                      : Icon(icon, size: 22, color: ink),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// From a stadium of [height] to a rounded square, as a tile turns on.
ShapeBorder _tileShape(double height, double on) => RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(
    height / 2 + (QsLayoutMetrics.gridTileRadius - height / 2) * on,
  ),
);

/// A two-column tile (Wi-Fi, Bluetooth, or any tile made wide). The body
/// stays dark; only the icon chip lights up when the tile is on. Both turn
/// from round into rounded squares. The icon toggles; the label opens
/// the details when there are any, otherwise it toggles too.
class QsWideTile extends StatelessWidget {
  const QsWideTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.on,
    required this.onToggle,
    this.onOpen,
    super.key,
  });

  final IconData icon;
  final String title;

  /// Shown under the title when not empty.
  final String subtitle;
  final bool on;
  final VoidCallback? onToggle;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    final labelTap = onOpen ?? onToggle;
    return SpringValue(
      value: on ? 1.0 : 0.0,
      spring: LiquidSprings.layout,
      builder: (context, t, content) => Material(
        color: sys.control,
        shape: _tileShape(QsLayoutMetrics.heroTileHeight, t.clamp(0.0, 1.0)),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
      // Over the whole tile, so its highlight fills the pill. The icon
      // sits on top and takes its own presses.
      child: InkWell(
        onTap: labelTap,
        hoverColor: sys.onPanel.withValues(alpha: 0.06),
        focusColor: sys.onPanel.withValues(alpha: 0.08),
        highlightColor: sys.onPanel.withValues(alpha: 0.08),
        splashFactory: NoSplash.splashFactory,
        child: Row(
          children: [
            const SizedBox(width: 8),
            Semantics(
              button: true,
              toggled: on,
              label: title,
              child: Tooltip(
                message: on ? 'Turn off $title' : 'Turn on $title',
                child: SpringValue(
                  value: on ? 1.0 : 0.0,
                  spring: LiquidSprings.layout,
                  builder: (context, t, _) {
                    final k = t.clamp(0.0, 1.0);
                    const size = QsLayoutMetrics.iconChipSize;
                    final radius =
                        size / 2 +
                        (QsLayoutMetrics.iconChipOnRadius - size / 2) * k;
                    final ink = Color.lerp(sys.onPanel, sys.onControlOn, k)!;
                    return Material(
                      // Off, the whole tile is one colour.
                      color: Color.lerp(sys.control, sys.controlOn, k),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(radius),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onToggle,
                        hoverColor: ink.withValues(alpha: 0.10),
                        child: SizedBox.square(
                          dimension: size,
                          child: Icon(icon, size: 22, color: ink),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12, right: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontSize: 15,
                        height: 1.2,
                        color: sys.onPanel,
                        fontVariations: const [FontVariation('wght', 500)],
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          fontSize: 12.5,
                          height: 1.25,
                          color: sys.onPanel.withValues(alpha: 0.82),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _pluginSection = 'Plugins';

const _sectionIcons = <String, IconData>{
  'Connectivity': Icons.wifi_rounded,
  'Utilities': Icons.settings_rounded,
  _pluginSection: Icons.extension_rounded,
};

/// Edit tiles: the current tiles in an outlined box, laid out exactly as on
/// the main page, then every tile grouped by section. Tap a tile in the box
/// to select it (Remove takes it out), drag or tap the handle on its trailing
/// edge to make it wide or compact, drag tiles to reorder them or out of the
/// box to remove them, and tap + to add one.
class QsEditPage extends ConsumerStatefulWidget {
  const QsEditPage({required this.onBack, super.key});
  final VoidCallback onBack;
  @override
  ConsumerState<QsEditPage> createState() => _QsEditPageState();
}

class _QsEditPageState extends ConsumerState<QsEditPage> {
  final _undo =
      <({List<String> order, List<String> compact, List<String> hidden})>[];
  String? _selected;
  String? _hovered;

  /// The tile whose edge is being dragged, and the width under the pointer.
  /// It is saved once, on release.
  ({String key, double width})? _resize;
  var _available = const <String>[];

  ({List<String> order, Set<String> compact}) get _layout {
    final prefs = ref.read(materialYouPreferencesProvider);
    return resolveQsTiles(
      saved: prefs.quickTiles,
      compact: prefs.compactTiles,
      hidden: prefs.hiddenTiles,
      available: _available,
    );
  }

  void _write(List<String> order, List<String> compact, List<String> hidden) {
    final prefs = ref.read(materialYouPreferencesProvider);
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(
          prefs.copyWith(
            quickTiles: List.unmodifiable(order),
            compactTiles: List.unmodifiable(compact),
            hiddenTiles: List.unmodifiable(hidden),
          ),
        );
  }

  void _save({
    List<String>? order,
    Iterable<String>? compact,
    List<String>? hidden,
  }) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final layout = _layout;
    _undo.add((
      order: prefs.quickTiles,
      compact: prefs.compactTiles,
      hidden: prefs.hiddenTiles,
    ));
    _write(
      order ?? layout.order,
      (compact ?? layout.compact).toList(),
      hidden ?? prefs.hiddenTiles,
    );
  }

  void _remove(String key) {
    final hidden = ref.read(materialYouPreferencesProvider).hiddenTiles;
    setState(() => _selected = null);
    _save(order: _layout.order..remove(key), hidden: [...hidden, key]);
  }

  void _add(String key) {
    final layout = _layout;
    if (layout.order.contains(key)) return;
    final hidden = ref.read(materialYouPreferencesProvider).hiddenTiles;
    _save(
      order: [...layout.order, key],
      hidden: [
        for (final k in hidden)
          if (k != key) k,
      ],
    );
  }

  void _toggleWide(String key) {
    final compact = {..._layout.compact};
    if (!compact.remove(key)) compact.add(key);
    _save(compact: compact);
  }

  void _moveOnto(String key, String target) =>
      _save(order: moveQsTile(_layout.order, key, target));

  void _moveToEnd(String key) {
    final order = _layout.order;
    if (order.isNotEmpty && order.last == key) return;
    _save(order: [...order.where((k) => k != key), key]);
  }

  /// The tiles at their places, each with its resize handle. They are all
  /// children of one stack, so a tile that wraps to another row while its
  /// edge is dragged stays the same widget and the drag goes on.
  Widget _tileBox({
    required SystemRoles sys,
    required double width,
    required List<String> order,
    required Set<String> compact,
    required String? selected,
    required Widget Function(
      String key, {
      required bool wide,
      required double width,
    })
    slot,
  }) {
    const columns = QsLayoutMetrics.gridColumns;
    const gap = QsLayoutMetrics.gridGap;
    const height = QsLayoutMetrics.gridTileHeight;
    final cell = (width - gap * (columns - 1)) / columns;
    final wideWidth = cell * 2 + gap;
    final resize = _resize;
    bool wideAt(double w) => w > (cell + wideWidth) / 2;

    final rows = packQsTileRows(order, {
      for (final key in order)
        if (resize?.key == key ? !wideAt(resize!.width) : compact.contains(key))
          key,
    });
    final places = <({String key, double left, double top, double width})>[];
    for (final (i, row) in rows.indexed) {
      var left = 0.0;
      for (final tile in row.tiles) {
        final w = cell * tile.span + gap * (tile.span - 1);
        places.add((
          key: tile.key,
          left: left,
          top: i * (height + gap),
          width: w,
        ));
        left += w + gap;
      }
    }
    // The tile being resized lies over its neighbours.
    final dragged = places.indexWhere((p) => p.key == resize?.key);
    if (dragged >= 0) places.add(places.removeAt(dragged));

    return SizedBox(
      height: rows.length * (height + gap) - gap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final place in places)
            _PlacedTile(
              key: ValueKey(place.key),
              left: resize?.key == place.key
                  ? math.min(place.left, width - resize!.width)
                  : place.left,
              top: place.top,
              width: resize?.key == place.key ? resize!.width : place.width,
              height: height,
              following: resize?.key == place.key,
              onHover: (inside) => setState(() {
                if (inside) {
                  _hovered = place.key;
                } else if (_hovered == place.key) {
                  _hovered = null;
                }
              }),
              handle:
                  resize?.key == place.key ||
                      resize == null &&
                          (_hovered == place.key || selected == place.key)
                  ? _ResizeHandle(
                      sys: sys,
                      active: resize?.key == place.key,
                      onTap: () => _toggleWide(place.key),
                      onStart: () => setState(
                        () => _resize = (key: place.key, width: place.width),
                      ),
                      onDrag: (travel, from) => setState(
                        () => _resize = (
                          key: place.key,
                          width: (from + travel).clamp(cell, wideWidth),
                        ),
                      ),
                      onEnd: () {
                        final end = _resize;
                        setState(() => _resize = null);
                        if (end != null &&
                            wideAt(end.width) == compact.contains(place.key)) {
                          _toggleWide(place.key);
                        }
                      },
                      width: place.width,
                    )
                  : null,
              child: slot(
                place.key,
                wide: resize?.key == place.key
                    ? wideAt(resize!.width)
                    : !compact.contains(place.key),
                width: place.width,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    ref.watch(materialYouPreferencesProvider);
    final tiles = {for (final t in watchQsTiles(context, ref)) t.id: t};
    _available = tiles.keys.toList();
    final layout = _layout;
    final order = [
      for (final id in layout.order)
        if (tiles.containsKey(id)) id,
    ];
    final added = order.toSet();
    final selected = added.contains(_selected) ? _selected : null;
    final labelStyle = (text.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 14,
      height: 1.25,
      color: sys.onPanel,
      fontVariations: const [FontVariation('wght', 450)],
    );
    final boxFill = Color.alphaBlend(
      sys.controlOn.withValues(alpha: 0.13),
      sys.panel,
    );
    final cardFill = Color.lerp(sys.panel, sys.control, 0.55)!;

    Widget slot(String key, {required bool wide, required double width}) {
      final tile = _EditPreviewTile(
        sys: sys,
        icon: tiles[key]!.icon,
        label: tiles[key]!.label,
        labelStyle: labelStyle,
        wide: wide,
        selected: key == selected || key == _resize?.key,
        onTap: () => setState(() => _selected = key == selected ? null : key),
      );
      return DragTarget<String>(
        onWillAcceptWithDetails: (d) => d.data != key,
        onAcceptWithDetails: (d) => _moveOnto(d.data, key),
        builder: (context, candidates, _) => Draggable<String>(
          data: key,
          onDragStarted: () => setState(() => _selected = null),
          feedback: SizedBox(
            width: width,
            height: QsLayoutMetrics.gridTileHeight,
            child: Material(
              type: MaterialType.transparency,
              child: _EditPreviewTile(
                sys: sys,
                icon: tiles[key]!.icon,
                label: tiles[key]!.label,
                labelStyle: labelStyle,
                wide: wide,
                selected: true,
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: tile),
          child: candidates.isEmpty
              ? tile
              : DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: ShapeDecoration(
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: sys.onPanel.withValues(alpha: 0.6),
                        width: 1.5,
                      ),
                    ),
                  ),
                  child: tile,
                ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        QsLayoutMetrics.horizontalPadding,
        12,
        QsLayoutMetrics.horizontalPadding,
        QsLayoutMetrics.horizontalPadding,
      ),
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
                  'Edit tiles',
                  style: text.titleMedium?.copyWith(
                    fontSize: 18,
                    color: sys.onPanel,
                    fontVariations: const [FontVariation('wght', 500)],
                  ),
                ),
                Row(
                  children: [
                    _EditIconButton(
                      sys: sys,
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onPressed: widget.onBack,
                    ),
                    const Spacer(),
                    if (_undo.isNotEmpty)
                      _EditIconButton(
                        sys: sys,
                        icon: Icons.undo_rounded,
                        tooltip: 'Undo',
                        onPressed: () {
                          final last = _undo.removeLast();
                          setState(() => _selected = null);
                          _write(last.order, last.compact, last.hidden);
                        },
                      ),
                    const SizedBox(width: 4),
                    _RemoveButton(
                      sys: sys,
                      onPressed: selected == null
                          ? null
                          : () => _remove(selected),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          DragTarget<String>(
            onAcceptWithDetails: (d) => _moveToEnd(d.data),
            builder: (context, _, _) => Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: boxFill,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: sys.controlOn, width: 2),
              ),
              child: order.isEmpty
                  ? SizedBox(
                      height: QsLayoutMetrics.gridTileHeight,
                      child: Center(
                        child: Text(
                          'No tiles. Tap + below to add one.',
                          style: labelStyle.copyWith(color: sys.onPanelVariant),
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) => _tileBox(
                        sys: sys,
                        width: constraints.maxWidth,
                        order: order,
                        compact: layout.compact,
                        selected: selected,
                        slot: slot,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          // Dropping a tile from the box anywhere on the list removes it.
          DragTarget<String>(
            onWillAcceptWithDetails: (d) => added.contains(d.data),
            onAcceptWithDetails: (d) => _remove(d.data),
            builder: (context, _, _) {
              final sections = [
                for (final (title, keys) in qsTileSections)
                  (title, keys.where(tiles.containsKey).toList()),
                (
                  _pluginSection,
                  [
                    for (final id in tiles.keys)
                      if (!DenialQuickTiles.grid.contains(id)) id,
                  ],
                ),
              ].where((s) => s.$2.isNotEmpty).toList();
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (title, keys)) in sections.indexed)
                    Container(
                      margin: EdgeInsets.only(top: i == 0 ? 0 : 3),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                      decoration: BoxDecoration(
                        color: cardFill,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(i == 0 ? 26 : 6),
                          bottom: Radius.circular(
                            i == sections.length - 1 ? 26 : 6,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                _sectionIcons[title] ?? Icons.apps_rounded,
                                size: 22,
                                color: sys.onPanel,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                title,
                                style: text.titleMedium?.copyWith(
                                  fontSize: 17,
                                  color: sys.onPanel,
                                  fontVariations: const [
                                    FontVariation('wght', 500),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              const columns = QsLayoutMetrics.gridColumns;
                              const gap = QsLayoutMetrics.gridGap;
                              final cell =
                                  (constraints.maxWidth - gap * (columns - 1)) /
                                  columns;
                              return Wrap(
                                spacing: gap,
                                runSpacing: 16,
                                children: [
                                  for (final key in keys)
                                    SizedBox(
                                      width: cell,
                                      child: _AvailableTile(
                                        sys: sys,
                                        icon: tiles[key]!.icon,
                                        label: tiles[key]!.label,
                                        labelStyle: labelStyle,
                                        added: added.contains(key),
                                        onAdd: () => _add(key),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A tile in the Edit tiles box: the same stadium as on the main page, but a
/// tap selects it instead of switching it. The selected tile gets an accent
/// ring.
/// Colours come in as [sys] so the drag feedback, which is built in the
/// overlay, looks the same.
class _EditPreviewTile extends StatelessWidget {
  const _EditPreviewTile({
    required this.sys,
    required this.icon,
    required this.label,
    required this.labelStyle,
    required this.wide,
    required this.selected,
    this.onTap,
  });

  final SystemRoles sys;
  final IconData icon;
  final String label;
  final TextStyle labelStyle;
  final bool wide;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Material(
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
        child: wide
            ? Row(
                children: [
                  const SizedBox(width: 8),
                  Container(
                    width: QsLayoutMetrics.iconChipSize,
                    height: QsLayoutMetrics.iconChipSize,
                    decoration: BoxDecoration(
                      color: sys.panel,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 22, color: sys.onPanel),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle.copyWith(
                        fontSize: 15,
                        fontVariations: const [FontVariation('wght', 500)],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
              )
            : Center(child: Icon(icon, size: 22, color: sys.onPanel)),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        child: SizedBox.expand(child: body),
      ),
    );
  }
}

/// One tile of the Edit tiles box: springs to its place and size, or keeps up
/// with the pointer while [following]. The [handle] sits over its trailing
/// edge, beside the tile's own drag area rather than inside it, so pulling
/// the edge never picks the tile up.
class _PlacedTile extends StatelessWidget {
  const _PlacedTile({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.following,
    required this.onHover,
    required this.handle,
    required this.child,
    super.key,
  });

  final double left, top, width, height;
  final bool following;
  final ValueChanged<bool> onHover;
  final Widget? handle;
  final Widget child;

  static final _follow = LiquidSprings.of(3000, 1);

  @override
  Widget build(BuildContext context) {
    final spring = following ? _follow : LiquidSprings.layout;
    final content = MouseRegion(
      onEnter: (_) => onHover(true),
      onExit: (_) => onHover(false),
      child: Stack(
        children: [
          Positioned.fill(right: _ResizeHandle.overhang, child: child),
          if (handle case final handle?)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: _ResizeHandle.grabWidth,
              child: handle,
            ),
        ],
      ),
    );
    return SpringValue(
      value: left,
      spring: spring,
      builder: (context, left, _) => SpringValue(
        value: top,
        spring: LiquidSprings.layout,
        builder: (context, top, _) => SpringValue(
          value: width,
          spring: spring,
          builder: (context, width, _) => Positioned(
            left: left,
            top: top,
            width: width + _ResizeHandle.overhang,
            height: height,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// The bar on a tile's trailing edge. Drag it, or tap it to switch between
/// wide and compact. The whole end of the tile grabs it, not just the bar.
class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    required this.sys,
    required this.active,
    required this.width,
    required this.onTap,
    required this.onStart,
    required this.onDrag,
    required this.onEnd,
  });

  /// How far the grab area reaches past the tile, into the gap.
  static const double overhang = 5;
  static const double grabWidth = 30;

  final SystemRoles sys;
  final bool active;

  /// The tile's settled width, from which a drag starts.
  final double width;
  final VoidCallback onTap;
  final VoidCallback onStart;
  final void Function(double travel, double from) onDrag;
  final VoidCallback onEnd;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  static const _barWidth = 6.0;

  var _startX = 0.0;
  var _from = 0.0;
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final lively = _hovered || widget.active;
    return Semantics(
      button: true,
      label: 'Resize tile',
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeLeftRight,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onTap: widget.onTap,
          onHorizontalDragStart: (d) {
            _startX = d.globalPosition.dx;
            _from = widget.width;
            widget.onStart();
          },
          onHorizontalDragUpdate: (d) =>
              widget.onDrag(d.globalPosition.dx - _startX, _from),
          onHorizontalDragEnd: (_) => widget.onEnd(),
          onHorizontalDragCancel: () {
            if (widget.active) widget.onEnd();
          },
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(
                right: _ResizeHandle.overhang - _barWidth / 2,
              ),
              child: SpringValue(
                value: lively ? 20 : 16,
                spring: LiquidSprings.layout,
                builder: (context, height, _) => Container(
                  width: _barWidth,
                  height: height,
                  decoration: BoxDecoration(
                    color: widget.sys.controlOn,
                    borderRadius: BorderRadius.circular(_barWidth / 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tile in the section lists: a stadium with its name under it and a +
/// badge on its corner. Tiles already in the box are dimmed and inert.
class _AvailableTile extends StatelessWidget {
  const _AvailableTile({
    required this.sys,
    required this.icon,
    required this.label,
    required this.labelStyle,
    required this.added,
    required this.onAdd,
  });

  final SystemRoles sys;
  final IconData icon;
  final String label;
  final TextStyle labelStyle;
  final bool added;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final ink = sys.onPanel.withValues(alpha: added ? 0.38 : 1);
    return Semantics(
      button: !added,
      enabled: !added,
      label: added ? '$label, added' : 'Add $label',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: QsLayoutMetrics.gridTileHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Material(
                    color: sys.control.withValues(alpha: added ? 0.6 : 1),
                    shape: const StadiumBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: added ? null : onAdd,
                      hoverColor: sys.onPanel.withValues(alpha: 0.08),
                      child: Center(child: Icon(icon, size: 22, color: ink)),
                    ),
                  ),
                ),
                if (!added)
                  Positioned(
                    top: -1,
                    right: -5,
                    child: Tooltip(
                      message: 'Add $label',
                      child: Material(
                        color: sys.controlOn,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onAdd,
                          child: SizedBox.square(
                            dimension: 26,
                            child: Icon(
                              Icons.add_rounded,
                              size: 18,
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
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: labelStyle.copyWith(color: ink),
          ),
        ],
      ),
    );
  }
}

class _EditIconButton extends StatelessWidget {
  const _EditIconButton({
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
  Widget build(BuildContext context) {
    return Tooltip(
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
            child: Icon(icon, size: 24, color: sys.onPanel),
          ),
        ),
      ),
    );
  }
}

/// The accent stadium on the right of the header; it removes the selected
/// tile, and is greyed out until one is selected.
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.sys, required this.onPressed});

  final SystemRoles sys;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Tooltip(
      message: enabled ? 'Remove the selected tile' : 'Select a tile to remove',
      child: Material(
        color: enabled ? sys.controlOn : sys.control,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'Remove',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 15,
                    color: enabled
                        ? sys.onControlOn
                        : sys.onPanel.withValues(alpha: 0.38),
                    fontVariations: const [FontVariation('wght', 500)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
