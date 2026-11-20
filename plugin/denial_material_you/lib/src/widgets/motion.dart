import 'dart:math' as math;

import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/physics.dart';

/// Springs from Denial's LIQUID_MOTION table, as stiffness and damping ratio.
abstract final class LiquidSprings {
  static SpringDescription of(double k, double zeta) => SpringDescription(
    mass: 1,
    stiffness: k,
    damping: 2 * zeta * math.sqrt(k),
  );

  /// Bead to shape, about 10% overshoot.
  static final growIn = of(230, 0.6);

  /// Shape back to bead, quickly.
  static final growOut = of(420, 1);

  /// The pour of a value.
  static final level = of(300, 0.8);

  /// Squash and stretch.
  static final stretch = of(520, 0.42);

  /// Widen under the finger or pointer.
  static final grab = of(620, 0.82);

  /// Things sliding sideways into a new place.
  static final slide = of(520, 0.74);
}

/// Smoothstep of [t] over [a]..[b]: how contents appear once a shape formed.
double smoothstep(double a, double b, double t) {
  final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
  return x * x * (3 - 2 * x);
}

/// Animates a number towards [value] on a spring. A new target keeps the
/// current velocity, so quick changes blend into one motion.
class SpringValue extends StatefulWidget {
  const SpringValue({
    required this.value,
    required this.builder,
    this.spring,
    this.from,
    this.child,
    super.key,
  });

  final double value;

  /// Where a newly mounted value starts; null starts at [value].
  final double? from;
  final SpringDescription? spring;
  final Widget? child;
  final Widget Function(BuildContext context, double value, Widget? child)
  builder;

  @override
  State<SpringValue> createState() => _SpringValueState();
}

class _SpringValueState extends State<SpringValue>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.from ?? widget.value,
  );

  @override
  void initState() {
    super.initState();
    if (widget.from != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _go();
      });
    }
  }

  void _go() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = widget.value;
      return;
    }
    springTo(
      _c,
      widget.value,
      velocity: _c.velocity,
      spring: widget.spring ?? LiquidSprings.slide,
      tolerance: const Tolerance(distance: 0.001, velocity: 0.01),
      telemetryLabel: 'material_you_spring',
    );
  }

  @override
  void didUpdateWidget(SpringValue oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _go();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => widget.builder(context, _c.value, child),
    child: widget.child,
  );
}

/// Squashes its child on press and lets it ring back: Denial's "every input
/// tugs the body". The hit area never moves; only the paint does.
class Squash extends StatefulWidget {
  const Squash({required this.child, this.enabled = true, super.key});

  final Widget child;
  final bool enabled;

  @override
  State<Squash> createState() => _SquashState();
}

class _SquashState extends State<Squash> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
  );

  void _to(double target, {double kick = 0}) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    springTo(
      _c,
      target,
      velocity: _c.velocity + kick,
      spring: LiquidSprings.stretch,
      tolerance: const Tolerance(distance: 0.002, velocity: 0.02),
      telemetryLabel: 'material_you_squash',
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _to(1, kick: 6),
      onPointerUp: (_) => _to(0),
      onPointerCancel: (_) => _to(0),
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        // Always the same Transform, even at rest: swapping between a bare
        // child and a Transform remounts the button mid-press and kills the
        // tap, so clicks only landed if you held until the spring settled.
        builder: (context, child) {
          final v = _c.value;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(1 + 0.08 * v, 1 - 0.12 * v, 1),
            child: child,
          );
        },
      ),
    );
  }
}

/// A spring sampled as a curve, for Flutter widgets that only take a curve
/// (AnimatedSize). It settles inside [seconds]; use that as the duration.
class SpringCurve extends Curve {
  SpringCurve(SpringDescription spring, {this.seconds = 0.6})
    : _sim = SpringSimulation(spring, 0, 1, 0);

  final double seconds;
  final SpringSimulation _sim;

  Duration get duration => Duration(milliseconds: (seconds * 1000).round());

  @override
  double transformInternal(double t) => _sim.x(t * seconds);
}
