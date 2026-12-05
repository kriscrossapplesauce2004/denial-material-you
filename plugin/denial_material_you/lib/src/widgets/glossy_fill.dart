import 'package:flutter/material.dart';

/// Tactile vertical specular gloss decoration for lit controls living inside a
/// liquid glass sheet (active Quick Settings split tiles, lit icon bubbles,
/// `ExpressivePlayButton`, selected list pills).
///
/// Paints:
/// - Base fill [color] clipped to [borderRadius]
/// - A faint top lift (`white @ 7% -> transparent @ 40%`)
/// - A `1 px` top sheen hairline (`white @ 26%`)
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

/// Paints a faint top lift and a `1 px` top sheen hairline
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

  // Faint top lift: white@7% -> transparent@40%. No dark base: it reads as plastic.
  final glossShader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.white.withValues(alpha: (0.07 * s).clamp(0.0, 1.0)),
      Colors.transparent,
    ],
    stops: const [0.0, 0.40],
  ).createShader(rect);
  canvas.drawRRect(rrect, Paint()..shader = glossShader);

  // 1 px top sheen hairline (white@26%), fading out by 18% height.
  final inner = rrect.deflate(0.5);
  final arcShader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.white.withValues(alpha: (0.26 * s).clamp(0.0, 1.0)),
      Colors.transparent,
    ],
    stops: const [0.0, 0.18],
  ).createShader(rect);
  canvas.drawRRect(
    inner,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = arcShader,
  );
}
