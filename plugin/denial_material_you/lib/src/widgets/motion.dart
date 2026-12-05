import 'dart:math' as math;

import 'package:denial_flutter_sdk/motion.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'liquid_physics.dart';

export 'liquid_physics.dart' show LiquidSpring, LiquidTuning, smoothstep;

/// Springs from Denial's Liquid Motion table and SDK spring presets, expressed
/// as Flutter [SpringDescription]s for [springTo].
abstract final class LiquidSprings {
  static SpringDescription of(double k, double zeta) => SpringDescription(
    mass: 1,
    stiffness: k,
    damping: 2 * zeta * math.sqrt(k),
  );

  /// Bead to resting shape, about 1% overshoot (`k = 520, zeta = 0.82`).
  /// Openers add [growInKick] so the motion starts fast instead of easing in.
  static final growIn = of(LiquidTuning.growInK, LiquidTuning.growInZeta);

  /// Starting velocity (progress per second) for opening from rest.
  static const double growInKick = LiquidTuning.growInKick;

  /// Resting shape back into bead, quickly (`k = 420, zeta = 1.0`).
  static final growOut = of(LiquidTuning.growOutK, LiquidTuning.growOutZeta);

  /// Slower than [growOut] so the bead forms before sliding away (`k = 150, zeta = 1.0`).
  static final slideOut = of(LiquidTuning.slideOutK, LiquidTuning.slideOutZeta);

  /// Value pour (`k = 300, zeta = 0.8`).
  static final level = of(LiquidTuning.levelK, LiquidTuning.levelZeta);

  /// Liquid surface slosh (`k = 340, zeta = 0.2`).
  static final surface = of(LiquidTuning.surfaceK, LiquidTuning.surfaceZeta);

  /// Squash and stretch on input (`k = 520, zeta = 0.42`).
  static final stretch = of(LiquidTuning.stretchK, LiquidTuning.stretchZeta);

  /// Widen under finger or pointer (`k = 620, zeta = 0.82`).
  static final grab = of(LiquidTuning.grabK, LiquidTuning.grabZeta);

  /// Mute strike-through and dimmed fill (`k = 420, zeta = 0.9`).
  static final mute = of(LiquidTuning.muteK, LiquidTuning.muteZeta);

  /// Things sliding into place (`k = 520, zeta = 0.74`).
  static final slide = of(LiquidTuning.slideInK, LiquidTuning.slideInZeta);

  /// Layout motion the Liquid Motion table does not cover: sections expanding,
  /// panels resizing, pages changing. The mockup's standard spring
  /// (`k = 560, zeta = 0.84`): settles fast with only a hint of overshoot, so
  /// content never wobbles while it is being read.
  static final layout = of(560, 0.84);

  /// SDK layer-sized transition spring (`k = 360, d = 36`).
  static const SpringDescription gentle = Motion.gentle;

  /// SDK responsive control spring (`k = 520, d = 44`).
  static const SpringDescription snappy = Motion.snappy;

  /// SDK slightly springy return (`k = 460, d = 34`).
  static const SpringDescription bouncy = Motion.bouncy;

  /// SDK critically damped return into icon (`k = 380, d = 39`).
  static const SpringDescription iconReturn = Motion.iconReturn;
}

/// Owns a set of [LiquidSpring]s and one [Ticker] that starts on any event and
/// stops itself the frame every spring rests.
///
/// Painters take this controller as their `repaint:` listenable so per-frame
/// spring motion never rebuilds widgets or touches Riverpod state.
abstract class LiquidMotionController extends ChangeNotifier {
  LiquidMotionController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration? _last;
  bool _disposed = false;

  /// Every spring owned by this controller, settled together on reduced motion.
  List<LiquidSpring> get springs;

  /// Advances all springs by [dt] seconds and returns `true` when at rest.
  bool advance(double dt);

  /// Called once every spring comes to rest.
  void onRested() {}

  /// Starts stepping, or settles immediately when [reduceMotion] is true.
  void kick({required bool reduceMotion}) {
    if (_disposed) return;
    if (reduceMotion) {
      for (final spring in springs) {
        spring.settle();
      }
      notifyListeners();
      onRested();
      return;
    }
    if (!_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    if (_disposed) return;
    final last = _last;
    _last = elapsed;
    final dt = last == null
        ? 1 / 120
        : ((elapsed - last).inMicroseconds / 1e6).clamp(
            0.0,
            LiquidSpring.maxFrameDt,
          );
    final resting = advance(dt);
    if (resting) {
      for (final spring in springs) {
        spring.settle();
      }
      _ticker.stop();
    }
    notifyListeners();
    if (resting) onRested();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}

/// Publishes a parent bead's `grow` animation (`0` bead, `1` resting shape) so
/// descendant controls (`WaterReveal`, `LiquidSlider`) pour in as the bead
/// opens without running separate timers or opacity layers.
class BeadRevealScope extends InheritedWidget {
  const BeadRevealScope({required this.grow, required super.child, super.key});

  final ValueListenable<double> grow;

  static ValueListenable<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BeadRevealScope>()?.grow;

  @override
  bool updateShouldNotify(BeadRevealScope oldWidget) => oldWidget.grow != grow;
}

/// Animates a number towards [value] on a spring. A new target keeps the
/// current velocity, so quick changes blend into one motion.
class SpringValue extends StatefulWidget {
  const SpringValue({
    required this.value,
    required this.builder,
    this.spring,
    this.from,
    this.tolerance,
    this.child,
    super.key,
  });

  final double value;

  /// Where a newly mounted value starts; null starts at [value].
  final double? from;
  final SpringDescription? spring;
  final Tolerance? tolerance;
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
      spring: widget.spring ?? LiquidSprings.layout,
      tolerance:
          widget.tolerance ?? const Tolerance(distance: 0.001, velocity: 0.01),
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
  const Squash({
    required this.child,
    this.enabled = true,
    this.scaleX = 0.08,
    this.scaleY = 0.12,
    this.kick = 6,
    super.key,
  });

  final Widget child;
  final bool enabled;
  final double scaleX;
  final double scaleY;
  final double kick;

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
      onPointerDown: (_) => _to(1, kick: widget.kick),
      onPointerUp: (_) => _to(0),
      onPointerCancel: (_) => _to(0),
      child: AnimatedBuilder(
        animation: _c,
        child: widget.child,
        // Always keep the same Transform mounted, even at rest, so the child's
        // gesture recognizer is never remounted mid-press.
        builder: (context, child) {
          final v = _c.value;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(
              1 + widget.scaleX * v,
              1 - widget.scaleY * v,
              1,
            ),
            child: child,
          );
        },
      ),
    );
  }
}

/// Resizes smoothly to match its child's height on a real velocity-preserving
/// spring (no duration curve, no opacity fade).
///
/// Ideal for flyouts switching between Quick Settings detail pages or inline
/// reply composers opening inside a notification card.
class SpringHeight extends StatefulWidget {
  const SpringHeight({
    required this.child,
    this.spring,
    this.alignment = Alignment.topCenter,
    this.animateOn,
    super.key,
  });

  final Widget child;
  final SpringDescription? spring;
  final Alignment alignment;

  /// When set, only a change of this value springs the height; any other
  /// height change (an inner section animating on its own spring) is followed
  /// exactly. Stops an outer spring chasing an inner one, which jitters.
  final Object? animateOn;

  @override
  State<SpringHeight> createState() => _SpringHeightState();
}

class _SpringHeightState extends State<SpringHeight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _height = AnimationController.unbounded(
    vsync: this,
  );
  Object? _lastAnimateOn;
  var _primed = false;

  /// Called from layout when the child's natural height changes. Returns
  /// whether the box springs from [from] (true) or follows the child at once.
  bool _onNaturalHeight(double from, double to) {
    final trigger = widget.animateOn;
    final triggered = !_primed || trigger == null || trigger != _lastAnimateOn;
    _primed = true;
    _lastAnimateOn = trigger;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // Already springing: keep going toward the new height.
    if (reduce || (!triggered && !_height.isAnimating)) {
      _height.stop();
      return false;
    }
    if (!_height.isAnimating) _height.value = from;
    springTo(
      _height,
      to,
      velocity: _height.velocity,
      spring: widget.spring ?? LiquidSprings.layout,
      tolerance: Motion.pixelTolerance,
      telemetryLabel: 'material_you_spring_height',
    );
    return true;
  }

  @override
  void didUpdateWidget(SpringHeight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_primed) _lastAnimateOn = widget.animateOn;
  }

  @override
  void initState() {
    super.initState();
    _lastAnimateOn = widget.animateOn;
  }

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SpringHeightBox(
    height: _height,
    alignment: widget.alignment,
    onNaturalHeight: _onNaturalHeight,
    child: widget.child,
  );
}

/// Measures the child and picks its own height in the same layout pass, so
/// there is never a frame where the box shows the child's new height before
/// the spring takes over (that one-frame flash read as a glitch).
class _SpringHeightBox extends SingleChildRenderObjectWidget {
  const _SpringHeightBox({
    required this.height,
    required this.alignment,
    required this.onNaturalHeight,
    required super.child,
  });

  final AnimationController height;
  final Alignment alignment;
  final bool Function(double from, double to) onNaturalHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSpringHeight(height, alignment, onNaturalHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSpringHeight renderObject,
  ) {
    renderObject
      ..height = height
      ..alignment = alignment
      ..onNaturalHeight = onNaturalHeight;
  }
}

class _RenderSpringHeight extends RenderProxyBox {
  _RenderSpringHeight(this._height, this.alignment, this.onNaturalHeight);

  AnimationController _height;
  Alignment alignment;
  bool Function(double from, double to) onNaturalHeight;
  double? _natural;
  double? _shown;
  bool _animating = false;
  bool _inLayout = false;

  set height(AnimationController value) {
    if (identical(value, _height)) return;
    if (attached) _height.removeListener(_tick);
    _height = value;
    if (attached) _height.addListener(_tick);
  }

  void _tick() {
    if (!_inLayout && _animating) markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _height.addListener(_tick);
  }

  @override
  void detach() {
    _height.removeListener(_tick);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    _inLayout = true;
    try {
      child.layout(
        constraints.copyWith(minHeight: 0, maxHeight: double.infinity),
        parentUsesSize: true,
      );
      final natural = child.size.height;
      final previous = _natural;
      final shownBefore = _shown;
      if (previous != null &&
          shownBefore != null &&
          (natural - previous).abs() >= 0.25) {
        _animating = onNaturalHeight(shownBefore, natural);
      }
      _natural = natural;
      double h = natural;
      if (_animating) {
        if (_height.isAnimating) {
          h = math.max(0.0, _height.value);
        } else {
          _animating = false;
        }
      }
      size = constraints.constrain(Size(child.size.width, h));
      _shown = size.height;
    } finally {
      _inLayout = false;
    }
  }

  bool get _clips => child != null && size.height < child!.size.height - 0.25;

  Offset get _childOffset {
    final extra = size.height - child!.size.height;
    return Offset(0, (alignment.y + 1) / 2 * extra);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (!_clips) {
      context.paintChild(child, offset + _childOffset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      (context, o) => context.paintChild(child, o + _childOffset),
      oldLayer: _clip.layer,
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null || !(Offset.zero & size).contains(position)) {
      return false;
    }
    return result.addWithPaintOffset(
      offset: _childOffset,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final o = _childOffset;
    transform.translateByDouble(o.dx, o.dy, 0, 1);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// A spring sampled as a [Curve], kept for Flutter widgets that only accept a
/// `Curve` parameter. Prefer [SpringValue] or [SpringHeight] for new shell
/// motion so velocity carries cleanly across interruptions.
class SpringCurve extends Curve {
  SpringCurve(SpringDescription spring, {this.seconds = 0.6})
    : _sim = SpringSimulation(spring, 0, 1, 0);

  final double seconds;
  final SpringSimulation _sim;

  Duration get duration => Duration(milliseconds: (seconds * 1000).round());

  @override
  double transformInternal(double t) => _sim.x(t * seconds);
}
