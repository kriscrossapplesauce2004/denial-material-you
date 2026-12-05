import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_new_shapes/material_new_shapes.dart';

import 'motion.dart';

/// Expressive Material 3 shapes backed by `material_new_shapes`
/// (`MaterialShapes`), ready for app icons, unread Hub avatars, badges, empty
/// states, and velocity-preserving spring shape morphing.
enum ExpressiveShape {
  circle,
  square,
  squircle,
  pill,
  cookie9,
  cookie12,
  clover,
  sunny,
  flower;

  static final RoundedPolygon _squirclePolygon = RoundedPolygon.rectangle(
    rounding: const CornerRounding(radius: 0.34, smoothing: 0.6),
  ).normalized();

  RoundedPolygon get polygon => switch (this) {
    ExpressiveShape.circle => MaterialShapes.circle,
    ExpressiveShape.square => MaterialShapes.square,
    ExpressiveShape.squircle => _squirclePolygon,
    ExpressiveShape.pill => MaterialShapes.pill,
    ExpressiveShape.cookie9 => MaterialShapes.cookie9Sided,
    ExpressiveShape.cookie12 => MaterialShapes.cookie12Sided,
    ExpressiveShape.clover => MaterialShapes.clover4Leaf,
    ExpressiveShape.sunny => MaterialShapes.sunny,
    ExpressiveShape.flower => MaterialShapes.flower,
  };
}

/// Scales a normalized `[0, 1] x [0, 1]` polygon path onto [size].
Path _scalePathToSize(Path normalized, Size size) {
  final m = Matrix4.diagonal3Values(size.width, size.height, 1);
  return normalized.transform(m.storage);
}

/// Clips a widget into any [ExpressiveShape].
class ExpressiveShapeClipper extends CustomClipper<Path> {
  const ExpressiveShapeClipper(this.shape);

  final ExpressiveShape shape;

  @override
  Path getClip(Size size) => _scalePathToSize(shape.polygon.toPath(), size);

  @override
  bool shouldReclip(ExpressiveShapeClipper oldClipper) =>
      oldClipper.shape != shape;
}

/// Clips and paints a background in [shape], morphing smoothly on
/// [LiquidSprings.stretch] whenever [shape] changes (for example, an unread
/// notification avatar morphing from [ExpressiveShape.cookie9] into
/// [ExpressiveShape.circle] when read).
class ExpressiveShapeBox extends StatefulWidget {
  const ExpressiveShapeBox({
    required this.shape,
    required this.child,
    this.size,
    this.color,
    this.gradient,
    this.hoverTilt = false,
    super.key,
  });

  final ExpressiveShape shape;
  final Widget child;
  final double? size;
  final Color? color;
  final Gradient? gradient;

  /// Playful `-6 deg` spring tilt and gentle lift on pointer hover (matching
  /// `converge.html` app icon tiles).
  final bool hoverTilt;

  @override
  State<ExpressiveShapeBox> createState() => _ExpressiveShapeBoxState();
}

class _ExpressiveShapeBoxState extends State<ExpressiveShapeBox>
    with SingleTickerProviderStateMixin {
  late ExpressiveShape _from = widget.shape;
  late ExpressiveShape _to = widget.shape;
  Morph? _morph;
  int _morphEpoch = 0;
  bool _hovered = false;

  @override
  void didUpdateWidget(ExpressiveShapeBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shape != widget.shape) {
      _from = oldWidget.shape;
      _to = widget.shape;
      _morph = Morph(_from.polygon, _to.polygon);
      _morphEpoch++;
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget inner = widget.child;
    if (widget.gradient != null) {
      inner = DecoratedBox(
        decoration: BoxDecoration(gradient: widget.gradient),
        child: inner,
      );
    } else if (widget.color != null) {
      inner = ColoredBox(color: widget.color!, child: inner);
    }
    if (widget.size != null) {
      inner = SizedBox.square(dimension: widget.size, child: inner);
    }

    final morph = _morph;
    Widget clipped;
    if (morph == null) {
      clipped = ClipPath(
        clipper: ExpressiveShapeClipper(widget.shape),
        child: inner,
      );
    } else {
      clipped = SpringValue(
        key: ValueKey(_morphEpoch),
        from: 0,
        value: 1,
        spring: LiquidSprings.stretch,
        child: inner,
        builder: (context, t, child) {
          final clamped = t.clamp(0.0, 1.0);
          return ClipPath(
            clipper: _MorphClipper(morph: morph, progress: clamped),
            child: child,
          );
        },
      );
    }

    if (!widget.hoverTilt) return clipped;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SpringValue(
        value: _hovered ? 1.0 : 0.0,
        spring: LiquidSprings.stretch,
        child: clipped,
        builder: (context, t, child) {
          final angle = -6 * math.pi / 180 * t;
          final scale = 1.0 + 0.04 * t;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..rotateZ(angle)
              ..scaleByDouble(scale, scale, 1.0, 1.0),
            child: child,
          );
        },
      ),
    );
  }
}

class _MorphClipper extends CustomClipper<Path> {
  const _MorphClipper({required this.morph, required this.progress});

  final Morph morph;
  final double progress;

  @override
  Path getClip(Size size) =>
      _scalePathToSize(morph.toPath(progress: progress), size);

  @override
  bool shouldReclip(_MorphClipper oldClipper) =>
      oldClipper.morph != morph || oldClipper.progress != progress;
}
