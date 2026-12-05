import 'package:flutter/material.dart';

/// Tactile vertical specular gloss decoration for lit controls living inside a
/// liquid glass sheet (active Quick Settings split tiles, lit icon bubbles,
/// `ExpressivePlayButton`, selected list pills).
///
/// Paints:
/// - Base fill [color] clipped to [borderRadius]
/// - Vertical highlight overlay (`white @ 24% -> transparent @ 46% -> black @ 8%`)
/// - `1 px` `white @ 50%` top inner arc
/// - Subtle `1 px` bottom inner shade
class GlossyFillDecoration extends Decoration {
  const GlossyFillDecoration({
    required this.color,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.borderColor,
    this.borderWidth = 0.75,
    this.glossStrength = 1.0,
  });

  final Color color;
  final BorderRadius borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final double glossStrength;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _GlossyFillPainter(this);

  @override
  bool operator ==(Object other) =>
      other is GlossyFillDecoration &&
      other.color == color &&
      other.borderRadius == borderRadius &&
      other.borderColor == borderColor &&
      other.borderWidth == borderWidth &&
      other.glossStrength == glossStrength;

  @override
  int get hashCode =>
      Object.hash(color, borderRadius, borderColor, borderWidth, glossStrength);
}

class _GlossyFillPainter extends BoxPainter {
  _GlossyFillPainter(this.decoration);

  final GlossyFillDecoration decoration;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size;
    if (size == null || size.isEmpty) return;
    final rect = offset & size;
    final rrect = decoration.borderRadius.toRRect(rect);
    final strength = decoration.glossStrength.clamp(0.0, 1.5);

    // 1. Base solid/tinted fill.
    canvas.drawRRect(rrect, Paint()..color = decoration.color);

    if (strength > 0) {
      paintGlossyOverlay(canvas, rect, rrect, strength: strength);
    }

    // Optional outer hairline border.
    final borderColor = decoration.borderColor;
    if (borderColor != null && decoration.borderWidth > 0) {
      canvas.drawRRect(
        rrect.deflate(decoration.borderWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = decoration.borderWidth
          ..color = borderColor,
      );
    }
  }
}

/// Paints Denial's tactile vertical gloss + `1 px` `white @ 50%` top inner arc
/// inside an already-filled [rrect]. Reusable by both [GlossyFillDecoration]
/// and `WaterFillSurface`'s active liquid fill.
void paintGlossyOverlay(
  Canvas canvas,
  Rect rect,
  RRect rrect, {
  double strength = 1.0,
}) {
  final s = strength.clamp(0.0, 1.5);
  if (s <= 0 || rect.isEmpty) return;

  // Vertical highlight overlay: white@24% -> transparent@46% -> black@8%.
  final glossShader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.white.withValues(alpha: (0.24 * s).clamp(0.0, 1.0)),
      Colors.transparent,
      Colors.black.withValues(alpha: (0.08 * s).clamp(0.0, 1.0)),
    ],
    stops: const [0.0, 0.46, 1.0],
  ).createShader(rect);
  canvas.drawRRect(rrect, Paint()..shader = glossShader);

  // 1 px white@50% top inner arc + subtle bottom inner shade.
  final inner = rrect.deflate(0.5);
  final arcShader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.white.withValues(alpha: (0.50 * s).clamp(0.0, 1.0)),
      Colors.white.withValues(alpha: (0.14 * s).clamp(0.0, 1.0)),
      Colors.transparent,
      Colors.black.withValues(alpha: (0.12 * s).clamp(0.0, 1.0)),
    ],
    stops: const [0.0, 0.22, 0.72, 1.0],
  ).createShader(rect);
  canvas.drawRRect(
    inner,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = arcShader,
  );
}
