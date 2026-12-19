/// Pure-Dart edge/corner hit-zone math for interactive drag-to-edge Liquid
/// Glass snap preview ghosts (`SnapPreviewOverlay`).
library;

import 'snap_layout_math.dart';

/// Snap edge or corner zone triggered while dragging a window near monitor
/// edges.
enum DragSnapZoneKind {
  leftHalf,
  rightHalf,
  maximize,
  topLeftQuad,
  topRightQuad,
  bottomLeftQuad,
  bottomRightQuad,
  topCenterSnapBar,
}

/// Detected drag-snap target with normalized `[0..1]` rectangle (null when
/// [kind] is [DragSnapZoneKind.topCenterSnapBar] and the user hasn't hovered a
/// specific SnapBar slot yet).
final class DragSnapTarget {
  const DragSnapTarget({
    required this.kind,
    required this.label,
    this.normalizedZone,
  });

  final DragSnapZoneKind kind;
  final String label;
  final SnapZoneFraction? normalizedZone;

  @override
  bool operator ==(Object other) =>
      other is DragSnapTarget &&
      other.kind == kind &&
      other.label == label &&
      other.normalizedZone?.left == normalizedZone?.left &&
      other.normalizedZone?.top == normalizedZone?.top &&
      other.normalizedZone?.width == normalizedZone?.width &&
      other.normalizedZone?.height == normalizedZone?.height;

  @override
  int get hashCode => Object.hash(
    kind,
    label,
    normalizedZone?.left,
    normalizedZone?.top,
    normalizedZone?.width,
    normalizedZone?.height,
  );
}

/// Evaluates whether a dragged cursor at `(cursorX, cursorY)` inside a monitor
/// of size `(screenWidth, screenHeight)` with top bar height [barHeight] hits
/// a snap zone:
/// - `left <= 12` & top/bottom corner band -> 25% Quadrant
/// - `right >= W - 12` & top/bottom corner band -> 25% Quadrant
/// - `left <= 12` -> Left 50%
/// - `right >= W - 12` -> Right 50%
/// - `top <= barHeight + 8` inside middle 36% -> Top-center 4-layout SnapBar
/// - `top <= barHeight + 8` elsewhere -> Maximize
DragSnapTarget? detectDragSnapZone({
  required double cursorX,
  required double cursorY,
  required double screenWidth,
  required double screenHeight,
  required double barHeight,
  double edgeThreshold = 16.0,
  double topExtraThreshold = 12.0,
  double cornerBand = 96.0,
  bool enableTopCenterSnapBar = true,
}) {
  if (screenWidth <= 0 || screenHeight <= 0) return null;

  final nearLeft = cursorX <= edgeThreshold;
  final nearRight = cursorX >= screenWidth - edgeThreshold;
  final nearTop = cursorY <= barHeight + topExtraThreshold;
  final nearTopCorner = cursorY <= barHeight + cornerBand;
  final nearBottomCorner = cursorY >= screenHeight - cornerBand;

  // 1. Corners -> 25% Quadrants
  if (nearLeft && nearTopCorner) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.topLeftQuad,
      label: 'Top-left quarter',
      normalizedZone: SnapZoneFraction(0, 0, 0.5, 0.5),
    );
  }
  if (nearRight && nearTopCorner) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.topRightQuad,
      label: 'Top-right quarter',
      normalizedZone: SnapZoneFraction(0.5, 0, 0.5, 0.5),
    );
  }
  if (nearLeft && nearBottomCorner) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.bottomLeftQuad,
      label: 'Bottom-left quarter',
      normalizedZone: SnapZoneFraction(0, 0.5, 0.5, 0.5),
    );
  }
  if (nearRight && nearBottomCorner) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.bottomRightQuad,
      label: 'Bottom-right quarter',
      normalizedZone: SnapZoneFraction(0.5, 0.5, 0.5, 0.5),
    );
  }

  // 2. Left / Right edges -> 50% Halves
  if (nearLeft) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.leftHalf,
      label: 'Left half',
      normalizedZone: SnapZoneFraction(0, 0, 0.5, 1),
    );
  }
  if (nearRight) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.rightHalf,
      label: 'Right half',
      normalizedZone: SnapZoneFraction(0.5, 0, 0.5, 1),
    );
  }

  // 3. Top edge -> Top-center 4-layout SnapBar (optional) OR Maximize
  if (nearTop) {
    if (enableTopCenterSnapBar) {
      final centerMin = screenWidth * 0.32;
      final centerMax = screenWidth * 0.68;
      if (cursorX >= centerMin && cursorX <= centerMax) {
        return const DragSnapTarget(
          kind: DragSnapZoneKind.topCenterSnapBar,
          label: 'Snap layouts',
        );
      }
    }
    return const DragSnapTarget(
      kind: DragSnapZoneKind.maximize,
      label: 'Maximise',
      normalizedZone: SnapZoneFraction(0, 0, 1, 1),
    );
  }

  return null;
}

/// Fallback edge-push snap detector for windows dragged without an exact
/// caption pointer grab (e.g. CSD apps like Chrome or `Super+Drag`).
DragSnapTarget? detectWindowEdgeSnapZone({
  required double windowLeft,
  required double windowTop,
  required double windowWidth,
  required double windowHeight,
  required double screenWidth,
  required double screenHeight,
  required double barHeight,
  double edgePush = 36.0,
  double topBand = 8.0,
  double cornerBand = 120.0,
}) {
  if (screenWidth <= 0 || screenHeight <= 0) return null;
  final windowRight = windowLeft + windowWidth;
  final windowBottom = windowTop + windowHeight;

  final pushedLeft = windowLeft <= -edgePush;
  final pushedRight = windowRight >= screenWidth + edgePush;
  final nearTop = windowTop <= barHeight + topBand;
  final nearTopCorner = windowTop <= barHeight + cornerBand;
  final nearBottomCorner = windowBottom >= screenHeight - cornerBand * 0.5;

  if (pushedLeft && !pushedRight) {
    if (nearTopCorner && !nearBottomCorner) {
      return const DragSnapTarget(
        kind: DragSnapZoneKind.topLeftQuad,
        label: 'Top-left quarter',
        normalizedZone: SnapZoneFraction(0, 0, 0.5, 0.5),
      );
    }
    if (nearBottomCorner && !nearTopCorner) {
      return const DragSnapTarget(
        kind: DragSnapZoneKind.bottomLeftQuad,
        label: 'Bottom-left quarter',
        normalizedZone: SnapZoneFraction(0, 0.5, 0.5, 0.5),
      );
    }
    return const DragSnapTarget(
      kind: DragSnapZoneKind.leftHalf,
      label: 'Left half',
      normalizedZone: SnapZoneFraction(0, 0, 0.5, 1),
    );
  }

  if (pushedRight && !pushedLeft) {
    if (nearTopCorner && !nearBottomCorner) {
      return const DragSnapTarget(
        kind: DragSnapZoneKind.topRightQuad,
        label: 'Top-right quarter',
        normalizedZone: SnapZoneFraction(0.5, 0, 0.5, 0.5),
      );
    }
    if (nearBottomCorner && !nearTopCorner) {
      return const DragSnapTarget(
        kind: DragSnapZoneKind.bottomRightQuad,
        label: 'Bottom-right quarter',
        normalizedZone: SnapZoneFraction(0.5, 0.5, 0.5, 0.5),
      );
    }
    return const DragSnapTarget(
      kind: DragSnapZoneKind.rightHalf,
      label: 'Right half',
      normalizedZone: SnapZoneFraction(0.5, 0, 0.5, 1),
    );
  }

  if (nearTop && windowWidth < screenWidth * 0.96) {
    return const DragSnapTarget(
      kind: DragSnapZoneKind.maximize,
      label: 'Maximise',
      normalizedZone: SnapZoneFraction(0, 0, 1, 1),
    );
  }

  return null;
}

/// Converts a normalized [SnapZoneFraction] into a padded screen-space preview
/// rectangle between [barHeight] (top) and [bottomInset] (bottom dock/shelf).
({double left, double top, double width, double height})
computeSnapGhostPixelRect({
  required SnapZoneFraction zone,
  required double screenWidth,
  required double screenHeight,
  required double barHeight,
  double bottomInset = 0.0,
  double inset = 8.0,
}) {
  final workH = (screenHeight - barHeight - bottomInset).clamp(
    1.0,
    double.infinity,
  );
  final left = zone.left * screenWidth + inset;
  final top = barHeight + zone.top * workH + inset;
  final width = (zone.width * screenWidth - inset * 2).clamp(
    44.0,
    double.infinity,
  );
  final height = (zone.height * workH - inset * 2).clamp(44.0, double.infinity);
  return (left: left, top: top, width: width, height: height);
}
