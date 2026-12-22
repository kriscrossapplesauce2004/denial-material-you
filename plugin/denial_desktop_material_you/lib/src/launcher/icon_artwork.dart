import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable;

/// How an app's artwork sits inside the shape all icons share, worked out
/// from its pixels.
@immutable
class IconSeat {
  const IconSeat({
    required this.background,
    required this.scale,
    this.dx = 0,
    this.dy = 0,
    this.fills = false,
  });

  /// Artwork nobody can read, such as a blank picture: small on white.
  static const fallback = IconSeat(background: white, scale: 0.62);

  static const int white = 0xFFFFFFFF;
  static const int dark = 0xFF202124;

  /// The colour behind the artwork.
  final int background;

  /// The artwork's canvas relative to the icon.
  final double scale;

  /// Moves the artwork's middle to the icon's, as a fraction of the canvas.
  final double dx, dy;

  /// The artwork reaches the shape's edge; otherwise it rests on a plate.
  final bool fills;
}

/// Reads the [size] x [size] straight or premultiplied RGBA picture of an
/// icon. [round] is true when the shared shape is a circle.
///
/// Artwork that is a tile with a plain ground fills the shape: the ground
/// goes on to the edge, and the artwork shrinks if the shape would cut what
/// is drawn on it. A disc fills a circle. Everything else keeps its own
/// outline and rests whole on a plate, scaled so that wide, tall and round
/// drawings look equally big. Nothing drawn is ever cut off.
IconSeat readIconSeat(Uint8List rgba, int size, {required bool round}) {
  int alpha(int x, int y) => rgba[(y * size + x) * 4 + 3];
  (int, int, int) color(int x, int y) {
    final i = (y * size + x) * 4;
    return (rgba[i], rgba[i + 1], rgba[i + 2]);
  }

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
      final (r, g, b) = color(x, y);
      luma += (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
    }
  }
  if (opaque < size) return IconSeat.fallback;

  final width = right - left + 1, height = bottom - top + 1;
  final side = math.max(width, height);
  final cx = (left + right + 1) / 2, cy = (top + bottom + 1) / 2;
  final dx = 0.5 - cx / size, dy = 0.5 - cy / size;
  final coverage = opaque / (width * height);
  final square = math.min(width, height) / side > 0.94;

  if (square && _isDisc(alpha, cx, cy, side / 2)) {
    if (round) {
      final (r, g, b) = color(cx.floor(), top + (side * 0.06).round());
      return IconSeat(
        background: _argb(r, g, b),
        // Just past the edge, so no fringe of the disc's own edge shows.
        scale: 1.02 * size / math.min(width, height),
        dx: dx,
        dy: dy,
        fills: true,
      );
    }
  } else if (square && coverage > 0.86) {
    final ground = _plainGround(rgba, size, left, top, width, height);
    if (ground != null) {
      final (r, g, b) = ground;
      // How far from the middle anything drawn on the ground reaches. The
      // rim is not drawing: a rounded corner or a hairline shade ends there.
      final rim = (side * 0.08).ceil();
      var reach = 0.0;
      for (var y = top + rim; y <= bottom - rim; y++) {
        for (var x = left + rim; x <= right - rim; x++) {
          if (alpha(x, y) < 250 || _distance(color(x, y), ground) < 34) {
            continue;
          }
          final px = (x + 0.5 - cx).abs(), py = (y + 0.5 - cy).abs();
          reach = math.max(
            reach,
            round ? math.sqrt(px * px + py * py) : math.max(px, py),
          );
        }
      }
      // The drawing stays within three quarters of the shape.
      final relative = reach / (side / 2);
      final fit = relative <= 0 ? 1.0 : 0.75 / relative;
      return IconSeat(
        background: _argb(r, g, b),
        scale: fit.clamp(0.6, 1.04) * size / math.min(width, height),
        dx: dx,
        dy: dy,
        fills: true,
      );
    }
  }

  // Whole on a plate: the same area for every outline, kept clear of the
  // plate's edge.
  final area = opaque / (size * size);
  var reach = 0.0;
  for (var y = top; y <= bottom; y++) {
    for (var x = left; x <= right; x++) {
      if (alpha(x, y) < 128) continue;
      final px = (x + 0.5 - cx).abs(), py = (y + 0.5 - cy).abs();
      reach = math.max(
        reach,
        round ? math.sqrt(px * px + py * py) : math.max(px, py),
      );
    }
  }
  final scale = math.min(
    math.sqrt((round ? 0.36 : 0.4) / area),
    (round ? 0.43 : 0.38) * size / reach,
  );
  return IconSeat(
    background: luma / opaque > 0.86 ? IconSeat.dark : IconSeat.white,
    scale: scale,
    dx: dx,
    dy: dy,
  );
}

int _argb(int r, int g, int b) => 0xFF000000 | r << 16 | g << 8 | b;

int _distance((int, int, int) a, (int, int, int) b) => math.max(
  (a.$1 - b.$1).abs(),
  math.max((a.$2 - b.$2).abs(), (a.$3 - b.$3).abs()),
);

/// Solid just inside the circle of [radius] all the way around, and empty
/// just outside it on the diagonals.
bool _isDisc(
  int Function(int, int) alpha,
  double cx,
  double cy,
  double radius,
) {
  for (var step = 0; step < 32; step++) {
    final angle = step * math.pi / 16;
    final c = math.cos(angle), s = math.sin(angle);
    final inside = radius * 0.92;
    if (alpha((cx + c * inside).floor(), (cy + s * inside).floor()) < 220) {
      return false;
    }
    if (step % 8 == 4) {
      final outside = radius * 1.14;
      if (alpha((cx + c * outside).floor(), (cy + s * outside).floor()) > 60) {
        return false;
      }
    }
  }
  return true;
}

/// The one colour a tile has all along its edge, or null when it has an
/// outline, a lip, or drawing that runs into the edge.
(int, int, int)? _plainGround(
  Uint8List rgba,
  int size,
  int left,
  int top,
  int width,
  int height,
) {
  final samples = <(int, int, int)>[];
  // Two rings: an outline or a lip is one the inner ring does not see.
  for (final depth in const [0.035, 0.09]) {
    for (var step = 0; step < 10; step++) {
      final along = 0.23 + 0.54 * step / 9;
      for (final (fx, fy) in [
        (along, depth),
        (along, 1 - depth),
        (depth, along),
        (1 - depth, along),
      ]) {
        final x = (left + fx * width).floor().clamp(0, size - 1);
        final y = (top + fy * height).floor().clamp(0, size - 1);
        final i = (y * size + x) * 4;
        if (rgba[i + 3] < 235) return null;
        samples.add((rgba[i], rgba[i + 1], rgba[i + 2]));
      }
    }
  }
  var r = 0, g = 0, b = 0;
  for (final (sr, sg, sb) in samples) {
    r += sr;
    g += sg;
    b += sb;
  }
  final mean = (r ~/ samples.length, g ~/ samples.length, b ~/ samples.length);
  return samples.every((sample) => _distance(sample, mean) < 20) ? mean : null;
}
