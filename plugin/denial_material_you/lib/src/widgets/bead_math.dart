/// Pure-Dart geometry maths for Denial's true-bounds bead growth (`BeadBody`)
/// and curtain-edge section choreography (`EdgeWaveReveal`).
///
/// Kept free of Flutter imports so every trajectory, overshoot stretch, corner
/// interpolation, and section reveal curve can be verified in pure-Dart tests.
library;

import 'dart:math' as math;

import 'liquid_physics.dart';

/// Resting diameter of the circular bead that surfaces are born from and die
/// into (`44 × 44 px` per ROADMAP §3.1).
const double beadDiameter = 44.0;

/// Half of [beadDiameter], i.e. the circular bead's corner radius (`22 px`).
const double beadRadius = beadDiameter / 2;

/// Delay between triggering child `growOut` and body `growOut` on close.
const Duration beadCloseBodyDelay = Duration(milliseconds: 100);

/// Unmount threshold below which the closing bead is hidden.
const double beadUnmountThreshold = 0.01;

/// Visibility threshold below which an [EdgeWaveReveal] section is hidden
/// (zero opacity fade — hard visibility cutoff).
const double edgeWaveHideThreshold = 0.02;

/// Per-corner radii in logical pixels for pure-Dart bead interpolation.
final class BeadCorners {
  const BeadCorners({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  const BeadCorners.circular(double radius)
    : topLeft = radius,
      topRight = radius,
      bottomRight = radius,
      bottomLeft = radius;

  static const bead = BeadCorners.circular(beadRadius);

  final double topLeft;
  final double topRight;
  final double bottomRight;
  final double bottomLeft;

  static BeadCorners lerp(BeadCorners a, BeadCorners b, double t) {
    final k = t.clamp(0.0, 1.0);
    return BeadCorners(
      topLeft: a.topLeft + (b.topLeft - a.topLeft) * k,
      topRight: a.topRight + (b.topRight - a.topRight) * k,
      bottomRight: a.bottomRight + (b.bottomRight - a.bottomRight) * k,
      bottomLeft: a.bottomLeft + (b.bottomLeft - a.bottomLeft) * k,
    );
  }
}

/// Snapshot of a growing or shrinking bead's true outer bounds at spring value
/// [grow].
final class BeadFrame {
  const BeadFrame({
    required this.left,
    required this.width,
    required this.height,
    required this.corners,
    required this.overshootPx,
  });

  /// Horizontal offset relative to the panel's resting left edge (`0` at rest).
  final double left;

  /// Live outer width passed directly to `SizedBox` + `GlassBox`.
  final double width;

  /// Live outer height passed directly to `SizedBox` + `GlassBox`.
  final double height;

  /// Live per-corner radii passed directly to `GlassBox(borderRadius:)`.
  final BeadCorners corners;

  /// Extra vertical stretch contributed by spring overshoot (`g > 1.0`).
  final double overshootPx;
}

/// Computes the extra vertical stretch when [grow] overshoots `1.0`.
///
/// `overshootStretch(g) = max(0, g - 1.0) * targetHeight * 0.28`
double beadOvershootStretch(double grow, double targetHeight) {
  if (grow <= 1.0 || targetHeight <= 0) return 0.0;
  return (grow - 1.0) * targetHeight * 0.28;
}

/// Computes the true unclipped outer shell geometry at spring progress [grow].
///
/// - `width(g)  = lerp(44, targetW, smoothstep(0.0, 0.38, g))`
/// - `height(g) = lerp(44, targetH, g.clamp(0.0, 1.0)) + overshootStretch(g)`
/// - `radius(g) = lerp(22, targetCorners, smoothstep(0.15, 0.85, g))`
///
/// [anchorX] is the anchor's center X relative to the panel's resting left
/// edge; at `g = 0` the `44 × 44` bead sits directly under [anchorX].
BeadFrame evaluateBeadFrame({
  required double grow,
  required double targetWidth,
  required double targetHeight,
  required double anchorX,
  BeadCorners targetCorners = const BeadCorners.circular(28),
  double beadSize = beadDiameter,
}) {
  final safeTargetW = math.max(beadSize, targetWidth);
  final safeTargetH = math.max(beadSize, targetHeight);
  final widthT = smoothstep(0.0, 0.38, grow);
  final heightT = grow.clamp(0.0, 1.0);
  final radiusT = smoothstep(0.15, 0.85, grow);

  final width = beadSize + (safeTargetW - beadSize) * widthT;
  final overshoot = beadOvershootStretch(grow, safeTargetH);
  final height = beadSize + (safeTargetH - beadSize) * heightT + overshoot;

  final maxBeadLeft = math.max(0.0, safeTargetW - beadSize);
  final beadLeft = (anchorX - beadSize / 2).clamp(0.0, maxBeadLeft);
  final left = beadLeft * (1.0 - widthT);

  final corners = BeadCorners.lerp(
    BeadCorners.circular(beadSize / 2),
    targetCorners,
    radiusT,
  );

  return BeadFrame(
    left: left,
    width: width,
    height: height,
    corners: corners,
    overshootPx: overshoot,
  );
}

/// Pure-Dart helper evaluating whether the leading curtain edge [edgeY] has
/// reached a section spanning `[sectionTop, sectionBottom]`.
///
/// Returns `true` once `edgeY` crosses `sectionTop` (opening) and computes the
/// instantaneous curtain progress in `[0, 1]` across
/// `[sectionTop, sectionBottom + 6]`.
double edgeWaveCurtainProgress({
  required double edgeY,
  required double sectionTop,
  required double sectionBottom,
}) {
  final end = math.max(sectionTop + 1.0, sectionBottom + 6.0);
  return smoothstep(sectionTop, end, edgeY);
}

/// Maps a section's spring progress [progress] (`0` hidden bead -> `1` rest)
/// to its scale (`0.68 -> 1.0`) and vertical offset (`-14 -> 0 px`).
({double scale, double dy, bool visible}) evaluateEdgeWaveTransform(
  double progress,
) {
  final visible = progress >= edgeWaveHideThreshold;
  final scale = 0.68 + 0.32 * progress;
  final dy = -14.0 * (1.0 - progress);
  return (scale: scale, dy: dy, visible: visible);
}
