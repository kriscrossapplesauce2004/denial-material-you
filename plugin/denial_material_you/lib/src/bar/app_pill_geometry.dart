/// Screen-space geometry registry for top-bar `AppPill`s and drag payload
/// shared between `AppPills` and `WorkspaceDots`.
library;

import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import 'bar_math.dart';

/// Key uniquely identifying an app's pill on a specific output.
@immutable
final class AppPillKey {
  const AppPillKey({required this.monitorId, required this.normalizedAppId});

  final int monitorId;
  final String normalizedAppId;

  @override
  bool operator ==(Object other) =>
      other is AppPillKey &&
      other.monitorId == monitorId &&
      other.normalizedAppId == normalizedAppId;

  @override
  int get hashCode => Object.hash(monitorId, normalizedAppId);
}

/// Shell-wide registry exposing each top-bar `AppPill`'s screen-space [Rect]
/// keyed by `(monitorId, normalizedAppId)` for minimize-to-pill and
/// launch-from-origin window choreography.
final class AppPillGeometryRegistry extends ChangeNotifier {
  AppPillGeometryRegistry._();

  static final AppPillGeometryRegistry instance = AppPillGeometryRegistry._();

  final Map<AppPillKey, Rect> _rects = {};

  /// Registers or updates the screen-space bounds of an app pill.
  void register({
    required int monitorId,
    required String appId,
    required Rect rect,
  }) {
    final norm = normalizeBarAppId(appId);
    if (norm.isEmpty) return;
    final key = AppPillKey(monitorId: monitorId, normalizedAppId: norm);
    if (_rects[key] == rect) return;
    _rects[key] = rect;
    notifyListeners();
  }

  /// Removes a pill's bounds when the app closes or unmounts.
  void unregister({required int monitorId, required String appId}) {
    final norm = normalizeBarAppId(appId);
    if (norm.isEmpty) return;
    final key = AppPillKey(monitorId: monitorId, normalizedAppId: norm);
    if (_rects.remove(key) != null) {
      notifyListeners();
    }
  }

  /// Looks up the pill's screen-space [Rect] for `(monitorId, appId)`.
  Rect? rectFor({required int monitorId, required String appId}) {
    final norm = normalizeBarAppId(appId);
    if (norm.isEmpty) return null;
    final exact =
        _rects[AppPillKey(monitorId: monitorId, normalizedAppId: norm)];
    if (exact != null) return exact;
    final tail = norm.split('.').last;
    for (final entry in _rects.entries) {
      if (entry.key.monitorId == monitorId &&
          entry.key.normalizedAppId.split('.').last == tail) {
        return entry.value;
      }
    }
    return null;
  }

  /// Snapshot of all registered pill bounds on [monitorId].
  Map<String, Rect> rectsForMonitor(int monitorId) => {
    for (final entry in _rects.entries)
      if (entry.key.monitorId == monitorId)
        entry.key.normalizedAppId: entry.value,
  };

  /// Clears all entries (for tests).
  void clear() {
    if (_rects.isEmpty) return;
    _rects.clear();
    notifyListeners();
  }
}

/// Shelf drags reorder a pin or move an open window group to a workspace.
/// The launcher's pin ID can differ from the app ID reported by a window.
@immutable
final class AppPillDragData {
  const AppPillDragData({
    required this.monitorId,
    required this.windowIds,
    this.pinId,
    required this.appId,
    required this.label,
  });

  final int monitorId;
  final List<int> windowIds;
  final String? pinId;
  final String appId;
  final String label;
}
