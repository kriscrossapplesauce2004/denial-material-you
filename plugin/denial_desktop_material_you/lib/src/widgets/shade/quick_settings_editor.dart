import 'package:material_ui/material_ui.dart' show ColorScheme, IconData, Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/system_services.dart';

import '../../state/mobile_quick_tile_edit.dart';
import '../../state/mobile_quick_tile_layout.dart';
import '../google/google_look.dart';
import 'quick_settings_tiles.dart';
import 'shade_reference_geometry.dart';

/// The headings the edit page files tiles under.
enum _TileCategory {
  connectivity('Connectivity', Icons.wifi_rounded),
  utilities('Utilities', Icons.settings_rounded),
  display('Display', Icons.brightness_medium_outlined),
  sound('Sound', Icons.volume_up_rounded),
  plugins('From plugins', Icons.extension_rounded);

  const _TileCategory(this.title, this.icon);

  final String title;
  final IconData icon;

  static _TileCategory of(String id) => switch (id) {
    MobileQuickTileIds.wifi ||
    MobileQuickTileIds.bluetooth ||
    MobileQuickTileIds.mobileData ||
    MobileQuickTileIds.airplaneMode => connectivity,
    MobileQuickTileIds.brightness ||
    MobileQuickTileIds.saturation ||
    MobileQuickTileIds.autoRotate ||
    MobileQuickTileIds.desktopMode => display,
    MobileQuickTileIds.volume ||
    MobileQuickTileIds.media ||
    MobileQuickTileIds.dnd => sound,
    _ when MobileQuickTileIds.all.contains(id) => utilities,
    _ => plugins,
  };
}

/// Googlebook's "Edit tiles" page: the tiles in use in an outlined box, and
/// every tile there is below it by category. Leaving the page keeps the
/// changes.
class QuickSettingsEditor extends ConsumerStatefulWidget {
  const QuickSettingsEditor({
    required this.items,
    required this.scrollController,
    this.heightFactor = 1,
    super.key,
  });

  /// Every tile this device can show, by id.
  final Map<String, QuickSettingsGridItem> items;
  final ScrollController scrollController;
  final double heightFactor;

  @override
  ConsumerState<QuickSettingsEditor> createState() =>
      _QuickSettingsEditorState();
}

class _QuickSettingsEditorState extends ConsumerState<QuickSettingsEditor> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final edit = ref.watch(mobileQuickTileEditProvider);
    final controller = ref.read(mobileQuickTileEditProvider.notifier);
    final scheme = GoogleLook.of(context);
    final inUse = edit.visible.toSet();
    final grid = [
      for (final id in edit.visible)
        if (widget.items[id] case final item?
            when item.span != QuickTileSpan.full)
          item.sized(edit.sizes[id]),
    ];
    final selected = grid.any((item) => item.id == _selected)
        ? _selected
        : null;

    final categories = <_TileCategory, List<QuickSettingsGridItem>>{};
    for (final item in widget.items.values) {
      (categories[_TileCategory.of(item.id)] ??= []).add(item);
    }

    void remove(String id) {
      setState(() => _selected = null);
      controller.remove(id);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(context, scheme, edit, selected, remove),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: GoogleLook.glassOf(context).effectivePanelOpacity < 1
                ? scheme.primary.withValues(alpha: 0.12)
                : Color.lerp(
                    scheme.surfaceContainer,
                    scheme.surfaceBright,
                    0.5,
                  ),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: scheme.primary, width: 2),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: QuickSettingsTiles(
              visibleTiles: grid,
              editing: true,
              selected: selected,
              heightFactor: widget.heightFactor,
              scrollController: widget.scrollController,
              onSelect: (id) => setState(() => _selected = id),
              onReorder: (id, index) =>
                  controller.drag(id, _layoutIndex(edit.visible, id, index)),
              onReorderEnd: controller.endDrag,
              onRemove: remove,
              onResize: controller.resize,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final category in _TileCategory.values)
          if (categories[category] case final items?)
            _Category(
              category: category,
              items: items,
              inUse: inUse,
              onAdd: (id) {
                ref.read(hapticsServiceProvider).tick();
                controller.add(id);
              },
              onRemove: remove,
            ),
        const SizedBox(height: 4),
        Center(
          child: _Pill(
            label: context.l10n.settingsColorPickerReset,
            fill: scheme.surfaceContainerHighest,
            color: scheme.onSurface,
            onPressed: () {
              setState(() => _selected = null);
              controller.reset();
            },
          ),
        ),
      ],
    );
  }

  /// Sliders sit above the grid, so a place in the grid is not yet a place
  /// among all the tiles in use.
  int _layoutIndex(List<String> visible, String id, int gridIndex) {
    final others = [
      for (final other in visible)
        if (other != id) other,
    ];
    var seen = 0;
    for (var index = 0; index < others.length; index++) {
      final item = widget.items[others[index]];
      if (item == null || item.span == QuickTileSpan.full) continue;
      if (seen == gridIndex) return index;
      seen++;
    }
    return others.length;
  }

  Widget _header(
    BuildContext context,
    ColorScheme scheme,
    MobileQuickTileEditState edit,
    String? selected,
    ValueChanged<String> remove,
  ) {
    final controller = ref.read(mobileQuickTileEditProvider.notifier);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          QuickSettingsIconButton(
            label: context.l10n.lockEditorDone,
            icon: Icons.arrow_back_rounded,
            onPressed: controller.finish,
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Edit tiles',
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
          if (selected != null)
            _Pill(
              label: context.l10n.homeWidgetRemove,
              fill: scheme.primary,
              color: scheme.onPrimary,
              onPressed: () => remove(selected),
            )
          else if (edit.canUndo)
            _Pill(
              label: 'Undo',
              fill: scheme.surfaceContainerHighest,
              color: scheme.onSurface,
              onPressed: controller.undo,
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _Category extends StatelessWidget {
  const _Category({
    required this.category,
    required this.items,
    required this.inUse,
    required this.onAdd,
    required this.onRemove,
  });

  final _TileCategory category;
  final List<QuickSettingsGridItem> items;
  final Set<String> inUse;
  final ValueChanged<String> onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final scale = ShadeReferenceGeometry.inverseScaleOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Icon(
                      category.icon,
                      size: 22 * scale,
                      color: scheme.onSurface,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          category.title,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) => Wrap(
                  runSpacing: 10,
                  children: [
                    for (final item in items)
                      SizedBox(
                        width: constraints.maxWidth / 4,
                        child: _Choice(
                          item: item,
                          inUse: inUse.contains(item.id),
                          onAdd: () => onAdd(item.id),
                          onRemove: () => onRemove(item.id),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One tile there is: a plus adds it, and one already in use is dimmed
/// and ticked. A
/// slider has no place in the box above, so a minus here takes it away.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.item,
    required this.inUse,
    required this.onAdd,
    required this.onRemove,
  });

  final QuickSettingsGridItem item;
  final bool inUse;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final scale = ShadeReferenceGeometry.inverseScaleOf(context);
    final slider = item.span == QuickTileSpan.full;
    final dimmed = inUse && !slider;
    final alpha = dimmed ? 0.62 : 1.0;
    final onTap = !inUse
        ? onAdd
        : slider
        ? onRemove
        : null;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: item.label,
      hint: onTap == null ? 'Already in use' : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: [
                SizedBox(
                  height: 62,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest.withValues(
                              alpha:
                                  scheme.surfaceContainerHighest.a *
                                  (dimmed ? 0.5 : 1),
                            ),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Center(
                            child: Icon(
                              item.icon,
                              size: 24 * scale,
                              color: scheme.onSurface.withValues(alpha: alpha),
                            ),
                          ),
                        ),
                      ),
                      if (onTap != null || dimmed)
                        PositionedDirectional(
                          top: 0,
                          end: 0,
                          child: AnimatedContainer(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : Motion.pill,
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: dimmed
                                  ? scheme.secondaryContainer
                                  : scheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              dimmed
                                  ? Icons.check_rounded
                                  : inUse
                                  ? Icons.remove_rounded
                                  : Icons.add_rounded,
                              size: (dimmed ? 15 : 18) * scale,
                              color: dimmed
                                  ? scheme.onSecondaryContainer
                                  : scheme.onPrimary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: alpha),
                    fontSize: 13,
                    height: 1.2,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.fill,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color fill;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 15,
                height: 1.2,
                fontWeight: FontWeight.w500,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
