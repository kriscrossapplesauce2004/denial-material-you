/// Pure-Dart 3-zone taskbar component model (`left`, `center`, `right`):
/// validation, cross-zone drag-and-drop, insertion, removal, and presets.
library;

/// Canonical component identifiers allowed in any taskbar zone.
const List<String> allShelfComponentIds = <String>[
  'launcher',
  'phone',
  'workspaces',
  'apps',
  'clock',
  'quick_settings',
  'notifications',
  'media',
  'show_desktop',
  'divider',
];

/// Component types that may appear more than once across the bar.
const Set<String> repeatableShelfComponents = <String>{'divider'};

/// The three physical horizontal regions of the edge-to-edge taskbar.
enum ShelfZone { left, center, right }

/// Immutable snapshot of the components placed in the left, centre, and right
/// zones of the taskbar.
final class ShelfZones {
  const ShelfZones({
    this.left = const <String>[],
    this.center = defaultShelfCenterItems,
    this.right = const <String>[],
  });

  static const List<String> defaultShelfCenterItems = <String>[
    'launcher',
    'phone',
    'workspaces',
    'apps',
  ];

  static const ShelfZones defaults = ShelfZones();

  final List<String> left;
  final List<String> center;
  final List<String> right;

  List<String> itemsIn(ShelfZone zone) => switch (zone) {
    ShelfZone.left => left,
    ShelfZone.center => center,
    ShelfZone.right => right,
  };

  bool contains(String id) =>
      left.contains(id) || center.contains(id) || right.contains(id);

  /// Finds the first `(zone, index)` holding [id], or null if absent.
  (ShelfZone zone, int index)? find(String id) {
    final l = left.indexOf(id);
    if (l >= 0) return (ShelfZone.left, l);
    final c = center.indexOf(id);
    if (c >= 0) return (ShelfZone.center, c);
    final r = right.indexOf(id);
    if (r >= 0) return (ShelfZone.right, r);
    return null;
  }

  ShelfZones withZone(ShelfZone zone, List<String> items) => switch (zone) {
    ShelfZone.left => ShelfZones(
      left: List.unmodifiable(items),
      center: center,
      right: right,
    ),
    ShelfZone.center => ShelfZones(
      left: left,
      center: List.unmodifiable(items),
      right: right,
    ),
    ShelfZone.right => ShelfZones(
      left: left,
      center: center,
      right: List.unmodifiable(items),
    ),
  };

  @override
  bool operator ==(Object other) =>
      other is ShelfZones &&
      _eq(other.left, left) &&
      _eq(other.center, center) &&
      _eq(other.right, right);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(left),
    Object.hashAll(center),
    Object.hashAll(right),
  );
}

bool _eq(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Ready-made 3-zone bar layouts.
const Map<String, ShelfZones> shelfZonePresets = <String, ShelfZones>{
  'centred': ShelfZones(
    left: <String>[],
    center: <String>['launcher', 'phone', 'workspaces', 'apps'],
    right: <String>[],
  ),
  'split': ShelfZones(
    left: <String>['launcher'],
    center: <String>['apps'],
    right: <String>['workspaces', 'clock'],
  ),
  'desktop': ShelfZones(
    left: <String>['launcher', 'apps'],
    center: <String>[],
    right: <String>[
      'media',
      'workspaces',
      'quick_settings',
      'notifications',
      'clock',
      'show_desktop',
    ],
  ),
  'minimal': ShelfZones(
    left: <String>[],
    center: <String>['launcher', 'apps'],
    right: <String>[],
  ),
};

/// Drops unknown IDs, deduplicates singletons across all three zones, and
/// ensures `apps` is always present (falling back to `center`).
ShelfZones sanitizeShelfZones({
  required Iterable<String> left,
  required Iterable<String> center,
  required Iterable<String> right,
}) {
  final allowed = allShelfComponentIds.toSet();
  final seenSingletons = <String>{};

  List<String> clean(Iterable<String> raw) {
    final out = <String>[];
    for (final item in raw) {
      final id = item.trim().toLowerCase();
      if (!allowed.contains(id)) continue;
      if (!repeatableShelfComponents.contains(id)) {
        if (!seenSingletons.add(id)) continue;
      }
      out.add(id);
    }
    return out;
  }

  final cleanLeft = clean(left);
  final cleanCenter = clean(center);
  final cleanRight = clean(right);

  if (!seenSingletons.contains('apps')) {
    cleanCenter.add('apps');
  }

  return ShelfZones(
    left: List.unmodifiable(cleanLeft),
    center: List.unmodifiable(cleanCenter),
    right: List.unmodifiable(cleanRight),
  );
}

/// Moves an existing component from `(fromZone, fromIndex)` to
/// `(toZone, toIndex)`.
ShelfZones moveShelfComponent(
  ShelfZones zones, {
  required ShelfZone fromZone,
  required int fromIndex,
  required ShelfZone toZone,
  required int toIndex,
}) {
  final src = zones.itemsIn(fromZone).toList();
  if (fromIndex < 0 || fromIndex >= src.length) return zones;

  if (fromZone == toZone) {
    final clamped = toIndex.clamp(0, src.length - 1);
    if (clamped == fromIndex) return zones;
    final moved = src.removeAt(fromIndex);
    src.insert(clamped, moved);
    return zones.withZone(fromZone, src);
  }

  final moved = src.removeAt(fromIndex);
  final dst = zones.itemsIn(toZone).toList();
  final clamped = toIndex.clamp(0, dst.length);
  dst.insert(clamped, moved);
  return zones.withZone(fromZone, src).withZone(toZone, dst);
}

/// Inserts [componentId] into [toZone] at [toIndex]. If [componentId] is a
/// singleton already placed elsewhere on the bar, moves it to `(toZone, toIndex)`.
ShelfZones insertShelfComponentInZone(
  ShelfZones zones, {
  required String componentId,
  required ShelfZone toZone,
  required int toIndex,
}) {
  final id = componentId.trim().toLowerCase();
  if (!allShelfComponentIds.contains(id)) return zones;

  if (!repeatableShelfComponents.contains(id)) {
    final existing = zones.find(id);
    if (existing != null) {
      final (fromZone, fromIndex) = existing;
      final adjustedTarget = fromZone == toZone && fromIndex < toIndex
          ? toIndex - 1
          : toIndex;
      return moveShelfComponent(
        zones,
        fromZone: fromZone,
        fromIndex: fromIndex,
        toZone: toZone,
        toIndex: adjustedTarget,
      );
    }
  }

  final dst = zones.itemsIn(toZone).toList();
  dst.insert(toIndex.clamp(0, dst.length), id);
  return zones.withZone(toZone, dst);
}

/// Removes the component at `(zone, index)`. Protects `apps` so open windows
/// always stay reachable.
ShelfZones removeShelfComponentInZone(
  ShelfZones zones, {
  required ShelfZone zone,
  required int index,
}) {
  final list = zones.itemsIn(zone).toList();
  if (index < 0 || index >= list.length) return zones;
  if (list[index] == 'apps') return zones;
  list.removeAt(index);
  return zones.withZone(zone, list);
}

/// Picks a natural destination zone when tapping `+` on an available component.
ShelfZone defaultZoneForComponent(String componentId) => switch (componentId) {
  'clock' ||
  'quick_settings' ||
  'notifications' ||
  'media' ||
  'show_desktop' => ShelfZone.right,
  _ => ShelfZone.center,
};

/// Migrates legacy flat flags + alignment into the 3-zone layout when a saved
/// config does not yet specify `shelf_left`, `shelf_center`, or `shelf_right`.
ShelfZones deriveShelfZonesFromLegacy({
  required String alignment,
  required bool showLauncher,
  required bool showPhone,
  required bool showWorkspaces,
  required bool showClock,
  required bool showDesktop,
}) {
  final main = <String>[
    if (showLauncher) 'launcher',
    if (showPhone) 'phone',
    if (showWorkspaces) 'workspaces',
    'apps',
  ];
  final trailing = <String>[
    if (showClock) 'clock',
    if (showDesktop) 'show_desktop',
  ];

  return switch (alignment) {
    'start' => sanitizeShelfZones(
      left: main,
      center: const [],
      right: trailing,
    ),
    'end' => sanitizeShelfZones(
      left: const [],
      center: const [],
      right: [...main, ...trailing],
    ),
    _ => sanitizeShelfZones(
      left: const [],
      center: main,
      right: trailing,
    ),
  };
}
