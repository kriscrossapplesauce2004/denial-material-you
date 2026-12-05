/// Pure-Dart physics & geometry helpers for Liquid Bead OSDs (`LIQUID_MOTION.md`).
library;

import 'dart:math' as math;

import '../widgets/liquid_physics.dart';

/// Supported desktop Liquid Bead OSD categories.
enum OsdKind {
  volume('Volume'),
  mic('Microphone'),
  brightness('Brightness'),
  keyboardBacklight('Keyboard light'),
  capsLock('Caps Lock'),
  numLock('Num Lock');

  const OsdKind(this.label);
  final String label;

  bool get isLockIndicator => this == capsLock || this == numLock;
}

/// Constants matching `LIQUID_MOTION.md` & ROADMAP §3.4 / §6.2.
abstract final class OsdMetrics {
  static const double capsuleWidth = 220.0;
  static const double capsuleHeight = 44.0;
  static const double beadSize = 44.0;
  static const double normalKickVelocity = 240.0;
  static const double boundaryKickVelocity = 520.0;
  static const Duration autoRetractDelay = Duration(milliseconds: 1500);

  /// Ray/arc count thresholds (`0.01 / 0.34 / 0.67`).
  static int rayCountForLevel(double level, {bool muted = false}) {
    if (muted || level < 0.01) return 0;
    if (level < 0.34) return 1;
    if (level < 0.67) return 2;
    return 3;
  }

  /// Computes stretch kick velocity (stronger at `0%` or `100%` range ends).
  static double stretchKickFor(double level, {bool atBoundary = false}) {
    if (atBoundary || level <= 0.005 || level >= 0.995) {
      return boundaryKickVelocity;
    }
    return normalKickVelocity;
  }

  /// Interpolates capsule width from round bead (`44 px`) to full (`220 px`).
  static double capsuleWidthFor(double grow) {
    final g = grow.clamp(0.0, 1.15);
    return math.max(beadSize, beadSize + (capsuleWidth - beadSize) * g);
  }
}

/// Pure-Dart spring state for one Liquid Bead OSD, stepped with semi-implicit
/// Euler (`LiquidSpring`) so tests can verify exact trajectories headless.
final class LiquidOsdPhysics {
  LiquidOsdPhysics({double initialLevel = 0.0})
    : grow = LiquidSpring(
        0.0,
        stiffness: LiquidTuning.growInK,
        dampingRatio: LiquidTuning.growInZeta,
      ),
      slide = LiquidSpring(
        0.0,
        stiffness: LiquidTuning.slideInK,
        dampingRatio: LiquidTuning.slideInZeta,
      ),
      level = LiquidSpring(
        initialLevel.clamp(0.0, 1.0),
        stiffness: LiquidTuning.levelK,
        dampingRatio: LiquidTuning.levelZeta,
      ),
      stretch = LiquidSpring(
        0.0,
        stiffness: LiquidTuning.stretchK,
        dampingRatio: LiquidTuning.stretchZeta,
      ),
      surface = LiquidSpring(
        0.0,
        stiffness: LiquidTuning.surfaceK,
        dampingRatio: LiquidTuning.surfaceZeta,
      );

  final LiquidSpring grow;
  final LiquidSpring slide;
  final LiquidSpring level;
  final LiquidSpring stretch;
  final LiquidSpring surface;

  List<LiquidSpring> get all => [grow, slide, level, stretch, surface];

  /// Retargets to a new OSD value while preserving velocity, kicking `stretch`
  /// and sloshing `surface`.
  void showValue(double nextLevel, {bool hitBoundary = false}) {
    final clamped = nextLevel.clamp(0.0, 1.0).toDouble();
    final delta = clamped - level.target;
    grow
      ..stiffness = LiquidTuning.growInK
      ..dampingRatio = LiquidTuning.growInZeta
      ..target = 1.0;
    slide
      ..stiffness = LiquidTuning.slideInK
      ..dampingRatio = LiquidTuning.slideInZeta
      ..target = 1.0;
    level.target = clamped;

    final kick = OsdMetrics.stretchKickFor(clamped, atBoundary: hitBoundary);
    final sign = delta == 0 ? 1.0 : delta.sign;
    // Scale px/s kick into normalized stretch impulse.
    stretch.kick((kick / OsdMetrics.capsuleWidth) * sign * 1.4);
    surface.kick(sign * (hitBoundary ? 10.0 : 6.0));
  }

  /// Retracts the capsule back into its round bead and slides away.
  void retract() {
    grow
      ..stiffness = LiquidTuning.growOutK
      ..dampingRatio = LiquidTuning.growOutZeta
      ..target = 0.0;
    slide
      ..stiffness = LiquidTuning.slideOutK
      ..dampingRatio = LiquidTuning.slideOutZeta
      ..target = 0.0;
  }

  /// Steps all springs by [dt] seconds and returns `true` when all are at rest.
  bool step(double dt) {
    var settled = true;
    for (final s in all) {
      s.step(dt);
      if (!s.resting()) settled = false;
    }
    return settled;
  }
}
