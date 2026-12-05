/// Pure-Dart geometry and wavefront maths for [ThemeRevealOverlay].
///
/// Kept free of Flutter imports so `maxCornerDistance` and `LiquidTuning.slideIn`
/// wavefront trajectories can be verified in pure-Dart unit tests.
library;

import 'dart:math' as math;

import 'liquid_physics.dart';

/// Width of the chromatic-dispersed refractive glass wavefront ring (`16 px`).
const double themeRevealWavefrontWidth = 16.0;

/// Distance from `(originX, originY)` to the farthest corner of a rectangle of
/// size `(width, height)` starting at `(0, 0)`.
double themeRevealMaxCornerDistance({
  required double width,
  required double height,
  required double originX,
  required double originY,
}) {
  final dx = math.max(originX.abs(), (width - originX).abs());
  final dy = math.max(originY.abs(), (height - originY).abs());
  return math.sqrt(dx * dx + dy * dy);
}

/// Pure-Dart spring state for a circular theme reveal wavefront.
final class ThemeRevealWavefront {
  ThemeRevealWavefront() : _progress = LiquidTuning.slideIn(0.0);

  final LiquidSpring _progress;
  bool _active = false;
  double _originX = 0.0;
  double _originY = 0.0;

  bool get active => _active;
  double get originX => _originX;
  double get originY => _originY;

  /// Current normalized wavefront progress (`0` at click origin, `1` past the
  /// farthest monitor corner; free to gently overshoot on `slideIn`).
  double get progress => _progress.value;

  /// Starts a new wavefront from `(originX, originY)`.
  void trigger({
    required double originX,
    required double originY,
    bool reduceMotion = false,
  }) {
    _originX = originX;
    _originY = originY;
    if (reduceMotion) {
      _progress.set(1.0);
      _active = false;
      return;
    }
    _progress
      ..set(0.0)
      ..target = 1.0;
    _active = true;
  }

  /// Advances the spring by [dt] seconds; returns `true` when resting.
  bool step(double dt) {
    if (!_active) return true;
    _progress.step(dt);
    if (_progress.resting(0.002)) {
      _progress.settle();
      _active = false;
      return true;
    }
    return false;
  }

  /// Current ring radius in logical pixels for a surface of size
  /// `(width, height)`.
  double radiusFor({required double width, required double height}) {
    final maxR =
        themeRevealMaxCornerDistance(
          width: width,
          height: height,
          originX: _originX,
          originY: _originY,
        ) +
        themeRevealWavefrontWidth;
    return math.max(0.0, _progress.value) * maxR;
  }

  /// Attenuation factor `[0, 1]` that tapers the wavefront cleanly as it exits
  /// past the farthest corner.
  double ringStrength() {
    if (!_active) return 0.0;
    final p = _progress.value.clamp(0.0, 1.0);
    return (1.0 - smoothstep(0.82, 1.0, p)).clamp(0.0, 1.0);
  }
}
