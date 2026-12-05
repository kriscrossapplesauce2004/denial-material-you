/// Pure-Dart math for Denial's living specular rim and Impeller refraction
/// light field (`GlassLightField`).
///
/// Kept free of Flutter imports so pointer angles, distance attenuation,
/// `14 deg/s` idle drift, and intensity spring settling can be verified in
/// pure-Dart unit tests.
library;

import 'dart:math' as math;

import 'liquid_physics.dart';

/// Idle timeout after the last pointer sample before switching to ambient drift.
const double glassLightIdleSeconds = 2.5;

/// Ambient idle angular velocity: `14 deg/s` (`~0.2443 rad/s`).
const double glassLightDriftRadPerSec = 14.0 * math.pi / 180.0;

/// Resting specular intensity during ambient drift.
const double glassLightAmbientIntensity = 0.55;

/// Fallback specular light angle (`-135°` / top-left) when no pointer is active
/// and drift has not started.
const double glassLightDefaultAngle = -3.0 * math.pi / 4.0;

/// Minimum frame interval for the throttled `30 Hz` light field ticker.
const Duration glassLightFrameInterval = Duration(microseconds: 33333);

/// Result of sampling [GlassLightField] at a glass surface's global center.
final class GlassLightSample {
  const GlassLightSample({required this.angle, required this.intensity});

  static const fallback = GlassLightSample(
    angle: glassLightDefaultAngle,
    intensity: 1.0,
  );

  /// Light direction in radians (`atan2(dy, dx)`).
  final double angle;

  /// Specular/refraction intensity multiplier in `[0.35, 1.0]`.
  final double intensity;
}

/// Computes the active-pointer light sample for a surface centered at
/// `(centerX, centerY)` given pointer `(pointerX, pointerY)`.
///
/// - `angle = atan2(P.y - C.y, P.x - C.x)`
/// - `dist  = hypot(P.x - C.x, P.y - C.y)`
/// - `intensity = (1.1 - dist / 900.0).clamp(0.35, 1.0)`
GlassLightSample computeActiveGlassLight({
  required double centerX,
  required double centerY,
  required double pointerX,
  required double pointerY,
}) {
  final dx = pointerX - centerX;
  final dy = pointerY - centerY;
  final angle = math.atan2(dy, dx);
  final dist = math.sqrt(dx * dx + dy * dy);
  final intensity = (1.1 - dist / 900.0).clamp(0.35, 1.0);
  return GlassLightSample(angle: angle, intensity: intensity);
}

/// Pure-Dart state machine for [GlassLightField], handling active pointer
/// tracking (`idle < 2.5 s`) and smooth `14 deg/s` ambient drift with sprung
/// `0.55` intensity (`idle >= 2.5 s`).
final class GlassLightModel {
  GlassLightModel({double initialAngle = glassLightDefaultAngle})
    : _ambientAngle = initialAngle,
      _ambientIntensity = LiquidTuning.level(glassLightAmbientIntensity);

  double? _pointerX;
  double? _pointerY;
  double _idleSeconds = glassLightIdleSeconds;
  double _ambientAngle;
  final LiquidSpring _ambientIntensity;

  bool get hasPointer => _pointerX != null && _pointerY != null;

  /// True when a pointer moved within the last `2.5 s`.
  bool get isPointerActive =>
      hasPointer && _idleSeconds < glassLightIdleSeconds;

  double get ambientAngle => _ambientAngle;
  double get ambientIntensity => _ambientIntensity.value.clamp(0.35, 1.0);

  /// Records a pointer sample at global `(x, y)`.
  void recordPointer(double x, double y) {
    _pointerX = x;
    _pointerY = y;
    _idleSeconds = 0.0;
    _ambientIntensity.target = 1.0;
  }

  /// Clears pointer tracking (e.g. touch finger lifted), transitioning smoothly
  /// into ambient drift.
  void clearPointer() {
    _pointerX = null;
    _pointerY = null;
    _idleSeconds = glassLightIdleSeconds;
    _ambientIntensity.target = glassLightAmbientIntensity;
  }

  /// Advances ambient drift and intensity spring by [dt] seconds.
  void step(double dt) {
    if (dt <= 0) return;
    _idleSeconds += dt;
    if (!isPointerActive) {
      _ambientAngle = _wrapAngle(_ambientAngle + glassLightDriftRadPerSec * dt);
      _ambientIntensity.target = glassLightAmbientIntensity;
      _ambientIntensity.step(dt);
    } else {
      _ambientIntensity.target = 1.0;
      _ambientIntensity.step(dt);
    }
  }

  /// Samples the light direction and intensity for a surface centered at
  /// `(centerX, centerY)`.
  GlassLightSample sampleAt(double centerX, double centerY) {
    if (isPointerActive) {
      return computeActiveGlassLight(
        centerX: centerX,
        centerY: centerY,
        pointerX: _pointerX!,
        pointerY: _pointerY!,
      );
    }
    return GlassLightSample(angle: _ambientAngle, intensity: ambientIntensity);
  }
}

double _wrapAngle(double radians) {
  const twoPi = 2.0 * math.pi;
  var wrapped = radians % twoPi;
  if (wrapped > math.pi) wrapped -= twoPi;
  if (wrapped < -math.pi) wrapped += twoPi;
  return wrapped;
}
