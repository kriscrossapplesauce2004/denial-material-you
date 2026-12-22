import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Material 3 Expressive's springs. What moves or changes shape overshoots a
/// little; what changes colour does not.
abstract final class GoogleSprings {
  static final SpringDescription fast = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 800,
    ratio: 0.6,
  );
  static final SpringDescription standard = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 380,
    ratio: 0.72,
  );
}

/// A value on a spring that keeps its speed when its target changes.
class GoogleSpring extends StatefulWidget {
  const GoogleSpring({
    required this.value,
    required this.builder,
    this.spring,
    this.child,
    super.key,
  });

  final double value;
  final SpringDescription? spring;
  final ValueWidgetBuilder<double> builder;
  final Widget? child;

  @override
  State<GoogleSpring> createState() => _GoogleSpringState();
}

class _GoogleSpringState extends State<GoogleSpring>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController.unbounded(
    vsync: this,
    value: widget.value,
  );

  @override
  void didUpdateWidget(GoogleSpring oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      springControllerTo(
        _motion,
        widget.value,
        widget.spring ?? GoogleSprings.fast,
        still: MediaQuery.disableAnimationsOf(context),
      );
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (context, child) => widget.builder(context, _motion.value, child),
    child: widget.child,
  );
}

/// Springs an unbounded [controller] to [target], or jumps there when
/// [still].
void springControllerTo(
  AnimationController controller,
  double target,
  SpringDescription spring, {
  required bool still,
}) {
  if (still) {
    controller.value = target;
    return;
  }
  controller.animateWith(
    SpringSimulation(
      spring,
      controller.value,
      target,
      controller.isAnimating ? controller.velocity : 0,
      snapToEnd: true,
    ),
  );
}

/// A solid surface whose corners spring between shapes while its colour
/// fades.
class GoogleSurface extends StatelessWidget {
  const GoogleSurface({
    required this.color,
    required this.radius,
    required this.child,
    this.width,
    this.height,
    this.outline,
    super.key,
  });

  final Color color;
  final double radius;
  final double? width;
  final double? height;
  final Color? outline;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: color),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150),
    child: child,
    builder: (context, color, child) => GoogleSpring(
      value: radius,
      child: child,
      builder: (context, radius, child) {
        final corners = BorderRadius.circular(math.max(0, radius));
        return Container(
          width: width,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: corners),
          foregroundDecoration: outline == null
              ? null
              : BoxDecoration(
                  border: Border.all(color: outline!, width: 2),
                  borderRadius: corners,
                ),
          child: child,
        );
      },
    ),
  );
}
