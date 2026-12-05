/// Normalized `[0..1] x [0..1]` snap rectangle free of `dart:ui`.
final class SnapZoneFraction {
  const SnapZoneFraction(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;
}

/// Pure-Dart snap layout preset specification matching Converge's 4 grids.
final class SnapLayoutSpec {
  const SnapLayoutSpec({required this.label, required this.zones});

  final String label;
  final List<SnapZoneFraction> zones;
}

/// The four Converge desktop snap layouts shown when hovering/long-pressing
/// Maximize: 50/50 split, 65/35 main+side, thirds, and 2x2 quad.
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
