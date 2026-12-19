/// Normalized `[0..1] x [0..1]` snap rectangle free of `dart:ui`.
final class SnapZoneFraction {
  const SnapZoneFraction(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  @override
  bool operator ==(Object other) =>
      other is SnapZoneFraction &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);
}

/// Pure-Dart snap layout preset specification.
final class SnapLayoutSpec {
  const SnapLayoutSpec({required this.label, required this.zones});

  final String label;
  final List<SnapZoneFraction> zones;
}

/// The four base desktop snap layouts: 50/50 split, 65/35 main+side, thirds,
/// and 2x2 quad.
const List<SnapLayoutSpec> snapLayoutSpecs = <SnapLayoutSpec>[
  SnapLayoutSpec(
    label: 'Half split',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.5, 1),
      SnapZoneFraction(0.5, 0, 0.5, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Main + side',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.65, 1),
      SnapZoneFraction(0.65, 0, 0.35, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Thirds',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 1 / 3, 1),
      SnapZoneFraction(1 / 3, 0, 1 / 3, 1),
      SnapZoneFraction(2 / 3, 0, 1 / 3, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Quad grid',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.5, 0.5),
      SnapZoneFraction(0.5, 0, 0.5, 0.5),
      SnapZoneFraction(0, 0.5, 0.5, 0.5),
      SnapZoneFraction(0.5, 0.5, 0.5, 0.5),
    ],
  ),
];

/// Extended 6-layout grid (3 × 2) for the overhauled snap picker: Half split,
/// Main + side, Side + main, Thirds, Left + stacked right, and Quad grid.
const List<SnapLayoutSpec> extendedSnapLayoutSpecs = <SnapLayoutSpec>[
  SnapLayoutSpec(
    label: 'Half split',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.5, 1),
      SnapZoneFraction(0.5, 0, 0.5, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Main + side',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.65, 1),
      SnapZoneFraction(0.65, 0, 0.35, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Side + main',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.35, 1),
      SnapZoneFraction(0.35, 0, 0.65, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Thirds',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 1 / 3, 1),
      SnapZoneFraction(1 / 3, 0, 1 / 3, 1),
      SnapZoneFraction(2 / 3, 0, 1 / 3, 1),
    ],
  ),
  SnapLayoutSpec(
    label: 'Left + stack',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.5, 1),
      SnapZoneFraction(0.5, 0, 0.5, 0.5),
      SnapZoneFraction(0.5, 0.5, 0.5, 0.5),
    ],
  ),
  SnapLayoutSpec(
    label: 'Quad grid',
    zones: <SnapZoneFraction>[
      SnapZoneFraction(0, 0, 0.5, 0.5),
      SnapZoneFraction(0.5, 0, 0.5, 0.5),
      SnapZoneFraction(0, 0.5, 0.5, 0.5),
      SnapZoneFraction(0.5, 0.5, 0.5, 0.5),
    ],
  ),
];

/// Centered floating work-area share (`76% × 84%`).
const SnapZoneFraction centeredWindowFraction = SnapZoneFraction(
  0.12,
  0.08,
  0.76,
  0.84,
);

/// Human-readable description shown in the snap picker header when hovering a
/// zone (e.g. `"Left half · 50%"`, `"Top-right quarter · 25%"`).
String describeSnapZone(SnapZoneFraction zone) {
  final pct = (zone.width * zone.height * 100).round();
  final fullHeight = zone.height >= 0.99;
  final fullWidth = zone.width >= 0.99;
  if (fullWidth && fullHeight) return 'Full screen · 100%';
  if (fullHeight) {
    final wPct = (zone.width * 100).round();
    if (zone.left <= 0.01) {
      return wPct == 50 ? 'Left half · 50%' : 'Left column · $wPct%';
    }
    if (zone.left + zone.width >= 0.99) {
      return wPct == 50 ? 'Right half · 50%' : 'Right column · $wPct%';
    }
    return 'Center column · $wPct%';
  }
  final vPos = zone.top <= 0.01 ? 'Top' : 'Bottom';
  if (fullWidth) return '$vPos half · 50%';
  final hPos = zone.left <= 0.01
      ? 'left'
      : zone.left + zone.width >= 0.99
      ? 'right'
      : 'center';
  return '$vPos-$hPos · $pct%';
}

/// Strips redundant app-name suffixes/prefixes from [windowTitle] so the
/// centered caption subtitle stays crisp when the leading Googlebook app pill
/// already displays [appName]. Returns `''` when the title adds nothing new.
String formatCaptionDocumentTitle({
  required String appName,
  required String windowTitle,
}) {
  final app = appName.trim();
  final raw = windowTitle.trim();
  if (raw.isEmpty) return '';
  if (app.isEmpty) return raw;
  if (raw.toLowerCase() == app.toLowerCase()) return '';

  const separators = <String>[' — ', ' – ', ' - ', ' · ', ' | '];
  final lowerApp = app.toLowerCase();
  for (final sep in separators) {
    final lowerRaw = raw.toLowerCase();
    final suffix = '$sep$lowerApp';
    if (lowerRaw.endsWith(suffix)) {
      final stripped = raw.substring(0, raw.length - suffix.length).trim();
      return stripped.toLowerCase() == lowerApp ? '' : stripped;
    }
    final prefix = '$lowerApp$sep';
    if (lowerRaw.startsWith(prefix)) {
      final stripped = raw.substring(prefix.length).trim();
      return stripped.toLowerCase() == lowerApp ? '' : stripped;
    }
  }
  return raw;
}

/// Computes clamped screen-space bounds for the snap layout popup anchored to
/// the maximize button, flipping above when space below is insufficient.
({double left, double top, double width, double height, bool placedBelow})
computeSnapPopupBounds({
  required double anchorTop,
  required double anchorBottom,
  required double anchorRight,
  required double screenWidth,
  required double screenHeight,
  int presetCount = 4,
  double cardWidth = 72,
  double cardHeight = 48,
  double cardGap = 8,
  double headerHeight = 24,
  double outerPad = 10,
  double margin = 8,
}) {
  final width =
      presetCount * cardWidth + (presetCount - 1) * cardGap + outerPad * 2;
  final height = cardHeight + headerHeight + outerPad * 2;

  final maxLeft = (screenWidth - width - margin).clamp(margin, double.infinity);
  final left = (anchorRight - width + 24).clamp(margin, maxLeft);

  final belowTop = anchorBottom + 6;
  final placedBelow =
      belowTop + height + margin <= screenHeight || screenHeight <= 0;
  final maxTop = (screenHeight - height - margin).clamp(
    margin,
    double.infinity,
  );
  final top = placedBelow
      ? belowTop.clamp(margin, maxTop)
      : (anchorTop - height - 6).clamp(margin, maxTop);

  return (
    left: left,
    top: top,
    width: width,
    height: height,
    placedBelow: placedBelow,
  );
}

/// Computes clamped screen-space bounds for a multi-row snap grid popup
/// (e.g. 3 × 2 presets plus a quick-action footer strip).
({double left, double top, double width, double height, bool placedBelow})
computeSnapGridPopupBounds({
  required double anchorTop,
  required double anchorBottom,
  required double anchorRight,
  required double screenWidth,
  required double screenHeight,
  int columns = 3,
  int rows = 2,
  double cardWidth = 86,
  double cardHeight = 54,
  double cardGap = 8,
  double headerHeight = 28,
  double footerHeight = 44,
  double outerPad = 14,
  double margin = 8,
}) {
  final width = columns * cardWidth + (columns - 1) * cardGap + outerPad * 2;
  final gridHeight = rows * cardHeight + (rows - 1) * cardGap;
  final height = headerHeight + gridHeight + footerHeight + outerPad * 2;

  final maxLeft = (screenWidth - width - margin).clamp(margin, double.infinity);
  final left = (anchorRight - width + 28).clamp(margin, maxLeft);

  final belowTop = anchorBottom + 6;
  final placedBelow =
      belowTop + height + margin <= screenHeight || screenHeight <= 0;
  final maxTop = (screenHeight - height - margin).clamp(
    margin,
    double.infinity,
  );
  final top = placedBelow
      ? belowTop.clamp(margin, maxTop)
      : (anchorTop - height - 6).clamp(margin, maxTop);

  return (
    left: left,
    top: top,
    width: width,
    height: height,
    placedBelow: placedBelow,
  );
}

/// Configurable action when middle-clicking a window title bar.
enum CaptionMiddleClickAction { none, lower, minimize, close }

/// Configurable action when scrolling the mouse wheel over a window title bar.
enum CaptionScrollAction { none, shade, switchTab }

/// Canonical server-side caption height: `36 px` with mouse/trackpad, `44 px`
/// on touch-first profiles.
double captionHeightFor({required bool touchFirst}) => touchFirst ? 44.0 : 36.0;

/// Layout metrics for [MaterialYouWindowCaption] across pointer vs touch mode.
({
  double height,
  double horizontalPadding,
  double controlExtent,
  double iconSize,
  double cornerRadius,
})
computeCaptionMetrics({required bool touchFirst, required bool maximized}) => (
  height: captionHeightFor(touchFirst: touchFirst),
  horizontalPadding: touchFirst ? 8.0 : 6.0,
  controlExtent: touchFirst ? 40.0 : 32.0,
  iconSize: 18.0,
  cornerRadius: maximized ? 0.0 : 14.0,
);
