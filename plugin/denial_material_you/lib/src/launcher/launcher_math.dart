import 'dart:math' as math;

import 'dart:collection';

/// Pure-Dart application metadata record for testing launcher search, grouping,
/// contextual suggestions, and pin/running-state calculations without `dart:ui`.
final class LauncherEntry {
  const LauncherEntry({
    required this.id,
    required this.name,
    required this.searchableText,
  });

  final String id;
  final String name;
  final String searchableText;
}

/// Kind of contextual suggestion surfaced in the launcher's 2x2 top grid.
enum LauncherSuggestionKind {
  media,
  notification,
  runningWindow,
  recentApp,
  settings,
}

/// Pure-Dart contextual suggestion card derived strictly from live shell state.
final class LauncherSuggestionItem {
  const LauncherSuggestionItem({
    required this.kind,
    required this.title,
    required this.subtitle,
    this.appId,
    this.windowId,
    this.notificationId,
    this.playing = false,
  });

  final LauncherSuggestionKind kind;
  final String title;
  final String subtitle;
  final String? appId;
  final int? windowId;
  final int? notificationId;
  final bool playing;
}

/// Pure-Dart live media snapshot passed into [buildLauncherSuggestions].
final class LauncherMediaSnapshot {
  const LauncherMediaSnapshot({
    required this.title,
    required this.artist,
    required this.playing,
    this.identity = '',
  });

  final String title;
  final String artist;
  final bool playing;
  final String identity;
}

/// Pure-Dart notification summary passed into [buildLauncherSuggestions].
final class LauncherNotificationSnapshot {
  const LauncherNotificationSnapshot({
    required this.id,
    required this.title,
    required this.body,
    required this.appName,
    this.desktopEntry = '',
  });

  final int id;
  final String title;
  final String body;
  final String appName;
  final String desktopEntry;
}

/// Pure-Dart running window summary passed into [buildLauncherSuggestions].
final class LauncherWindowSnapshot {
  const LauncherWindowSnapshot({
    required this.windowId,
    required this.appId,
    required this.title,
  });

  final int windowId;
  final String appId;
  final String title;
}

/// Filters and ranks [items] by whitespace-split tokens in [query].
/// Start-of-name matches rank before substring-in-name, which rank before
/// metadata matches; ties break case-insensitively by name.
List<T> searchLauncherEntries<T>(
  List<T> items,
  String query, {
  required String Function(T item) nameOf,
  required String Function(T item) searchableTextOf,
}) {
  final words = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return items;

  final full = words.join(' ');
  final scored = <(T item, int score, String lowerName)>[];
  for (final item in items) {
    final lowerName = nameOf(item).toLowerCase();
    final hay = '$lowerName ${searchableTextOf(item).toLowerCase()}';
    if (!words.every(hay.contains)) continue;
    final score = lowerName.startsWith(full)
        ? 0
        : (lowerName.contains(full) ? 1 : 2);
    scored.add((item, score, lowerName));
  }
  scored.sort((a, b) {
    final cmp = a.$2.compareTo(b.$2);
    if (cmp != 0) return cmp;
    return a.$3.compareTo(b.$3);
  });
  return <T>[for (final entry in scored) entry.$1];
}

/// Groups [items] alphabetically under `A`–`Z` and `#` buckets, sorting each
/// bucket case-insensitively by name while keeping `#` after letters.
Map<String, List<T>> groupAlphabetically<T>(
  List<T> items, {
  required String Function(T item) nameOf,
}) {
  final groups = SplayTreeMap<String, List<T>>((a, b) {
    if (a == b) return 0;
    if (a == '#') return 1;
    if (b == '#') return -1;
    return a.compareTo(b);
  });
  final sorted = List<T>.of(
    items,
  )..sort((a, b) => nameOf(a).toLowerCase().compareTo(nameOf(b).toLowerCase()));
  final letterPattern = RegExp(r'[A-Z]');
  for (final item in sorted) {
    final trimmed = nameOf(item).trim();
    final first = trimmed.isEmpty ? '#' : trimmed[0].toUpperCase();
    final bucket = letterPattern.hasMatch(first) ? first : '#';
    groups.putIfAbsent(bucket, () => <T>[]).add(item);
  }
  return groups;
}

/// Picks responsive grid columns for compact popup (5-across at 546 px) vs
/// full-screen mode.
/// Target width of a full-screen launcher tile, gaps included.
const double launcherFullScreenTileWidth = 124;

/// Fixed full-screen tile height: icon, gap and a two-line-safe label.
const double launcherFullScreenTileHeight = 112;

int launcherGridColumns(double width, {required bool fullScreen}) {
  if (fullScreen) {
    // Adapts to the display: tiles keep their size and a wider display fits
    // more of them, instead of stretching a fixed count of columns.
    return (width / launcherFullScreenTileWidth).floor().clamp(4, 14);
  }
  if (width >= 420) return 5;
  if (width >= 340) return 4;
  return 3;
}

/// Computes launcher panel (`546 px` popup) and full-screen dimensions clamped
/// safely inside screen bounds.
({double width, double height}) launcherDrawerBounds({
  required double screenWidth,
  required double screenHeight,
  required double barHeight,
  required bool fullScreen,
}) {
  if (fullScreen) {
    // Fills the display under the bar with the mockup's 8 px margin.
    return (
      width: math.max(320.0, screenWidth - 16),
      height: math.max(320.0, screenHeight - barHeight - 16),
    );
  }
  return (
    width: (screenWidth - 28).clamp(320.0, 546.0),
    height: (screenHeight - barHeight - 24).clamp(380.0, 660.0),
  );
}

/// Toggles [appId] in an immutable pinned-app list, appending new pins last.
List<String> togglePinnedAppIds(List<String> current, String appId) {
  final next = List<String>.of(current);
  if (!next.remove(appId)) {
    next.add(appId);
  }
  return List<String>.unmodifiable(next);
}

/// Matches running window `appId` values case-insensitively.
bool isAppRunning(Set<String> runningIds, String appId) =>
    runningIds.contains(appId) || runningIds.contains(appId.toLowerCase());

/// Selects apps for the Pinned 5x2 shelf: user-pinned apps appear first, and
/// any remaining slots up to [maxCount] fill cleanly from [all] so the shelf
/// never opens as an empty void.
List<T> selectPinnedShelfApps<T>({
  required List<T> pinned,
  required List<T> all,
  required String Function(T item) idOf,
  int maxCount = 10,
}) {
  final out = <T>[];
  final seen = <String>{};
  for (final app in pinned) {
    final id = idOf(app);
    if (seen.add(id)) {
      out.add(app);
      if (out.length >= maxCount) return out;
    }
  }
  for (final app in all) {
    final id = idOf(app);
    if (seen.add(id)) {
      out.add(app);
      if (out.length >= maxCount) return out;
    }
  }
  return out;
}

/// Selects up to [maxCount] apps for the Recent 2x2 horizontal cards.
/// Uses real [recent] history first; when empty, surfaces overflow apps from
/// [all] that are not already in the top pinned shelf.
List<T> selectRecentSectionApps<T>({
  required List<T> recent,
  required List<T> all,
  required Set<String> pinnedShelfIds,
  required String Function(T item) idOf,
  int maxCount = 4,
}) {
  if (recent.isNotEmpty) {
    final out = <T>[];
    final seen = <String>{};
    for (final app in recent) {
      if (seen.add(idOf(app))) {
        out.add(app);
        if (out.length >= maxCount) break;
      }
    }
    return out;
  }
  final fallback = <T>[];
  for (final app in all) {
    if (!pinnedShelfIds.contains(idOf(app))) {
      fallback.add(app);
      if (fallback.length >= maxCount) break;
    }
  }
  return fallback;
}

/// Builds up to [maxItems] live contextual suggestion cards for the 2x2 strip
/// directly below the SearchBar. Strictly driven by real runtime context (active
/// media, recent notifications, open windows, recently launched apps, and
/// Settings) — never synthetic events or names.
List<LauncherSuggestionItem> buildLauncherSuggestions({
  LauncherMediaSnapshot? media,
  List<LauncherNotificationSnapshot> notifications =
      const <LauncherNotificationSnapshot>[],
  List<LauncherWindowSnapshot> runningWindows =
      const <LauncherWindowSnapshot>[],
  List<LauncherEntry> recentApps = const <LauncherEntry>[],
  LauncherEntry? settingsApp,
  int maxItems = 4,
}) {
  final items = <LauncherSuggestionItem>[];
  final seenAppIds = <String>{};

  if (media != null) {
    final track = media.title.trim().isNotEmpty
        ? media.title.trim()
        : media.identity.trim();
    if (track.isNotEmpty) {
      final sub = media.artist.trim().isNotEmpty
          ? media.artist.trim()
          : (media.identity.trim().isNotEmpty
                ? media.identity.trim()
                : 'Media');
      items.add(
        LauncherSuggestionItem(
          kind: LauncherSuggestionKind.media,
          title: media.playing ? 'Playing $track' : 'Resume $track',
          subtitle: sub,
          playing: media.playing,
        ),
      );
    }
  }

  for (final n in notifications) {
    if (items.length >= maxItems) break;
    final heading = n.title.trim().isNotEmpty
        ? n.title.trim()
        : n.appName.trim();
    if (heading.isEmpty) continue;
    final sub = n.body.trim().isNotEmpty ? n.body.trim() : n.appName.trim();
    items.add(
      LauncherSuggestionItem(
        kind: LauncherSuggestionKind.notification,
        title: heading,
        subtitle: sub.isEmpty ? 'Notification' : sub,
        appId: n.desktopEntry.isEmpty ? null : n.desktopEntry,
        notificationId: n.id,
      ),
    );
    if (n.desktopEntry.isNotEmpty) {
      seenAppIds.add(n.desktopEntry.toLowerCase());
    }
    break;
  }

  for (final w in runningWindows) {
    if (items.length >= maxItems) break;
    final key = w.appId.toLowerCase();
    if (key.isNotEmpty && !seenAppIds.add(key)) continue;
    final title = w.title.trim().isNotEmpty ? w.title.trim() : w.appId.trim();
    if (title.isEmpty) continue;
    items.add(
      LauncherSuggestionItem(
        kind: LauncherSuggestionKind.runningWindow,
        title: title,
        subtitle: 'Running · Switch',
        appId: w.appId.isEmpty ? null : w.appId,
        windowId: w.windowId,
      ),
    );
  }

  for (final app in recentApps) {
    if (items.length >= maxItems) break;
    if (!seenAppIds.add(app.id.toLowerCase())) continue;
    items.add(
      LauncherSuggestionItem(
        kind: LauncherSuggestionKind.recentApp,
        title: app.name,
        subtitle: 'Recently opened',
        appId: app.id,
      ),
    );
  }

  if (items.length < maxItems && settingsApp != null) {
    if (seenAppIds.add(settingsApp.id.toLowerCase())) {
      items.add(
        LauncherSuggestionItem(
          kind: LauncherSuggestionKind.settings,
          title: 'Appearance',
          subtitle: settingsApp.name,
          appId: settingsApp.id,
        ),
      );
    }
  }

  return List<LauncherSuggestionItem>.unmodifiable(items);
}

/// Deterministic index `0..4` mapping an app ID to an expressive M3E shape.
int launcherShapeIndexForId(String id) {
  var hash = 2166136261;
  for (var i = 0; i < id.length; i++) {
    hash ^= id.codeUnitAt(i);
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return hash % 5;
}

/// Moves a 2D keyboard selection index cleanly inside a grid of [count] items
/// laid out across [columns] columns.
int moveGridSelection({
  required int current,
  required int count,
  required int columns,
  required int dx,
  required int dy,
}) {
  if (count <= 0) return 0;
  final cols = columns < 1 ? 1 : columns;
  final next = current + dx + dy * cols;
  return next.clamp(0, count - 1);
}

const List<String> _weekdays = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _shortMonths = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Formats a clean plain-word date for the launcher footer (e.g.
/// `Saturday, 21 Nov`).
String formatLauncherFooterDate(DateTime date) {
  final wd = _weekdays[(date.weekday - 1).clamp(0, 6)];
  final mo = _shortMonths[(date.month - 1).clamp(0, 11)];
  return '$wd, ${date.day} $mo';
}

/// Formats `HH:mm` for the launcher footer subtitle.
String formatLauncherClock(DateTime date) {
  final hh = date.hour.toString().padLeft(2, '0');
  final mm = date.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}
