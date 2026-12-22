import 'package:flutter/material.dart';

import '../widgets/symbols.dart';
import 'shelf_components_math.dart';

export 'shelf_components_math.dart';

/// Drag payload shared between the real 3-zone taskbar in Edit Mode, the
/// outlined 3-zone bar mirror inside the sheet, and the component palette.
@immutable
final class ShelfComponentDragData {
  const ShelfComponentDragData({
    required this.type,
    this.fromZone,
    this.fromIndex,
  });

  /// Component ID from [allShelfComponentIds].
  final String type;

  /// Source zone when dragging an existing component on the bar; null when
  /// dragging a new component out of the palette.
  final ShelfZone? fromZone;

  /// Source index within [fromZone] when moving an existing component.
  final int? fromIndex;

  bool get isOnBar => fromZone != null && fromIndex != null;
}

/// UI metadata for each modular component that can be dragged onto the bar.
@immutable
final class ShelfComponentMeta {
  const ShelfComponentMeta({
    required this.id,
    required this.label,
    required this.icon,
    required this.section,
    this.repeatable = false,
    this.required = false,
  });

  final String id;
  final String label;
  final IconData icon;
  final String section;
  final bool repeatable;
  final bool required;
}

/// Ordered section definitions matching `QsEditPage`'s grouped section layout.
const List<({String title, IconData icon})> shelfComponentSections = [
  (title: 'Navigation', icon: Symbols.explore),
  (title: 'Controls', icon: Symbols.widgets),
];

/// Full catalog of taskbar components in palette display order.
const List<ShelfComponentMeta> shelfComponentCatalog = <ShelfComponentMeta>[
  ShelfComponentMeta(
    id: 'launcher',
    label: 'Launcher',
    icon: Symbols.apps,
    section: 'Navigation',
  ),
  ShelfComponentMeta(
    id: 'apps',
    label: 'Apps',
    icon: Symbols.viewCarousel,
    section: 'Navigation',
    required: true,
  ),
  ShelfComponentMeta(
    id: 'workspaces',
    label: 'Workspaces',
    icon: Symbols.workspaces,
    section: 'Navigation',
  ),
  ShelfComponentMeta(
    id: 'show_desktop',
    label: 'Desktop',
    icon: Symbols.desktopWindows,
    section: 'Navigation',
  ),
  ShelfComponentMeta(
    id: 'clock',
    label: 'Clock',
    icon: Symbols.schedule,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'quick_settings',
    label: 'Quick settings',
    icon: Symbols.tune,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'notifications',
    label: 'Alerts',
    icon: Symbols.notifications,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'media',
    label: 'Now playing',
    icon: Symbols.musicNote,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'phone',
    label: 'Phone',
    icon: Symbols.mobile,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'divider',
    label: 'Divider',
    icon: Symbols.moreVert,
    section: 'Controls',
    repeatable: true,
  ),
];

/// Looks up [ShelfComponentMeta] for [id].
ShelfComponentMeta shelfComponentMeta(String id) {
  for (final meta in shelfComponentCatalog) {
    if (meta.id == id) return meta;
  }
  return ShelfComponentMeta(
    id: id,
    label: id,
    icon: Symbols.widgets,
    section: 'Controls',
  );
}
