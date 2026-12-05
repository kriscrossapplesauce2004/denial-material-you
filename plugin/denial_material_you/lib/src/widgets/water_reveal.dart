import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../color/theme.dart';
import 'motion.dart';

/// Reveals [child] with a pouring water front synchronized to [progress] (or
/// the enclosing [BeadRevealScope] when omitted).
///
/// Nothing scales and no opacity layer is created: the child keeps its exact
/// layout and widget state while the liquid front runs from top center down.
class WaterReveal extends StatefulWidget {
  const WaterReveal({
    required this.child,
    this.progress,
    this.start = 0.25,
    this.span = 0.55,
    super.key,
  });

  final Widget child;
  final ValueListenable<double>? progress;
  final double start;
  final double span;

  @override
  State<WaterReveal> createState() => _WaterRevealState();
}

class _WaterRevealState extends State<WaterReveal> {
  ValueListenable<double>? _source;
  final _shape = _WaterRevealShape();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach(widget.progress ?? BeadRevealScope.maybeOf(context));
  }

  @override
  void didUpdateWidget(WaterReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    _attach(widget.progress ?? BeadRevealScope.maybeOf(context));
  }

  void _attach(ValueListenable<double>? next) {
    if (_source == next) {
      _sync();
      return;
    }
    _source?.removeListener(_sync);
    _source = next?..addListener(_sync);
    _sync();
  }

  void _sync() {
    final raw = _source?.value ?? 1.0;
    final amount = smoothstep(widget.start, widget.start + widget.span, raw);
    _shape.update(amount, raw);
  }

  @override
  void dispose() {
    _source?.removeListener(_sync);
    _shape.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shape,
      child: widget.child,
      builder: (context, child) {
        // One fixed tree shape: swapping wrappers when the reveal completes
        // would remount the child and throw away its state.
        final full = _shape.full;
        return Visibility(
          visible: _shape.amount > 0,
          maintainState: true,
          maintainAnimation: true,
          maintainSize: true,
          child: IgnorePointer(
            ignoring: !full && _shape.amount < 0.5,
            child: ClipPath(
              clipper: _WaterRevealClipper(_shape),
              clipBehavior: full ? Clip.none : Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _WaterRevealShape extends ChangeNotifier {
  static const double _landingWidth = 12;

  double amount = 1;
  double _phase = 1;

  bool get full => amount >= 0.999;

  void update(double nextAmount, double phase) {
    if ((nextAmount - amount).abs() < 0.0005 &&
        (phase - _phase).abs() < 0.0005) {
      return;
    }
    amount = nextAmount;
    _phase = phase;
    notifyListeners();
  }

  Path region(Size size) {
    if (full) return Path()..addRect(Offset.zero & size);
    if (amount <= 0) return Path();
    final w = size.width;
    final h = size.height;
    final lead = (w * 0.16).clamp(0.0, 20.0);
    final waves = (w / 76).clamp(1.0, 2.0);
    final spread =
        _landingWidth + (w - _landingWidth) * (1 - math.exp(-amount / 0.14));
    final left = (w - spread) / 2;
    final front = amount * (h + lead);
    final ripple = 2.4 * waves * (1 - amount);
    const steps = 12;

    final path = Path()
      ..moveTo(left, 0)
      ..lineTo(left + spread, 0);
    for (var i = steps; i >= 0; i--) {
      final t = i / steps;
      final x = left + spread * t;
      final centered = (t - 0.5) * 2;
      final y =
          front -
          lead * centered * centered +
          ripple * math.sin(t * w / 16 + _phase * 36);
      path.lineTo(x, y.clamp(0.0, h));
    }
    return path..close();
  }
}

class _WaterRevealClipper extends CustomClipper<Path> {
  _WaterRevealClipper(this.shape) : super(reclip: shape);

  final _WaterRevealShape shape;

  @override
  Path getClip(Size size) => shape.region(size);

  @override
  bool shouldReclip(_WaterRevealClipper old) => old.shape != shape;
}

/// A Quick Settings tile whose active primary colour fills smoothly on
/// [LiquidSprings.level] — either pouring up from the bottom like water
/// (`radial: false`, matching `.qc` compact icon pills) or blooming radially
/// from center (`radial: true`, matching `.qbig` hero Wi-Fi/BT tiles) — while
/// its corners tighten from [offRadius] to [onRadius] on
/// [LiquidSprings.stretch].
///
/// Zero opacity layers: uses clipped liquid fill over translucent glass tint.
class WaterFillSurface extends StatelessWidget {
  const WaterFillSurface({
    required this.active,
    required this.child,
    this.offRadius = 32,
    this.onRadius = 18,
    this.offColor,
    this.onColor,
    this.borderColor,
    this.radial = false,
    super.key,
  });

  final bool active;
  final Widget child;
  final double offRadius;
  final double onRadius;
  final Color? offColor;
  final Color? onColor;
  final Color? borderColor;

  /// When true, fills radially from center (for wide hero connection tiles);
  /// when false (default), pours upward from the bottom like water.
  final bool radial;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final bg = offColor ?? tokens.glassTileFill;
    final fill = onColor ?? scheme.primary;
    final rim =
        borderColor ??
        (active
            ? Colors.white.withValues(alpha: 0.22)
            : tokens.glassRimHairline.withValues(alpha: 0.6));

    return SpringValue(
      value: active ? onRadius : offRadius,
      spring: LiquidSprings.stretch,
      builder: (context, radius, content) {
        final r = BorderRadius.circular(radius.clamp(8.0, 36.0));
        return ClipRRect(
          borderRadius: r,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              border: Border.all(color: rim, width: 0.75),
            ),
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: bg)),
                Positioned.fill(
                  child: SpringValue(
                    value: active ? 1 : 0,
                    spring: LiquidSprings.level,
                    builder: (context, level, _) => CustomPaint(
                      painter: _TileWaterPainter(
                        level: level.clamp(0.0, 1.0),
                        color: fill,
                        radial: radial,
                      ),
                    ),
                  ),
                ),
                content!,
              ],
            ),
          ),
        );
      },
      child: child,
    );
  }
}

class _TileWaterPainter extends CustomPainter {
  _TileWaterPainter({
    required this.level,
    required this.color,
    required this.radial,
  });

  final double level;
  final Color color;
  final bool radial;

  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0.002) return;
    if (level >= 0.998) {
      canvas.drawRect(Offset.zero & size, Paint()..color = color);
      return;
    }
    if (radial) {
      final center = size.center(Offset.zero);
      final maxRadius =
          math.sqrt(size.width * size.width + size.height * size.height) * 0.55;
      canvas.drawCircle(center, maxRadius * level, Paint()..color = color);
      return;
    }
    final y = size.height * (1 - level);
    final bulge = math.sin(level * math.pi) * 10.0;
    final path = Path()
      ..moveTo(0, y)
      ..cubicTo(
        size.width * 0.3,
        y - bulge,
        size.width * 0.7,
        y - bulge,
        size.width,
        y,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TileWaterPainter old) =>
      old.level != level || old.color != color || old.radial != radial;
}
