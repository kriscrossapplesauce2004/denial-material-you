/// Pure-Dart bar layout calculations, three-zone centering, label formatting,
/// and stable app-pill ordering — separated from Flutter so every rule is
/// verified in pure-Dart unit tests.
library;

import 'dart:math' as math;

/// Minimum bar height with a mouse; touch profiles scale upward from 44 px.
const double minimumBarThickness = 36.0;

/// Touch-adaptive threshold matching the pointer vs touch density split.
const double touchBarThreshold = 44.0;

double barThicknessFor(double configuredThickness) =>
    configuredThickness < minimumBarThickness
    ? minimumBarThickness
    : configuredThickness;

/// Pure layout metrics derived from the bar's thickness.
final class BarLayoutMetrics {
  const BarLayoutMetrics(this.thickness);

  final double thickness;

  /// Height of every pill in the bar.
  double get pill => thickness - 8;

  /// Icon size inside bar pills.
  double get icon => pill <= 28 ? 18 : 22;

  /// Whether the bar is in touch-first density.
  bool get touch => thickness >= touchBarThreshold;

  /// Gap between bar pills.
  double get gap => 4;

  /// Outer horizontal padding of the bar strip.
  double get horizontalPadding => 8;
}

/// Resolved horizontal positions for the top bar's 3 zones:
/// Left (Apps + Focused App Menu), Center (live App Pills), and
/// Right (Workspaces + Media + Tray + Status + Clock/Hub).
final class BarZoneLayout {
  const BarZoneLayout({
    required this.leftX,
    required this.centerX,
    required this.centerMaxWidth,
    required this.rightX,
  });

  final double leftX;
  final double centerX;
  final double centerMaxWidth;
  final double rightX;
}

/// Places the center zone at exact visual center whenever left and right zones
/// leave room, and gracefully clamps it into the remaining gap on narrow
/// monitors so zones never overlap or overflow.
BarZoneLayout computeBarZoneLayout({
  required double totalWidth,
  required double leftWidth,
  required double centerWidth,
  required double rightWidth,
  double minGap = 8.0,
}) {
  final safeTotal = math.max(0.0, totalWidth);
  final safeLeft = leftWidth.clamp(0.0, safeTotal);
  final safeRight = rightWidth.clamp(0.0, safeTotal);
  final availableCenter = math.max(
    0.0,
    safeTotal - safeLeft - safeRight - 2 * minGap,
  );
  final fittedCenter = math.min(math.max(0.0, centerWidth), availableCenter);
  final minCenterX = safeLeft + minGap;
  final maxCenterX = safeTotal - safeRight - minGap - fittedCenter;
  final idealCenterX = (safeTotal - fittedCenter) / 2;
  final centerX = minCenterX <= maxCenterX
      ? idealCenterX.clamp(minCenterX, maxCenterX)
      : minCenterX;
  final rightX = math.max(0.0, safeTotal - safeRight);

  return BarZoneLayout(
    leftX: 0,
    centerX: centerX,
    centerMaxWidth: availableCenter,
    rightX: rightX,
  );
}

/// Normalizes desktop entry IDs so `.desktop` suffixes and casing match.
String normalizeBarAppId(String id) =>
    id.trim().toLowerCase().replaceFirst(RegExp(r'\.desktop$'), '');

/// Extracts a human-readable fallback name from a reverse-domain app ID
/// (for example `org.gnome.Nautilus.desktop` -> `Nautilus`).
String humanizeAppId(String appId) {
  final cleaned = appId.trim().replaceFirst(
    RegExp(r'\.desktop$', caseSensitive: false),
    '',
  );
  if (cleaned.isEmpty) return '';
  final tail = cleaned.split('.').last.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  if (tail.isEmpty) return '';
  return tail[0].toUpperCase() + tail.substring(1);
}

/// Resolves the concise display name shown in the focused app menu chip.
String formatAppDisplayName({
  String? catalogName,
  required String appId,
  required String windowTitle,
}) {
  final cat = catalogName?.trim() ?? '';
  if (cat.isNotEmpty) return cat;
  final fromId = humanizeAppId(appId);
  if (fromId.isNotEmpty) return fromId;
  return windowTitle.trim();
}

/// The focused pill's label, as in the converge mockup: the app's name.
/// The window title is the pill's tooltip and fills the app menu instead.
String formatFocusedAppPillLabel({
  required String appName,
  required String windowTitle,
  required String fallbackAppId,
}) {
  final name = appName.trim();
  if (name.isNotEmpty) return name;
  final title = windowTitle.trim();
  if (title.isNotEmpty) return title;
  return humanizeAppId(fallbackAppId);
}

/// Computes an even grid of normalized `[0..1]` tiles for "Tile all windows"
/// (`1` full, `2` 50/50 split, `3` 2 top + 1 full-width bottom, `4` 2×2 quad).
List<({double left, double top, double width, double height})>
computeTileGridZones(int count) {
  if (count <= 0) return const [];
  final cols = count <= 1 ? 1 : 2;
  final rows = (count / cols).ceil();
  return [
    for (var i = 0; i < count; i++)
      () {
        final r = i ~/ cols;
        final inRow = (r == rows - 1) ? (count - cols * (rows - 1)) : cols;
        final c = i - r * cols;
        return (
          left: c / inRow,
          top: r / rows,
          width: 1 / inRow,
          height: 1 / rows,
        );
      }(),
  ];
}

/// Session-local pill ordering: first sighting places an app; focus changes
/// never reorder the row, and closed apps are forgotten cleanly.
final class AppPillOrder<W> {
  final _keys = <String>[];
  final _windows = <String, List<int>>{};

  List<(String key, List<W> windows)> update(
    Iterable<W> windows, {
    required int Function(W window) idOf,
    required String Function(W window) appIdOf,
  }) {
    final byId = <int, W>{};
    final keyOf = <int, String>{};
    for (final window in windows) {
      final id = idOf(window);
      byId[id] = window;
      final appId = appIdOf(window).trim();
      keyOf[id] = appId.isEmpty
          ? 'window:$id'
          : 'app:${normalizeBarAppId(appId)}';
    }
    for (final entry in _windows.entries) {
      entry.value.removeWhere((id) => keyOf[id] != entry.key);
    }
    _windows.removeWhere((_, ids) => ids.isEmpty);
    for (final MapEntry(key: id, value: key) in keyOf.entries) {
      final ids = _windows.putIfAbsent(key, () => []);
      if (!ids.contains(id)) ids.add(id);
    }
    _keys.removeWhere((key) => !_windows.containsKey(key));
    for (final key in _windows.keys) {
      if (!_keys.contains(key)) _keys.add(key);
    }
    return [
      for (final key in _keys)
        (key, [for (final id in _windows[key]!) byId[id]!]),
    ];
  }
}

/// Parsed D-Bus menu mnemonic label (handles `_File`, `&File`, and escaped
/// `&&` / `__`).
final class MnemonicLabel {
  const MnemonicLabel({required this.text, this.mnemonicIndex});

  final String text;
  final int? mnemonicIndex;
}

/// Strips D-Bus/GTK/Qt mnemonic markers (`_` or `&`) and returns the display
/// text plus the index of the mnemonic character (if any).
MnemonicLabel parseMnemonicLabel(String raw) {
  final buf = StringBuffer();
  int? index;
  var i = 0;
  while (i < raw.length) {
    final ch = raw[i];
    if ((ch == '_' || ch == '&') && i + 1 < raw.length) {
      final next = raw[i + 1];
      if (next == ch) {
        buf.write(ch);
        i += 2;
        continue;
      }
      index ??= buf.length;
      buf.write(next);
      i += 2;
      continue;
    }
    buf.write(ch);
    i++;
  }
  return MnemonicLabel(text: buf.toString(), mnemonicIndex: index);
}

/// Computes how many top-level global menu triggers fit within [maxWidth],
/// reserving [overflowButtonWidth] when at least one item must spill into `»`.
int computeGlobalMenuVisibleCount({
  required List<double> itemWidths,
  required double maxWidth,
  double gap = 2.0,
  double overflowButtonWidth = 30.0,
}) {
  if (itemWidths.isEmpty || maxWidth <= 0) return 0;
  var total = 0.0;
  for (var i = 0; i < itemWidths.length; i++) {
    total += itemWidths[i] + (i > 0 ? gap : 0);
  }
  if (total <= maxWidth) return itemWidths.length;

  final budget = math.max(0.0, maxWidth - overflowButtonWidth - gap);
  var used = 0.0;
  var count = 0;
  for (var i = 0; i < itemWidths.length; i++) {
    final next = used + itemWidths[i] + (i > 0 ? gap : 0);
    if (next > budget) break;
    used = next;
    count++;
  }
  return count;
}

/// Status-pill direct downward pull-out constants matching §7.1:
/// `pullLength = 300 px`, `flickVelocityThreshold = 2.2 /s`, rubber-band
/// `28 * (1 - 1 / (1 + p / 60))` past full.
abstract final class StatusPullPhysics {
  static const double pullLength = 300.0;
  static const double flickThresholdPerSecond = 2.2;

  /// Normalizes a downward drag distance [deltaY] into `[0.0, 1.0]` progress.
  static double progress(double deltaY) =>
      (deltaY / pullLength).clamp(0.0, 1.0).toDouble();

  /// Computes rubber-band overshoot in logical pixels when pulled past
  /// [pullLength] (`p = max(0, deltaY - pullLength)`).
  static double rubberBandPx(double deltaY) {
    final p = deltaY - pullLength;
    if (p <= 0) return 0.0;
    return 28.0 * (1.0 - 1.0 / (1.0 + p / 60.0));
  }

  /// Decides whether releasing a direct pull at [progress] with normalized
  /// velocity [velocityPerSecond] (`dy / pullLength` per second) commits open.
  static bool shouldCommitOpen({
    required double progress,
    required double velocityPerSecond,
  }) {
    if (velocityPerSecond >= flickThresholdPerSecond) return true;
    if (velocityPerSecond <= -flickThresholdPerSecond) return false;
    return progress >= 0.45;
  }
}
