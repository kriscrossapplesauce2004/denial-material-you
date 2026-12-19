/// Works out how an app icon should sit in a round disc, from its pixels.
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// How to draw one icon in a disc: the colour behind it, how much to scale it
/// (1 = the icon's canvas is as wide as the disc) and how far to move its
/// artwork to the middle, as a fraction of the canvas.
final class IconShape {
  const IconShape({
    required this.background,
    required this.scale,
    this.dx = 0,
    this.dy = 0,
    this.fills = false,
  });

  /// A glyph on a white disc, for icons that can't be read.
  static const fallback = IconShape(background: 0xFFFFFFFF, scale: 0.68);

  final int background;
  final double scale;
  final double dx, dy;

  /// The icon's artwork covers the disc from edge to edge.
  final bool fills;
}

/// Width of a lone glyph's artwork on its disc.
const _glyphSize = 0.64;

/// Reads the [size] × [size] premultiplied RGBA picture of an icon. Null when
/// it is (still) blank.
///
/// Icons that are a full square, rounded square or circle fill the disc, as
/// adaptive icons do on Googlebook. Any other outline sits on a white disc,
/// or a dark one when the glyph itself is nearly white.
IconShape? readIconShape(Uint8List rgba, int size) {
  int alpha(int x, int y) => rgba[(y * size + x) * 4 + 3];
  var left = size, top = size, right = -1, bottom = -1, opaque = 0;
  var luma = 0.0;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (alpha(x, y) < 128) continue;
      opaque++;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
      final i = (y * size + x) * 4;
      luma +=
          (0.2126 * rgba[i] + 0.7152 * rgba[i + 1] + 0.0722 * rgba[i + 2]) /
          255;
    }
  }
  if (opaque < size) return null;

  final w = right - left + 1, h = bottom - top + 1;
  final extent = math.max(w, h) / size;
  final dx = 0.5 - (left + right + 1) / 2 / size;
  final dy = 0.5 - (top + bottom + 1) / 2 / size;

  // A little inside each edge's middle: solid there means the outline is a
  // tile or a circle, not a glyph.
  final inset = math.max(1, (math.min(w, h) * 0.06).round());
  final cx = (left + right) ~/ 2, cy = (top + bottom) ~/ 2;
  final edges = [
    (cx, top + inset),
    (cx, bottom - inset),
    (left + inset, cy),
    (right - inset, cy),
  ];
  final solidEdges = edges.every((p) => alpha(p.$1, p.$2) > 230);
  final coverage = opaque / (w * h);
  final squareness = math.min(w, h) / math.max(w, h);
  if (solidEdges && coverage > 0.75 && squareness > 0.92) {
    var r = 0, g = 0, b = 0;
    for (final (x, y) in edges) {
      final i = (y * size + x) * 4;
      r += rgba[i];
      g += rgba[i + 1];
      b += rgba[i + 2];
    }
    return IconShape(
      fills: true,
      background: 0xFF000000 | (r ~/ 4) << 16 | (g ~/ 4) << 8 | (b ~/ 4),
      // The shorter side must reach across the disc too.
      scale: 1.02 / (math.min(w, h) / size),
      dx: dx,
      dy: dy,
    );
  }
  return IconShape(
    background: luma / opaque > 0.88 ? 0xFF202124 : 0xFFFFFFFF,
    scale: math.min(_glyphSize / extent, 1.3),
    dx: dx,
    dy: dy,
  );
}
