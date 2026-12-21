/// Pure-Dart taskbar animation curves, wave magnification, spring presets,
/// and smart intellihide geometry — separated from Flutter so every rule is
/// verified in pure-Dart unit tests.
library;

import 'dart:math' as math;

/// Resolved hover wave transform for a single taskbar icon.
final class WaveMagnifySample {
  const WaveMagnifySample({
    required this.scale,
    required this.liftY,
    required this.spreadX,
    required this.proximity,
  });

  static const rest = WaveMagnifySample(
    scale: 1.0,
    liftY: 0.0,
    spreadX: 0.0,
    proximity: 0.0,
  );

  /// Uniform scale factor (`1.0` at rest up to `maxScale` directly under cursor).
  final double scale;

  /// Upward translation in logical pixels (negative moves up).
  final double liftY;

  /// Subtle horizontal push away from the cursor so magnified neighbors never
  /// collide visually.
  final double spreadX;

  /// Smooth `[0.0, 1.0]` falloff factor for glow / elevation coupling.
  final double proximity;
}

/// Computes a smooth raised-cosine wave magnification for an icon centered at
/// [itemCenterX] when the pointer hovers at [pointerX].
///
/// Outside [influenceRadius], returns [WaveMagnifySample.rest].
WaveMagnifySample computeWaveMagnification({
  required double? pointerX,
  required double itemCenterX,
  required double slotWidth,
  double maxScale = 1.34,
  double maxLift = 11.0,
  double influenceSlots = 2.6,
}) {
  if (pointerX == null || slotWidth <= 0) return WaveMagnifySample.rest;
  final radius = slotWidth * influenceSlots;
  if (radius <= 0) return WaveMagnifySample.rest;
  final delta = itemCenterX - pointerX;
  final dist = delta.abs();
  if (dist >= radius) return WaveMagnifySample.rest;

  // Raised cosine bell: C1 smooth at both peak (d = 0) and boundary (d = R).
  final normalized = dist / radius;
  final wave = 0.5 * (1.0 + math.cos(math.pi * normalized));
  final shaped = math.pow(wave, 1.25).toDouble();

  final scale = 1.0 + (maxScale - 1.0) * shaped;
  final liftY = -maxLift * shaped;
  // Neighbors gently part away from the hovered icon; peaks around ~0.45 R.
  final spreadMagnitude =
      math.sin(math.pi * normalized) * (slotWidth * (maxScale - 1.0) * 0.28);
  final spreadX = delta == 0
      ? 0.0
      : (delta > 0 ? spreadMagnitude : -spreadMagnitude);

  return WaveMagnifySample(
    scale: scale,
    liftY: liftY,
    spreadX: spreadX,
    proximity: shaped,
  );
}

/// Physical bounce displacement and squash-stretch deformation at normalized
/// progress [t] in `[0.0, 1.0]`.
final class BounceSample {
  const BounceSample({
    required this.offsetY,
    required this.scaleX,
    required this.scaleY,
  });

  static const rest = BounceSample(offsetY: 0.0, scaleX: 1.0, scaleY: 1.0);

  /// Vertical offset in logical pixels (negative moves upward).
  final double offsetY;
  final double scaleX;
  final double scaleY;
}

/// Computes a lively three-hop spring launch bounce with elastic takeoff
/// squash and damped landings over `t ∈ [0.0, 1.0]`.
BounceSample computeLaunchBounce(double t, {double peakHeight = 14.0}) {
  if (t <= 0.0 || t >= 1.0) return BounceSample.rest;

  // Brief anticipation squash at takeoff (0.0 -> 0.08).
  if (t < 0.08) {
    final p = math.sin((t / 0.08) * math.pi);
    return BounceSample(
      offsetY: 1.5 * p,
      scaleX: 1.0 + 0.12 * p,
      scaleY: 1.0 - 0.14 * p,
    );
  }

  // Three damped parabolic arcs across (0.08 -> 1.0).
  const hops = <(double start, double end, double amp)>[
    (0.08, 0.48, 1.0),
    (0.48, 0.78, 0.48),
    (0.78, 1.0, 0.20),
  ];

  for (final (start, end, amp) in hops) {
    if (t >= start && t <= end) {
      final u = ((t - start) / (end - start)).clamp(0.0, 1.0);
      final arc = math.sin(u * math.pi);
      final offsetY = -peakHeight * amp * arc;
      // Stretch vertically near apex, subtle squash near contact.
      final stretch = (arc - 0.35) * 0.12 * amp;
      return BounceSample(
        offsetY: offsetY,
        scaleX: (1.0 - stretch * 0.65).clamp(0.86, 1.14),
        scaleY: (1.0 + stretch).clamp(0.86, 1.16),
      );
    }
  }
  return BounceSample.rest;
}

/// Computes a playful damped wiggle rotation angle in radians for `t ∈ [0, 1]`.
double computeLaunchWiggle(double t, {double maxRadians = 0.24}) {
  if (t <= 0.0 || t >= 1.0) return 0.0;
  final envelope = math.exp(-3.4 * t) * math.sin(t * math.pi);
  return maxRadians * math.sin(t * math.pi * 6.0) * envelope * 1.45;
}

/// Concentric pulse ring state at normalized progress `t ∈ [0, 1]`.
final class PulseRingSample {
  const PulseRingSample({
    required this.scale,
    required this.opacity,
    required this.strokeWidth,
  });

  static const hidden = PulseRingSample(
    scale: 1.0,
    opacity: 0.0,
    strokeWidth: 0.0,
  );

  final double scale;
  final double opacity;
  final double strokeWidth;
}

/// Computes an expanding Material You pulse ring for launch / attention cues.
PulseRingSample computePulseRing(double t, {double delay = 0.0}) {
  final shifted = (t - delay) / (1.0 - delay);
  if (shifted <= 0.0 || shifted >= 1.0) return PulseRingSample.hidden;
  // Fast outward ease-out expansion with smooth fade-out.
  final eased = 1.0 - math.pow(1.0 - shifted, 2.4).toDouble();
  final opacity = (1.0 - eased) * 0.85;
  return PulseRingSample(
    scale: 0.92 + eased * 0.72,
    opacity: opacity.clamp(0.0, 1.0),
    strokeWidth: (2.8 * (1.0 - eased * 0.55)).clamp(0.8, 3.0),
  );
}

/// Spring parameters (`stiffness`, `dampingRatio`) for taskbar motion presets.
final class ShelfSpringPreset {
  const ShelfSpringPreset({
    required this.stiffness,
    required this.dampingRatio,
    required this.durationScale,
  });

  final double stiffness;
  final double dampingRatio;
  final double durationScale;
}

/// Resolves `[bar] shelf_motion_preset` (`fluid`, `snappy`, `bouncy`, `reduced`).
ShelfSpringPreset shelfSpringParams(String preset) => switch (preset) {
  'snappy' => const ShelfSpringPreset(
    stiffness: 740,
    dampingRatio: 0.92,
    durationScale: 0.72,
  ),
  'bouncy' => const ShelfSpringPreset(
    stiffness: 420,
    dampingRatio: 0.54,
    durationScale: 1.15,
  ),
  'reduced' => const ShelfSpringPreset(
    stiffness: 1200,
    dampingRatio: 1.0,
    durationScale: 0.35,
  ),
  _ => const ShelfSpringPreset(
    stiffness: 560,
    dampingRatio: 0.78,
    durationScale: 1.0,
  ),
};

/// Minimal window footprint needed to decide smart intellihide without Flutter.
final class ShelfWindowFootprint {
  const ShelfWindowFootprint({
    required this.monitorId,
    required this.workspaceId,
    required this.minimized,
    required this.maximized,
    required this.fullscreen,
    required this.top,
    required this.height,
  });

  final int monitorId;
  final int workspaceId;
  final bool minimized;
  final bool maximized;
  final bool fullscreen;
  final double top;
  final double height;

  double get bottom => top + height;
}

/// Whether the status bar is solid black, as on a Googlebook: a window on
/// `[monitorId]` / `[activeWorkspaceId]` is maximized, or snapped so it runs
/// from the bar down to the taskbar.
///
/// [ShelfWindowFootprint.top] is the window's content, so a snapped window
/// starts up to [captionAllowance] below the bar.
bool statusBarIsSolid({
  required Iterable<ShelfWindowFootprint> windows,
  required int monitorId,
  required int activeWorkspaceId,
  required double barBottom,
  required double shelfTop,
  double captionAllowance = 48,
}) {
  for (final w in windows) {
    if (w.monitorId != monitorId) continue;
    if (w.workspaceId != activeWorkspaceId) continue;
    if (w.minimized) continue;
    if (w.maximized) return true;
    if (w.height > 0 &&
        w.top <= barBottom + captionAllowance &&
        w.bottom >= shelfTop - 4) {
      return true;
    }
  }
  return false;
}

/// Returns `true` when intellihide should tuck the taskbar away because an
/// open window on `[monitorId]` / `[activeWorkspaceId]` is maximized,
/// fullscreen, or overlaps the bottom shelf strip.
bool shouldIntellihideShelf({
  required Iterable<ShelfWindowFootprint> windows,
  required int monitorId,
  required int activeWorkspaceId,
  required double outputBottom,
  required double shelfHeight,
}) {
  final shelfTop = outputBottom - shelfHeight;
  for (final w in windows) {
    if (w.monitorId != monitorId) continue;
    if (w.workspaceId != activeWorkspaceId) continue;
    if (w.minimized) continue;
    if (w.maximized || w.fullscreen) return true;
    if (w.height > 0 && w.bottom > shelfTop + 2.0) return true;
  }
  return false;
}
