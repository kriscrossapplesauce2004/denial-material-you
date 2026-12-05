/// Pure-Dart geometry, layout, and spring-physics math for Phase 8 Phone Mode
/// and Live External-Display Convergence.
///
/// Kept 100% free of `dart:ui` and `package:flutter` imports so every layout
/// invariant, two-step shade geometry check, Recents deck calculation, AOD
/// font-weight interpolation, and trackpad acceleration curve can be verified
/// directly via `dart run test/mobile_*_test.dart`.
library;

import 'dart:math' as math;

import '../widgets/liquid_physics.dart';

/// Immutable pure-Dart axis-aligned rectangle used by mobile layout solvers.
final class MobileRect {
  const MobileRect(this.left, this.top, this.width, this.height);

  const MobileRect.fromLTRB(
    double left,
    double top,
    double right,
    double bottom,
  ) : this(left, top, right - left, bottom - top);

  static const zero = MobileRect(0, 0, 0, 0);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get centerX => left + width * 0.5;
  double get centerY => top + height * 0.5;
  bool get isValid => width > 0 && height > 0;

  /// True when the interiors of [this] and [other] intersect by more than
  /// [epsilon] logical pixels on both axes.
  bool overlaps(MobileRect other, {double epsilon = 0.01}) {
    if (!isValid || !other.isValid) return false;
    return left < other.right - epsilon &&
        right > other.left + epsilon &&
        top < other.bottom - epsilon &&
        bottom > other.top + epsilon;
  }

  /// True when [other] lies completely inside [this] within [epsilon].
  bool containsRect(MobileRect other, {double epsilon = 0.01}) {
    if (!isValid || !other.isValid) return false;
    return other.left >= left - epsilon &&
        other.top >= top - epsilon &&
        other.right <= right + epsilon &&
        other.bottom <= bottom + epsilon;
  }

  bool containsPoint(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;

  @override
  bool operator ==(Object other) =>
      other is MobileRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'MobileRect(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, '
      '${width.toStringAsFixed(1)}x${height.toStringAsFixed(1)})';
}

/// Physical placement of an attached external monitor relative to the phone.
enum ExternalDisplaySide { left, right, top }

/// Geometry and display metadata for an attached external monitor.
final class ExternalDisplayGeometry {
  const ExternalDisplayGeometry({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.refreshHz,
    this.side = ExternalDisplaySide.right,
  });

  final String id;
  final String name;
  final double width;
  final double height;
  final int refreshHz;
  final ExternalDisplaySide side;

  /// Human-readable summary (e.g. `External Display · 2560×1440@144Hz`).
  String get summary =>
      '$name · ${width.round()}×${height.round()}@${refreshHz}Hz';

  @override
  bool operator ==(Object other) =>
      other is ExternalDisplayGeometry &&
      other.id == id &&
      other.name == name &&
      other.width == width &&
      other.height == height &&
      other.refreshHz == refreshHz &&
      other.side == side;

  @override
  int get hashCode => Object.hash(id, name, width, height, refreshHz, side);
}

/// Logical viewport dimensions for Phone portrait, Phone landscape, and
/// Dual-Output convergence topologies.
final class MobileViewportGeometry {
  const MobileViewportGeometry({
    required this.width,
    required this.height,
    this.safeTop = 32,
    this.safeBottom = 24,
    this.externalDisplay,
  });

  /// Canonical phone portrait topology (`412×892`).
  static const phonePortrait = MobileViewportGeometry(
    width: 412,
    height: 892,
    safeTop: 32,
    safeBottom: 24,
  );

  /// Canonical phone landscape topology (`892×412`).
  static const phoneLandscape = MobileViewportGeometry(
    width: 892,
    height: 412,
    safeTop: 12,
    safeBottom: 12,
  );

  /// Canonical dual-output topology (`412×892` phone + `2560×1440` monitor).
  static const dualOutput = MobileViewportGeometry(
    width: 412,
    height: 892,
    safeTop: 32,
    safeBottom: 24,
    externalDisplay: ExternalDisplayGeometry(
      id: 'DP-1',
      name: 'External Display',
      width: 2560,
      height: 1440,
      refreshHz: 144,
      side: ExternalDisplaySide.right,
    ),
  );

  /// Side-by-side split-shade breakpoint from ROADMAP §8.1 (`width >= 680`).
  static const double landscapeSideBySideBreakpoint = 680;

  final double width;
  final double height;
  final double safeTop;
  final double safeBottom;
  final ExternalDisplayGeometry? externalDisplay;

  bool get isSideBySide => width >= landscapeSideBySideBreakpoint;
  bool get hasExternalDisplay => externalDisplay != null;
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. Two-Step Accordion Split Shade Math
// ─────────────────────────────────────────────────────────────────────────────

/// Computed geometry for the Converged Liquid Control Centre inside the phone
/// Split Shade at accordion expansion `E` (`0.0..1.0`).
final class ControlCentreLayout {
  const ControlCentreLayout({
    required this.sheetRect,
    required this.expansion,
    required this.headerRect,
    required this.wifiTileRect,
    required this.bluetoothTileRect,
    required this.brightnessSliderRect,
    required this.volumeSliderRect,
    required this.toggleRects,
    required this.toggleScale,
    required this.mediaCardRect,
    required this.handleRect,
  });

  final MobileRect sheetRect;
  final double expansion;
  final MobileRect headerRect;
  final MobileRect wifiTileRect;
  final MobileRect bluetoothTileRect;
  final MobileRect brightnessSliderRect;
  final MobileRect volumeSliderRect;
  final List<MobileRect> toggleRects;
  final double toggleScale;
  final MobileRect mediaCardRect;
  final MobileRect handleRect;

  /// All active module rects for zero-overlap verification.
  List<MobileRect> get allModuleRects => [
    headerRect,
    wifiTileRect,
    bluetoothTileRect,
    brightnessSliderRect,
    volumeSliderRect,
    ...toggleRects,
    mediaCardRect,
    handleRect,
  ];
}

/// Complete Split Shade layout covering both the Left Glass Notifications sheet
/// and the Right Converged Liquid Control Centre.
final class SplitShadeLayout {
  const SplitShadeLayout({
    required this.isSideBySide,
    required this.notificationsSheetRect,
    required this.controlsLayout,
    required this.pullLength,
    required this.bottomCornerRadius,
  });

  final bool isSideBySide;
  final MobileRect notificationsSheetRect;
  final ControlCentreLayout controlsLayout;
  final double pullLength;
  final double bottomCornerRadius;
}

/// Canonical constants for the Phone Split Shade & Two-Step Accordion.
abstract final class SplitShadeMetrics {
  static const double pullLength = 420.0;
  static const double bottomCornerRadius = 32.0;
  static const double minToggleScale = 0.86;
  static const double maxToggleScale = 1.0;
  static const double notificationsClockSize = 52.0;
  static const double notificationsClockWeight = 300.0;
  static const double notificationsClockWidth = 60.0;
  static const double stackOuterRadius = 24.0;
  static const double stackInnerRadius = 8.0;

  /// Left `0..50%` opens Notifications; right `50..100%` opens Controls.
  static bool isControlsPullZone(double normalizedX) => normalizedX >= 0.5;

  /// Toggle tile scale for expansion `E` in `[0, 1]`. Guaranteed `>= 0.86`.
  static double toggleScaleFor(double expansion) {
    final e = expansion.clamp(0.0, 1.0);
    return minToggleScale + (maxToggleScale - minToggleScale) * e;
  }
}

/// Computes deterministic, non-overlapping bounding rectangles for the Phone
/// Split Shade across portrait (`412×892`), landscape (`892×412` side-by-side
/// when `width >= 680`), and dual-output topologies.
SplitShadeLayout computeSplitShadeLayout({
  required MobileViewportGeometry viewport,
  required double expansion,
}) {
  final e = expansion.clamp(0.0, 1.0);
  final sideBySide = viewport.isSideBySide;
  final toggleScale = SplitShadeMetrics.toggleScaleFor(e);

  final double controlsLeft;
  final double controlsWidth;
  final MobileRect notificationsRect;

  if (sideBySide) {
    const outerPad = 12.0;
    const centerGap = 12.0;
    final colWidth = (viewport.width - outerPad * 2 - centerGap) * 0.5;
    notificationsRect = MobileRect(
      outerPad,
      viewport.safeTop,
      colWidth,
      viewport.height - viewport.safeTop - viewport.safeBottom,
    );
    controlsLeft = outerPad + colWidth + centerGap;
    controlsWidth = colWidth;
  } else {
    notificationsRect = MobileRect(0, 0, viewport.width, viewport.height);
    controlsLeft = 0;
    controlsWidth = viewport.width;
  }

  final padX = sideBySide ? 14.0 : 16.0;
  final padTop = sideBySide ? 10.0 : (viewport.safeTop + 10.0);
  final padBottom = sideBySide ? 8.0 : 14.0;
  final gap = sideBySide ? 6.0 : 10.0;
  final contentLeft = controlsLeft + padX;
  final contentWidth = controlsWidth - padX * 2;

  // Compact header + 90%-height hero at E=0, expanding cleanly toward E=1.
  final headerHeight = sideBySide ? 32.0 : 48.0;
  final heroCompactHeight = sideBySide ? 100.0 : 142.0;
  final heroExpandedHeight = sideBySide ? 112.0 : 158.0;
  final heroHeight =
      heroCompactHeight + (heroExpandedHeight - heroCompactHeight) * e;

  final baseToggleRowHeight = sideBySide ? 44.0 : 76.0;
  final toggleRowHeight = baseToggleRowHeight * toggleScale;

  final mediaHeight = sideBySide ? 64.0 : 92.0;
  final handleHeight = sideBySide ? 16.0 : 22.0;

  var y = (sideBySide ? viewport.safeTop : 0.0) + padTop;

  // 1. Header
  final headerRect = MobileRect(contentLeft, y, contentWidth, headerHeight);
  y = headerRect.bottom + gap;

  // 2. Hero row: Left ~58% Wi-Fi/BT stacked split tiles, Right ~42% vertical sliders.
  final heroConnectivityW = ((contentWidth - gap) * 0.58).floorToDouble();
  final heroSlidersW = contentWidth - gap - heroConnectivityW;
  final splitTileH = (heroHeight - gap) * 0.5;
  final wifiTileRect = MobileRect(
    contentLeft,
    y,
    heroConnectivityW,
    splitTileH,
  );
  final bluetoothTileRect = MobileRect(
    contentLeft,
    wifiTileRect.bottom + gap,
    heroConnectivityW,
    splitTileH,
  );

  final slidersLeft = contentLeft + heroConnectivityW + gap;
  final sliderW = (heroSlidersW - gap) * 0.5;
  final brightnessSliderRect = MobileRect(slidersLeft, y, sliderW, heroHeight);
  final volumeSliderRect = MobileRect(
    slidersLeft + sliderW + gap,
    y,
    sliderW,
    heroHeight,
  );
  y += heroHeight + gap;

  // 3. 3x2 Toggle Grid (revealed continuously for E > 0 with scale 0.86..1.0).
  final toggleRects = <MobileRect>[];
  if (e > 0.0) {
    const cols = 3;
    const rows = 2;
    final tileW = (contentWidth - gap * (cols - 1)) / cols;
    final scaledTileW = tileW * toggleScale;
    final xInset = (tileW - scaledTileW) * 0.5;
    for (var row = 0; row < rows; row++) {
      final rowY = y + row * (toggleRowHeight + gap);
      for (var col = 0; col < cols; col++) {
        final colX = contentLeft + col * (tileW + gap) + xInset;
        toggleRects.add(MobileRect(colX, rowY, scaledTileW, toggleRowHeight));
      }
    }
    y += rows * toggleRowHeight + rows * gap;
  }

  // 4. Media Card
  final mediaCardRect = MobileRect(contentLeft, y, contentWidth, mediaHeight);
  y = mediaCardRect.bottom + gap;

  // 5. Bottom Handle
  final handleW = math.min(120.0, contentWidth * 0.35);
  final handleRect = MobileRect(
    contentLeft + (contentWidth - handleW) * 0.5,
    y,
    handleW,
    handleHeight,
  );
  final sheetTop = sideBySide ? viewport.safeTop : 0.0;
  final sheetHeight = math.min(
    viewport.height - sheetTop - (sideBySide ? viewport.safeBottom : 0.0),
    (handleRect.bottom + padBottom) - sheetTop,
  );

  final controlsSheetRect = MobileRect(
    controlsLeft,
    sheetTop,
    controlsWidth,
    sheetHeight,
  );

  return SplitShadeLayout(
    isSideBySide: sideBySide,
    notificationsSheetRect: notificationsRect,
    controlsLayout: ControlCentreLayout(
      sheetRect: controlsSheetRect,
      expansion: e,
      headerRect: headerRect,
      wifiTileRect: wifiTileRect,
      bluetoothTileRect: bluetoothTileRect,
      brightnessSliderRect: brightnessSliderRect,
      volumeSliderRect: volumeSliderRect,
      toggleRects: toggleRects,
      toggleScale: toggleScale,
      mediaCardRect: mediaCardRect,
      handleRect: handleRect,
    ),
    pullLength: SplitShadeMetrics.pullLength,
    bottomCornerRadius: SplitShadeMetrics.bottomCornerRadius,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. Home Grid, ShellHomeWidget Spans, A–Z Scrubber & Page Indicator
// ─────────────────────────────────────────────────────────────────────────────

/// Supported `ShellHomeWidget` grid spans from ROADMAP §8.2.
enum HomeWidgetSpan {
  s2x1(2, 1),
  s2x2(2, 2),
  s4x2(4, 2);

  const HomeWidgetSpan(this.columns, this.rows);

  final int columns;
  final int rows;
}

/// Request to place a widget of [span] on the mobile Home grid.
final class HomeWidgetSlotRequest {
  const HomeWidgetSlotRequest({
    required this.id,
    required this.span,
    this.preferredColumn,
    this.preferredRow,
  });

  final String id;
  final HomeWidgetSpan span;
  final int? preferredColumn;
  final int? preferredRow;
}

/// Resolved placement of a widget on the Home grid.
final class PlacedHomeWidget {
  const PlacedHomeWidget({
    required this.id,
    required this.span,
    required this.column,
    required this.row,
    required this.rect,
  });

  final String id;
  final HomeWidgetSpan span;
  final int column;
  final int row;
  final MobileRect rect;
}

/// Full geometric layout of a Phone Home page.
final class HomeGridLayout {
  const HomeGridLayout({
    required this.columns,
    required this.rows,
    required this.glanceRect,
    required this.gridRect,
    required this.widgetPlacements,
    required this.iconSlots,
    required this.pageIndicatorRect,
    required this.dockRect,
    required this.searchPillRect,
    required this.medallionDiameter,
  });

  final int columns;
  final int rows;
  final MobileRect glanceRect;
  final MobileRect gridRect;
  final List<PlacedHomeWidget> widgetPlacements;
  final List<MobileRect> iconSlots;
  final MobileRect pageIndicatorRect;
  final MobileRect dockRect;
  final MobileRect searchPillRect;
  final double medallionDiameter;
}

/// Canonical Home metrics from ROADMAP §8.2.
abstract final class MobileHomeMetrics {
  static const double themedMedallionDiameter = 54.0;
  static const double searchPillHeight = 52.0;
  static const double drawerTopCornerRadius = 28.0;
  static const double dotInactiveWidth = 6.0;
  static const double dotActiveWidth = 24.0;
  static const double dotHeight = 6.0;

  /// Active page-indicator dot width interpolated on a spring progress `t`.
  static double pageIndicatorDotWidth(double activeProgress) {
    final t = activeProgress.clamp(0.0, 1.3);
    return (dotInactiveWidth + (dotActiveWidth - dotInactiveWidth) * t).clamp(
      dotInactiveWidth,
      dotActiveWidth + 4.0,
    );
  }

  /// Maps a vertical thumb position `y` along an A–Z scrubber rail of height
  /// [trackHeight] to an uppercase letter `'A'..'Z'`.
  static String scrubberLetterForY(double y, double trackHeight) {
    if (trackHeight <= 0) return 'A';
    final ratio = (y / trackHeight).clamp(0.0, 1.0);
    final index = (ratio * 25.0).round().clamp(0, 25);
    return String.fromCharCode(65 + index);
  }
}

/// Computes deterministic non-overlapping placements for At-a-Glance,
/// `ShellHomeWidget` spans (`2×1`, `2×2`, `4×2`), thumb-low app slots,
/// page indicator, dock (`4–5` icons), and the `52 px` Omnibox Search Pill.
HomeGridLayout computeHomeGridLayout({
  required MobileViewportGeometry viewport,
  List<HomeWidgetSlotRequest> widgets = const [],
  int iconCount = 8,
}) {
  final landscape = viewport.isSideBySide;
  final columns = landscape ? 6 : 4;
  final rows = landscape ? 3 : 5;
  const padX = 20.0;
  const gap = 12.0;
  final contentWidth = viewport.width - padX * 2;

  final topY = viewport.safeTop + 12.0;
  final glanceHeight = landscape ? 52.0 : 84.0;
  final glanceRect = MobileRect(padX, topY, contentWidth, glanceHeight);

  // Bottom chrome anchored from the bottom edge.
  final searchHeight = MobileHomeMetrics.searchPillHeight;
  final searchY = viewport.height - viewport.safeBottom - searchHeight - 10.0;
  final searchPillRect = MobileRect(padX, searchY, contentWidth, searchHeight);

  final dockHeight = landscape ? 54.0 : 66.0;
  final dockY = searchY - gap - dockHeight;
  final dockRect = MobileRect(padX, dockY, contentWidth, dockHeight);

  const indicatorHeight = 16.0;
  final indicatorY = dockY - 8.0 - indicatorHeight;
  final pageIndicatorRect = MobileRect(
    padX,
    indicatorY,
    contentWidth,
    indicatorHeight,
  );

  final gridTop = glanceRect.bottom + gap;
  final gridHeight = math.max(80.0, indicatorY - gap - gridTop);
  final gridRect = MobileRect(padX, gridTop, contentWidth, gridHeight);

  final cellW = (contentWidth - gap * (columns - 1)) / columns;
  final cellH = (gridHeight - gap * (rows - 1)) / rows;

  final occupied = List.generate(
    rows,
    (_) => List<bool>.filled(columns, false),
  );

  bool canPlace(int col, int row, int spanC, int spanR) {
    if (col < 0 || row < 0 || col + spanC > columns || row + spanR > rows) {
      return false;
    }
    for (var r = row; r < row + spanR; r++) {
      for (var c = col; c < col + spanC; c++) {
        if (occupied[r][c]) return false;
      }
    }
    return true;
  }

  void mark(int col, int row, int spanC, int spanR) {
    for (var r = row; r < row + spanR; r++) {
      for (var c = col; c < col + spanC; c++) {
        occupied[r][c] = true;
      }
    }
  }

  MobileRect cellRect(int col, int row, int spanC, int spanR) => MobileRect(
    gridRect.left + col * (cellW + gap),
    gridRect.top + row * (cellH + gap),
    cellW * spanC + gap * (spanC - 1),
    cellH * spanR + gap * (spanR - 1),
  );

  final placedWidgets = <PlacedHomeWidget>[];
  for (final req in widgets) {
    final spanC = math.min(req.span.columns, columns);
    final spanR = math.min(req.span.rows, rows);
    int? chosenCol;
    int? chosenRow;

    if (req.preferredColumn != null &&
        req.preferredRow != null &&
        canPlace(req.preferredColumn!, req.preferredRow!, spanC, spanR)) {
      chosenCol = req.preferredColumn;
      chosenRow = req.preferredRow;
    } else {
      outer:
      for (var r = 0; r <= rows - spanR; r++) {
        for (var c = 0; c <= columns - spanC; c++) {
          if (canPlace(c, r, spanC, spanR)) {
            chosenCol = c;
            chosenRow = r;
            break outer;
          }
        }
      }
    }

    if (chosenCol != null && chosenRow != null) {
      mark(chosenCol, chosenRow, spanC, spanR);
      placedWidgets.add(
        PlacedHomeWidget(
          id: req.id,
          span: req.span,
          column: chosenCol,
          row: chosenRow,
          rect: cellRect(chosenCol, chosenRow, spanC, spanR),
        ),
      );
    }
  }

  // Fill thumb-low app slots bottom-up so icons stay within easy thumb reach.
  final iconSlots = <MobileRect>[];
  for (var r = rows - 1; r >= 0 && iconSlots.length < iconCount; r--) {
    for (var c = 0; c < columns && iconSlots.length < iconCount; c++) {
      if (!occupied[r][c]) {
        occupied[r][c] = true;
        iconSlots.add(cellRect(c, r, 1, 1));
      }
    }
  }

  return HomeGridLayout(
    columns: columns,
    rows: rows,
    glanceRect: glanceRect,
    gridRect: gridRect,
    widgetPlacements: placedWidgets,
    iconSlots: iconSlots,
    pageIndicatorRect: pageIndicatorRect,
    dockRect: dockRect,
    searchPillRect: searchPillRect,
    medallionDiameter: MobileHomeMetrics.themedMedallionDiameter,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. Recents 0.63× Deck, Catch Squash, Directional 4° Throw & Gesture Handle
// ─────────────────────────────────────────────────────────────────────────────

/// Layout for one card in the Recents deck.
final class RecentsCardSlot {
  const RecentsCardSlot({
    required this.index,
    required this.headerRect,
    required this.cardRect,
    required this.iconRect,
    this.moveToMonitorRect,
  });

  final int index;
  final MobileRect headerRect;
  final MobileRect cardRect;
  final MobileRect iconRect;
  final MobileRect? moveToMonitorRect;
}

/// Complete Recents deck geometry.
final class RecentsDeckLayout {
  const RecentsDeckLayout({
    required this.scale,
    required this.cardGap,
    required this.cards,
    required this.hasClearAllButton,
  });

  final double scale;
  final double cardGap;
  final List<RecentsCardSlot> cards;

  /// Always `false` (enforcing ROADMAP §8.3: ZERO "Clear all" button).
  final bool hasClearAllButton;
}

/// Directional window-throw velocity vector and lean angle.
final class WindowThrowVector {
  const WindowThrowVector({
    required this.vx,
    required this.vy,
    required this.leanDegrees,
  });

  final double vx;
  final double vy;
  final double leanDegrees;
}

/// Canonical Recents & Gesture Handle geometry constants.
abstract final class RecentsMetrics {
  static const double cardScale = 0.63;
  static const double cardGap = 16.0;
  static const double headerIconSize = 48.0;
  static const double headerHeight = 56.0;
  static const double catchSquashScaleX = 1.16;
  static const double catchSquashScaleY = 0.86;
  static const double maxThrowLeanDegrees = 4.0;
  static const double handleRestWidth = 118.0;
  static const double handleRestHeight = 5.0;
  static const double handleHeldWidth = 140.0;
  static const double handleHeldHeight = 6.0;

  /// Home-return icon `catch` squash scale `(scaleX, scaleY)` for spring
  /// impact `t` in `[0, 1]`. Peak at `t = 1` is `(1.16, 0.86)`.
  static ({double scaleX, double scaleY}) catchSquash(double impact) {
    final t = impact.clamp(0.0, 1.0);
    return (
      scaleX: 1.0 + (catchSquashScaleX - 1.0) * t,
      scaleY: 1.0 + (catchSquashScaleY - 1.0) * t,
    );
  }

  /// Bottom liquid gesture handle dimensions interpolating from `118×5` at
  /// rest (`grab = 0`) to `140×6` when held (`grab = 1`).
  static ({double width, double height}) gestureHandleSize(double grab) {
    final g = grab.clamp(0.0, 1.0);
    return (
      width: handleRestWidth + (handleHeldWidth - handleRestWidth) * g,
      height: handleRestHeight + (handleHeldHeight - handleRestHeight) * g,
    );
  }

  /// Computes a `4 deg` directional throw velocity vector toward the attached
  /// external monitor [side].
  static WindowThrowVector computeWindowThrowVector({
    required ExternalDisplaySide side,
    double speedPxPerSec = 1400.0,
    double requestedLeanDegrees = maxThrowLeanDegrees,
  }) {
    final speed = speedPxPerSec.abs().clamp(400.0, 3200.0);
    final clampedLean = requestedLeanDegrees.abs().clamp(
      0.0,
      maxThrowLeanDegrees,
    );
    return switch (side) {
      ExternalDisplaySide.right => WindowThrowVector(
        vx: speed,
        vy: -speed * math.tan(clampedLean * math.pi / 180.0),
        leanDegrees: clampedLean,
      ),
      ExternalDisplaySide.left => WindowThrowVector(
        vx: -speed,
        vy: -speed * math.tan(clampedLean * math.pi / 180.0),
        leanDegrees: -clampedLean,
      ),
      ExternalDisplaySide.top => WindowThrowVector(
        vx: 0,
        vy: -speed,
        leanDegrees: 0,
      ),
    };
  }
}

/// Computes `0.63×` Recents cards with `16 px` spacing, `48 px` icon headers,
/// and 1-tap `Move to Monitor` button geometry when an external display is
/// attached. Never produces a "Clear all" affordance.
RecentsDeckLayout computeRecentsDeckLayout({
  required MobileViewportGeometry viewport,
  required int cardCount,
  double scrollOffset = 0.0,
}) {
  final cardW = viewport.width * RecentsMetrics.cardScale;
  final cardH = viewport.height * RecentsMetrics.cardScale;
  final stride = cardW + RecentsMetrics.cardGap;
  final startX = (viewport.width - cardW) * 0.5 - scrollOffset;
  final cardTop = math.max(
    viewport.safeTop + RecentsMetrics.headerHeight + 12.0,
    (viewport.height - cardH) * 0.5 + 16.0,
  );
  final headerTop = cardTop - RecentsMetrics.headerHeight - 8.0;

  final slots = <RecentsCardSlot>[];
  for (var i = 0; i < cardCount; i++) {
    final x = startX + i * stride;
    final headerRect = MobileRect(
      x,
      headerTop,
      cardW,
      RecentsMetrics.headerHeight,
    );
    final iconRect = MobileRect(
      x,
      headerTop +
          (RecentsMetrics.headerHeight - RecentsMetrics.headerIconSize) * 0.5,
      RecentsMetrics.headerIconSize,
      RecentsMetrics.headerIconSize,
    );
    final cardRect = MobileRect(x, cardTop, cardW, cardH);
    MobileRect? monitorRect;
    if (viewport.hasExternalDisplay) {
      const btnW = 112.0;
      const btnH = 34.0;
      monitorRect = MobileRect(
        headerRect.right - btnW,
        headerTop + (RecentsMetrics.headerHeight - btnH) * 0.5,
        btnW,
        btnH,
      );
    }
    slots.add(
      RecentsCardSlot(
        index: i,
        headerRect: headerRect,
        cardRect: cardRect,
        iconRect: iconRect,
        moveToMonitorRect: monitorRect,
      ),
    );
  }

  return RecentsDeckLayout(
    scale: RecentsMetrics.cardScale,
    cardGap: RecentsMetrics.cardGap,
    cards: slots,
    hasClearAllButton: false,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. Lock / AOD Variable-Font Interpolation & PIN Shake Spring
// ─────────────────────────────────────────────────────────────────────────────

/// Pure-Dart math for the variable-font `RobotoFlex` Lock/AOD face and PIN pad.
abstract final class LockAodMath {
  static const double lockClockWeight = 800.0;
  static const double aodClockWeight = 150.0;
  static const double lockClockWidth = 32.0;
  static const double lockClockOpsz = 144.0;
  static const double pinKeySize = 72.0;
  static const double pinKeyRestRadius = 36.0;
  static const double pinKeyPressedRadius = 24.0;

  /// Smoothly interpolates `RobotoFlex` `wght` from `800` (Lock) to `150`
  /// (AOD) with zero face swap.
  static double robotoFlexWeightForAod(double aodProgress) {
    final t = aodProgress.clamp(0.0, 1.0);
    return lockClockWeight + (aodClockWeight - lockClockWeight) * t;
  }

  /// Corner radius for a `72 px` circular PIN key morphing into a `24 px`
  /// squircle on press.
  static double pinKeyRadius(double pressProgress) {
    final t = pressProgress.clamp(0.0, 1.0);
    return pinKeyRestRadius + (pinKeyPressedRadius - pinKeyRestRadius) * t;
  }
}

/// Damped horizontal spring oscillation for wrong-PIN feedback.
final class PinShakeSpring {
  PinShakeSpring()
    : _spring = LiquidSpring(0, stiffness: 920, dampingRatio: 0.24);

  final LiquidSpring _spring;

  double get offsetX => _spring.value;
  double get velocity => _spring.velocity;
  bool get resting => _spring.resting(0.05);

  /// Fires a horizontal wrong-PIN shake impulse (in logical px/s).
  void trigger({double impulse = 1800.0}) {
    _spring.target = 0;
    _spring.kick(impulse);
  }

  void step(double dt) => _spring.step(dt);

  void settle() => _spring.settle();
}

// ─────────────────────────────────────────────────────────────────────────────
// 5. Trackpad Velocity Acceleration & 3-Finger Gesture Recognizer
// ─────────────────────────────────────────────────────────────────────────────

/// Recognized 3-finger desktop gesture on the Glass Haptic Trackpad.
enum ThreeFingerGesture {
  none,
  workspaceLeft,
  workspaceRight,
  overviewUp,
  showDesktopDown,
}

/// Pure-Dart math for the Glass Haptic Trackpad (`ROADMAP.md` §8.4).
abstract final class TrackpadMath {
  static const double baseAcceleration = 2.0;
  static const double maxExtraAcceleration = 3.2;
  static const double velocityGain = 0.12;
  static const double threeFingerThresholdPx = 48.0;

  /// Velocity acceleration curve from ROADMAP §8.4:
  /// `acc = 2.0 + min(3.2, v * 0.12)`.
  static double accelerationForVelocity(double velocityPxPerSec) =>
      baseAcceleration +
      math.min(maxExtraAcceleration, velocityPxPerSec.abs() * velocityGain);

  /// Applies velocity acceleration to a raw 1-finger delta `(dx, dy)` sampled
  /// over [dtSeconds].
  static ({double dx, double dy, double acceleration}) accelerateDelta({
    required double dx,
    required double dy,
    required double dtSeconds,
  }) {
    final dt = dtSeconds <= 0 ? (1 / 120) : dtSeconds;
    final speed = math.sqrt(dx * dx + dy * dy) / dt;
    final acc = accelerationForVelocity(speed);
    return (dx: dx * acc, dy: dy * acc, acceleration: acc);
  }

  /// Classifies a 3-finger drag vector `(totalDx, totalDy)` once it crosses
  /// [threshold] pixels along its dominant axis.
  static ThreeFingerGesture recognizeThreeFingerGesture({
    required double totalDx,
    required double totalDy,
    double threshold = threeFingerThresholdPx,
  }) {
    final absX = totalDx.abs();
    final absY = totalDy.abs();
    if (absX < threshold && absY < threshold) {
      return ThreeFingerGesture.none;
    }
    if (absX >= absY) {
      return totalDx < 0
          ? ThreeFingerGesture.workspaceLeft
          : ThreeFingerGesture.workspaceRight;
    }
    return totalDy < 0
        ? ThreeFingerGesture.overviewUp
        : ThreeFingerGesture.showDesktopDown;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 6. Dual-Output Convergence Handoff State Machine
// ─────────────────────────────────────────────────────────────────────────────

/// Immutable snapshot of external-display handoff state on the phone.
final class ConvergenceHandoffState {
  const ConvergenceHandoffState({
    this.externalDisplay,
    this.activePhoneAppId,
    this.displaySheetVisible = false,
    this.trackpadActive = false,
    this.externalAppIds = const <String>[],
  });

  final ExternalDisplayGeometry? externalDisplay;
  final String? activePhoneAppId;
  final bool displaySheetVisible;
  final bool trackpadActive;
  final List<String> externalAppIds;

  bool get hasExternalDisplay => externalDisplay != null;

  /// Floating `Move <App> to Display` pill is shown whenever an external
  /// display is connected, an app is active on the phone, and trackpad mode
  /// is not covering the screen.
  bool get showMoveActiveAppPill =>
      hasExternalDisplay &&
      activePhoneAppId != null &&
      activePhoneAppId!.isNotEmpty &&
      !trackpadActive;

  ConvergenceHandoffState copyWith({
    ExternalDisplayGeometry? externalDisplay,
    bool clearExternalDisplay = false,
    String? activePhoneAppId,
    bool clearActivePhoneAppId = false,
    bool? displaySheetVisible,
    bool? trackpadActive,
    List<String>? externalAppIds,
  }) => ConvergenceHandoffState(
    externalDisplay: clearExternalDisplay
        ? null
        : (externalDisplay ?? this.externalDisplay),
    activePhoneAppId: clearActivePhoneAppId
        ? null
        : (activePhoneAppId ?? this.activePhoneAppId),
    displaySheetVisible: displaySheetVisible ?? this.displaySheetVisible,
    trackpadActive: trackpadActive ?? this.trackpadActive,
    externalAppIds: externalAppIds ?? this.externalAppIds,
  );
}

/// Deterministic state machine for external-display hotplug, directional
/// window throw, app pull-back, and Glass Haptic Trackpad mode.
final class ConvergenceHandoffMachine {
  ConvergenceHandoffMachine([this._state = const ConvergenceHandoffState()]);

  ConvergenceHandoffState _state;

  ConvergenceHandoffState get state => _state;

  /// Handles monitor hotplug: reveals the `Display Connected` glass sheet.
  void onDisplayConnected(ExternalDisplayGeometry display) {
    _state = _state.copyWith(
      externalDisplay: display,
      displaySheetVisible: true,
    );
  }

  /// Handles monitor unplug: exits trackpad mode, hides the sheet, and returns
  /// tracked external apps to the phone.
  void onDisplayDisconnected() {
    final restoredApp =
        _state.activePhoneAppId ??
        (_state.externalAppIds.isNotEmpty ? _state.externalAppIds.last : null);
    _state = ConvergenceHandoffState(activePhoneAppId: restoredApp);
  }

  void setActivePhoneApp(String? appId) {
    _state = appId == null
        ? _state.copyWith(clearActivePhoneAppId: true)
        : _state.copyWith(activePhoneAppId: appId);
  }

  void dismissDisplaySheet() {
    _state = _state.copyWith(displaySheetVisible: false);
  }

  /// Throws [appId] onto the connected external display and returns the `4 deg`
  /// throw velocity vector, or `null` if no external display is attached.
  WindowThrowVector? throwAppToExternal(String appId) {
    final display = _state.externalDisplay;
    if (display == null) return null;
    final nextExternal = List<String>.from(_state.externalAppIds);
    if (!nextExternal.contains(appId)) {
      nextExternal.add(appId);
    }
    _state = _state.copyWith(
      externalAppIds: List.unmodifiable(nextExternal),
      clearActivePhoneAppId: _state.activePhoneAppId == appId,
      displaySheetVisible: false,
    );
    return RecentsMetrics.computeWindowThrowVector(side: display.side);
  }

  /// Pulls the most recently thrown app (or [appId]) back onto the phone.
  String? pullAppBackToPhone([String? appId]) {
    if (_state.externalAppIds.isEmpty) return null;
    final target = appId ?? _state.externalAppIds.last;
    if (!_state.externalAppIds.contains(target)) return null;
    final nextExternal = List<String>.from(_state.externalAppIds)
      ..remove(target);
    _state = _state.copyWith(
      externalAppIds: List.unmodifiable(nextExternal),
      activePhoneAppId: target,
      trackpadActive: false,
    );
    return target;
  }

  bool enterTrackpad() {
    if (!_state.hasExternalDisplay) return false;
    _state = _state.copyWith(trackpadActive: true, displaySheetVisible: false);
    return true;
  }

  void exitTrackpad() {
    _state = _state.copyWith(trackpadActive: false);
  }
}
