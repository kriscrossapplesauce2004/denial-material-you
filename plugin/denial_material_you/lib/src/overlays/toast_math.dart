/// Pure-Dart math for desktop folding glass notification toasts.
library;

import 'dart:math' as math;

abstract final class ToastLayout {
  static const double width = 372.0;
  static const int maxVisible = 3;
  static const double beadDiameter = 16.0;
  static const double restingRadius = 24.0;
  static const double rightMargin = 8.0;
  static const double topGap = 8.0;
  static const double stackGap = 8.0;
  static const Duration autoTimeout = Duration(milliseconds: 6500);
}

/// Returns whether desktop toasts must be suppressed.
bool shouldSuppressToasts({
  required bool doNotDisturb,
  required bool locked,
  required bool fullscreen,
  required bool clockPanelOpen,
}) => doNotDisturb || locked || fullscreen || clockPanelOpen;

/// Pure-Dart geometry snapshot of a toast folding along `(dx, dy)` toward the
/// `ClockPill` center as `t` moves from `0.0` (resting toast) to `1.0` (`16 px`
/// round bead at `ClockPill` center).
final class ToastFoldGeometry {
  const ToastFoldGeometry({
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.height,
    required this.radius,
  });

  final double centerX;
  final double centerY;
  final double width;
  final double height;
  final double radius;
}

ToastFoldGeometry computeToastFoldGeometry({
  required double startCenterX,
  required double startCenterY,
  required double startWidth,
  required double startHeight,
  required double targetCenterX,
  required double targetCenterY,
  required double progress,
}) {
  final t = progress.clamp(0.0, 1.0);
  final cx = startCenterX + (targetCenterX - startCenterX) * t;
  final cy = startCenterY + (targetCenterY - startCenterY) * t;
  final w = math.max(
    ToastLayout.beadDiameter,
    startWidth + (ToastLayout.beadDiameter - startWidth) * t,
  );
  final h = math.max(
    ToastLayout.beadDiameter,
    startHeight + (ToastLayout.beadDiameter - startHeight) * t,
  );
  final beadR = ToastLayout.beadDiameter / 2;
  final r = ToastLayout.restingRadius + (beadR - ToastLayout.restingRadius) * t;
  return ToastFoldGeometry(
    centerX: cx,
    centerY: cy,
    width: w,
    height: h,
    radius: r,
  );
}
