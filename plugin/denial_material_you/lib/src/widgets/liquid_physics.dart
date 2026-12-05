/// Pure-Dart spring physics implementing Denial's Liquid Motion recipe.
///
/// Kept free of Flutter imports so every spring constant, sub-step solver,
/// rubber-band curve, and slosh target can be verified in pure-Dart unit tests.
library;

import 'dart:math' as math;

/// A damped spring stepped with semi-implicit Euler in sub-steps of at most
/// `1/480` s so stiff springs stay unconditionally stable at any refresh rate.
/// Values are free to overshoot.
final class LiquidSpring {
  LiquidSpring(
    this.value, {
    required this.stiffness,
    required this.dampingRatio,
  }) : target = value;

  double value;
  double target;
  double velocity = 0;
  double stiffness;
  double dampingRatio;

  /// Maximum sub-step duration in seconds (`1/480` s).
  static const double maxSubStep = 1 / 480;

  /// Maximum frame delta accepted by [step] (`1/30` s).
  static const double maxFrameDt = 1 / 30;

  /// Jumps immediately to [next] with zero velocity.
  void set(double next) {
    value = next;
    target = next;
    velocity = 0;
  }

  /// Updates spring tuning without discarding current position or velocity.
  void tune(double stiffness, double dampingRatio) {
    this.stiffness = stiffness;
    this.dampingRatio = dampingRatio;
  }

  /// Adds an instantaneous impulse to [velocity].
  void kick(double deltaVelocity) {
    velocity += deltaVelocity;
  }

  /// Steps the spring forward by [dt] seconds (clamped to [maxFrameDt]).
  void step(double dt) {
    if (dt <= 0) return;
    final damping = 2 * dampingRatio * math.sqrt(stiffness);
    var remaining = dt > maxFrameDt ? maxFrameDt : dt;
    while (remaining > 0) {
      final h = remaining < maxSubStep ? remaining : maxSubStep;
      velocity += (-stiffness * (value - target) - damping * velocity) * h;
      value += velocity * h;
      remaining -= h;
    }
  }

  /// True once both displacement and velocity are within [tolerance].
  bool resting([double tolerance = 0.001]) =>
      (value - target).abs() < tolerance && velocity.abs() < tolerance * 10;

  /// Snaps to [target] with zero velocity (used at rest and for reduced motion).
  void settle() {
    value = target;
    velocity = 0;
  }
}

/// Smoothstep of [t] over `[a, b]`.
double smoothstep(double a, double b, double t) {
  if (b == a) return t >= b ? 1.0 : 0.0;
  final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Canonical spring tuning and liquid constants from Denial's Liquid Motion
/// specification.
abstract final class LiquidTuning {
  // Stiffness (k) and damping ratio (zeta) pairs.
  static const double slideInK = 520;
  static const double slideInZeta = 0.74;

  // Front-loaded and nearly critically damped: quick to get going, about 1%
  // overshoot, settled in roughly 250 ms. (230 / 0.6 started slowly and then
  // wobbled ~9% for 400 ms.)
  static const double growInK = 520;
  static const double growInZeta = 0.82;

  /// Starting velocity (progress per second) when opening from rest, so
  /// panels start fast instead of easing in.
  static const double growInKick = 5;

  static const double growOutK = 420;
  static const double growOutZeta = 1.0;

  static const double slideOutK = 150;
  static const double slideOutZeta = 1.0;

  static const double levelK = 300;
  static const double levelZeta = 0.80;

  static const double surfaceK = 340;
  static const double surfaceZeta = 0.20;

  static const double stretchK = 520;
  static const double stretchZeta = 0.42;

  static const double grabK = 620;
  static const double grabZeta = 0.82;

  static const double muteK = 420;
  static const double muteZeta = 0.90;

  static LiquidSpring slideIn([double initial = 0]) =>
      LiquidSpring(initial, stiffness: slideInK, dampingRatio: slideInZeta);

  static LiquidSpring growIn([double initial = 0]) =>
      LiquidSpring(initial, stiffness: growInK, dampingRatio: growInZeta);

  static LiquidSpring growOut([double initial = 0]) =>
      LiquidSpring(initial, stiffness: growOutK, dampingRatio: growOutZeta);

  static LiquidSpring slideOut([double initial = 0]) =>
      LiquidSpring(initial, stiffness: slideOutK, dampingRatio: slideOutZeta);

  static LiquidSpring level([double initial = 0]) =>
      LiquidSpring(initial, stiffness: levelK, dampingRatio: levelZeta);

  /// Surface slosh bulge in logical pixels (positive leads upward/forward).
  static LiquidSpring surface([double initial = 0]) =>
      LiquidSpring(initial, stiffness: surfaceK, dampingRatio: surfaceZeta);

  /// Squash and stretch displacement in logical pixels.
  static LiquidSpring stretch([double initial = 0]) =>
      LiquidSpring(initial, stiffness: stretchK, dampingRatio: stretchZeta);

  /// Widen-under-finger progress (`0` resting, `1` held).
  static LiquidSpring grab([double initial = 0]) =>
      LiquidSpring(initial, stiffness: grabK, dampingRatio: grabZeta);

  /// Mute strike-through and dimmed-fill transition (`0` unmuted, `1` muted).
  static LiquidSpring mute([double initial = 0]) =>
      LiquidSpring(initial, stiffness: muteK, dampingRatio: muteZeta);

  /// Stretch impulse for an ordinary step change, and a harder kick at range
  /// limits (in logical pixels per second).
  static const double stepKick = 240;
  static const double limitKick = 520;

  /// Starting bead width as a fraction of resting control width.
  static const double beadWidthFraction = 0.66;

  /// Width increase while a finger holds the control (+14%).
  static const double grabWidthFraction = 0.14;

  /// Width thinning per 10 px of stretch (-3%), capped at 4.5%.
  static double stretchWidthScale(double stretchPx) {
    final thin = ((stretchPx.abs() / 10.0) * 0.03).clamp(0.0, 0.045);
    return 1.0 - thin;
  }

  /// Surface bulge target in logical pixels for a level moving at
  /// [pixelsPerSecond], clamped to ±14 px.
  static double surfaceTarget(double pixelsPerSecond) =>
      (pixelsPerSecond * 0.05).clamp(-14.0, 14.0).toDouble();

  /// Tilt ripple amplitude riding on the surface bulge at [timeSeconds].
  static double surfaceRipple(double bulgePx, double timeSeconds) =>
      bulgePx.abs() * 0.4 * math.sin(timeSeconds * 26.0);

  /// Rubber-band stretch when pulling [pullPx] past a range boundary.
  static double rubberBand(double pullPx, {double reach = 28}) =>
      pullPx.sign * reach * (1 - 1 / (1 + pullPx.abs() / 60));

  /// Smooths touch velocity (0.6 previous + 0.4 new sample).
  static double fingerVelocity(double previous, double sample) =>
      previous * 0.6 + sample * 0.4;

  /// Velocity decay factor while the finger rests so the surface rings out.
  static double fingerDecay(double dt) => math.pow(0.02, dt).toDouble();

  /// Content reveal progress for a bead stretching into its resting shape
  /// (`smoothstep(0.55, 0.95, grow)`).
  static double contentReveal(double grow) => smoothstep(0.55, 0.95, grow);
}
