import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../color/theme.dart';
import 'glossy_fill.dart';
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

/// Computes the distance from [origin] to the farthest corner of [size].
double waterMaxCornerDistance(Size size, Offset origin) {
  final dx = math.max(origin.dx, size.width - origin.dx);
  final dy = math.max(origin.dy, size.height - origin.dy);
  return math.sqrt(dx * dx + dy * dy);
}

/// Builds the liquid fill path for [WaterFillSurface] at [level] in `[0, 1]`.
Path buildWaterFillPath({
  required Size size,
  required double level,
  required bool radial,
  Offset? origin,
}) {
  if (level <= 0.002 || size.isEmpty) return Path();
  if (level >= 0.998) return Path()..addRect(Offset.zero & size);
  if (radial || origin != null) {
    final center = origin ?? size.center(Offset.zero);
    final maxRadius = waterMaxCornerDistance(size, center);
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: maxRadius * level));
  }
  final y = size.height * (1 - level);
  final bulge = math.sin(level * math.pi) * 10.0;
  return Path()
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
}

/// A Quick Settings tile whose active primary colour fills smoothly on
/// [LiquidSprings.level] (`k=300, zeta=0.80`) — either flooding radially from
/// the exact tap/click [pressOrigin] `(x, y)` (captured automatically or passed
/// explicitly) or pouring upward from the bottom — while its corners tighten
/// from [offRadius] to [onRadius] on [LiquidSprings.stretch].
///
/// Zero opacity layers: paints tactile vertical gloss ([paintGlossyOverlay])
/// over the filled region and supports double-painted foreground text/icons
/// (`onSurface` outside the fill, `onPrimary` clipped to the moving fill path).
class WaterFillSurface extends StatefulWidget {
  const WaterFillSurface({
    required this.active,
    required this.child,
    this.activeChild,
    this.offRadius = 32,
    this.onRadius = 18,
    this.offColor,
    this.onColor,
    this.offForegroundColor,
    this.onForegroundColor,
    this.borderColor,
    this.radial = false,
    this.pressOrigin,
    this.glossy = true,
    this.doublePaintForeground = true,
    super.key,
  });

  final bool active;
  final Widget child;

  /// Optional alternate widget painted clipped to the active liquid fill path.
  /// When omitted and [doublePaintForeground] is true, [child] is painted twice
  /// with `onSurface` outside and `onPrimary` inside the fill path.
  final Widget? activeChild;

  final double offRadius;
  final double onRadius;
  final Color? offColor;
  final Color? onColor;
  final Color? offForegroundColor;
  final Color? onForegroundColor;
  final Color? borderColor;

  /// When true (or when [pressOrigin] is provided), floods radially as a circle
  /// expanding from [pressOrigin] (or the last local tap coordinate, falling
  /// back to center); when false, pours upward from the bottom like water.
  final bool radial;

  /// Optional explicit local tap/click `(x, y)` coordinate to flood from.
  final Offset? pressOrigin;

  /// Paint Denial's tactile vertical gloss overlay over the active fill.
  final bool glossy;

  /// Paint foreground text/icons twice: `onSurface` over the inactive track
  /// and `onPrimary` clipped to the live liquid fill path.
  final bool doublePaintForeground;

  @override
  State<WaterFillSurface> createState() => _WaterFillSurfaceState();
}

class _WaterFillSurfaceState extends State<WaterFillSurface> {
  Offset? _lastTapOrigin;

  Offset? get _effectiveOrigin =>
      widget.pressOrigin ?? (widget.radial ? _lastTapOrigin : null);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = MaterialYouTokens.of(context);
    final bg = widget.offColor ?? tokens.glassTileFill;
    final fill = widget.onColor ?? scheme.primary;
    final offFg = widget.offForegroundColor ?? scheme.onSurface;
    final onFg = widget.onForegroundColor ?? scheme.onPrimary;
    final rim =
        widget.borderColor ??
        (widget.active
            ? Colors.white.withValues(alpha: 0.22)
            : tokens.glassRimHairline.withValues(alpha: 0.6));
    final useRadial = widget.radial || widget.pressOrigin != null;

    Widget buildStyledForeground(Widget content, Color color) =>
        DefaultTextStyle.merge(
          style: TextStyle(color: color),
          child: IconTheme.merge(
            data: IconThemeData(color: color),
            child: content,
          ),
        );

    final Widget baseForeground = widget.doublePaintForeground
        ? buildStyledForeground(widget.child, offFg)
        : widget.child;

    final Widget filledForeground = IgnorePointer(
      child: ExcludeSemantics(
        child: buildStyledForeground(widget.activeChild ?? widget.child, onFg),
      ),
    );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _lastTapOrigin = event.localPosition;
      },
      child: SpringValue(
        value: widget.active ? widget.onRadius : widget.offRadius,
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
              child: SpringValue(
                value: widget.active ? 1 : 0,
                spring: LiquidSprings.level,
                builder: (context, rawLevel, _) {
                  final level = rawLevel.clamp(0.0, 1.0);
                  final origin = _effectiveOrigin;
                  final showDoublePaint =
                      (widget.doublePaintForeground ||
                          widget.activeChild != null) &&
                      level > 0.002;
                  return Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: bg)),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _TileWaterPainter(
                            level: level,
                            color: fill,
                            radial: useRadial,
                            origin: origin,
                            borderRadius: r,
                            glossy: widget.glossy,
                          ),
                        ),
                      ),
                      content!,
                      if (showDoublePaint)
                        Positioned.fill(
                          child: ClipPath(
                            clipper: _TileWaterClipper(
                              level: level,
                              radial: useRadial,
                              origin: origin,
                            ),
                            clipBehavior: level >= 0.998
                                ? Clip.none
                                : Clip.antiAlias,
                            child: filledForeground,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          );
        },
        child: baseForeground,
      ),
    );
  }
}

class _TileWaterClipper extends CustomClipper<Path> {
  _TileWaterClipper({
    required this.level,
    required this.radial,
    required this.origin,
  });

  final double level;
  final bool radial;
  final Offset? origin;

  @override
  Path getClip(Size size) => buildWaterFillPath(
    size: size,
    level: level,
    radial: radial,
    origin: origin,
  );

  @override
  bool shouldReclip(_TileWaterClipper old) =>
      old.level != level || old.radial != radial || old.origin != origin;
}

class _TileWaterPainter extends CustomPainter {
  _TileWaterPainter({
    required this.level,
    required this.color,
    required this.radial,
    required this.origin,
    required this.borderRadius,
    required this.glossy,
  });

  final double level;
  final Color color;
  final bool radial;
  final Offset? origin;
  final BorderRadius borderRadius;
  final bool glossy;

  @override
  void paint(Canvas canvas, Size size) {
    if (level <= 0.002 || size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);
    final path = buildWaterFillPath(
      size: size,
      level: level,
      radial: radial,
      origin: origin,
    );
    canvas.drawPath(path, Paint()..color = color);
    if (glossy) {
      canvas.save();
      canvas.clipPath(path);
      paintGlossyOverlay(canvas, rect, rrect);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TileWaterPainter old) =>
      old.level != level ||
      old.color != color ||
      old.radial != radial ||
      old.origin != origin ||
      old.borderRadius != borderRadius ||
      old.glossy != glossy;
}
