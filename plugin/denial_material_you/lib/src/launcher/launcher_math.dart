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

/// Toggles [appId] in an immutable pinned-app list, appending new pins last.
List<String> togglePinnedAppIds(List<String> current, String appId) {
  final next = List<String>.of(current);
  if (!next.remove(appId)) {
    next.add(appId);
  }
  return List<String>.unmodifiable(next);
}

/// The apps to offer first: those with the best [scoreOf], then the [recent]
/// ones. A whole row of [count] or nothing, and nothing when all apps fit in
/// two rows anyway.
List<String> suggestedApps(
  List<String> apps, {
  required double Function(String id) scoreOf,
  required List<String> recent,
  required int count,
}) {
  if (apps.length <= count * 2) return const [];
  final known = apps.toSet();
  final used = [
    for (final id in apps)
      if (scoreOf(id) case final score when score > 0.05) (id, score),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  final picked = {
    for (final (id, _) in used) id,
    for (final id in recent)
      if (known.contains(id)) id,
  }.take(count).toList();
  return picked.length < count ? const [] : picked;
}

/// Matches running window `appId` values case-insensitively.
bool isAppRunning(Set<String> runningIds, String appId) =>
    runningIds.contains(appId) || runningIds.contains(appId.toLowerCase());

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

/// The Googlebook launcher opened from G, measured from an October screenshot
/// at 2.5 logical pixels per picture pixel (its shelf is 52 tall).
abstract final class LauncherSheetMetrics {
  static const double width = 600;
  static const double height = 616;
  static const double radius = 28;

  /// Beside and above the search pill.
  static const double padding = 26;
  static const double paddingTop = 38;
  static const double searchHeight = 48;
  static const double searchGap = 11;

  /// Beside the app grid, which runs to the sheet's bottom edge.
  static const double gridPadding = 15;
  static const int columns = 6;
  static const double iconSize = 40;
  static const double rowHeight = 97;
  static const double labelSize = 12.5;

  /// The scroll thumb on the sheet's right edge.
  static const double thumbWidth = 7;
  static const double thumbMinLength = 45;

  static const double aboveShelf = 6;

  /// The sheet stays this far from the sides of the screen.
  static const double sideMargin = 12;

  /// How far the desktop darkens behind the open sheet.
  static const double dim = 0.26;
}
