import 'package:flutter/material.dart';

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
  (title: 'Navigation', icon: Icons.explore_rounded),
  (title: 'Controls', icon: Icons.widgets_rounded),
];

/// Full catalog of taskbar components in palette display order.
const List<ShelfComponentMeta> shelfComponentCatalog = <ShelfComponentMeta>[
  ShelfComponentMeta(
    id: 'launcher',
    label: 'Launcher',
    icon: Icons.apps_rounded,
    section: 'Navigation',
  ),
  ShelfComponentMeta(
    id: 'apps',
    label: 'Apps',
    icon: Icons.view_carousel_rounded,
    section: 'Navigation',
    required: true,
  ),
  ShelfComponentMeta(
    id: 'workspaces',
    label: 'Workspaces',
    icon: Icons.workspaces_rounded,
    section: 'Navigation',
  ),
  ShelfComponentMeta(
    id: 'show_desktop',
    label: 'Desktop',
    icon: Icons.desktop_windows_rounded,
    section: 'Navigation',
  ),
  ShelfComponentMeta(
    id: 'clock',
    label: 'Clock',
    icon: Icons.schedule_rounded,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'quick_settings',
    label: 'Quick settings',
    icon: Icons.tune_rounded,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'notifications',
    label: 'Alerts',
    icon: Icons.notifications_rounded,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'media',
    label: 'Now playing',
    icon: Icons.music_note_rounded,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'phone',
    label: 'Phone',
    icon: Icons.phone_android_rounded,
    section: 'Controls',
  ),
  ShelfComponentMeta(
    id: 'divider',
    label: 'Divider',
    icon: Icons.more_vert_rounded,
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
    icon: Icons.widgets_rounded,
    section: 'Controls',
  );
}
