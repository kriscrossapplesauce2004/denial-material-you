import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:denial_flutter_sdk/rendering.dart' show DesktopAppSvgLoader;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_svg/flutter_svg.dart' show vg;

import 'home_preferences.dart';
import 'icon_artwork.dart';

/// An app's artwork in the shape all icons share, as one finished picture.
///
/// The work happens once per icon and size: the image cache keeps the
/// result, so drawing it costs what any other picture does and nothing is
/// clipped while icons move.
@immutable
class ShapedIconImage extends ImageProvider<ShapedIconImage> {
  const ShapedIconImage({
    required this.path,
    required this.pixels,
    required this.shape,
    required this.currentColor,
  });

  final String path;

  /// The picture's side in physical pixels.
  final int pixels;
  final HomeIconShape shape;

  /// What an SVG draws in its `currentColor`.
  final Color currentColor;

  static const int _probe = 64;

  @override
  Future<ShapedIconImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    ShapedIconImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load());

  Future<ImageInfo> _load() async {
    final art = await _readArt();
    try {
      final seat = await _seatOf(art);
      return ImageInfo(image: await _compose(art, seat), debugLabel: path);
    } finally {
      art.dispose();
    }
  }

  Future<_Art> _readArt() async {
    if (path.toLowerCase().endsWith('.svg')) {
      final info = await vg.loadPicture(
        DesktopAppSvgLoader(path, currentColor),
        null,
      );
      return _Art(info.size, picture: info.picture);
    }
    final buffer = await ui.ImmutableBuffer.fromFilePath(File(path).path);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      // Never decode more than the icon can show.
      getTargetSize: (width, height) {
        final longest = math.max(width, height);
        final wanted = pixels * 3 ~/ 2;
        if (longest <= wanted) return const ui.TargetImageSize();
        return width >= height
            ? ui.TargetImageSize(width: wanted)
            : ui.TargetImageSize(height: wanted);
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return _Art(
      Size(image.width.toDouble(), image.height.toDouble()),
      image: image,
    );
  }

  Future<IconSeat> _seatOf(_Art art) async {
    final recorder = ui.PictureRecorder();
    art.paint(Canvas(recorder), Offset.zero & Size.square(_probe.toDouble()));
    final picture = recorder.endRecording();
    final image = await picture.toImage(_probe, _probe);
    picture.dispose();
    final bytes = await image.toByteData();
    image.dispose();
    return bytes == null
        ? IconSeat.fallback
        : readIconSeat(
            bytes.buffer.asUint8List(),
            _probe,
            round: shape == HomeIconShape.circle,
          );
  }

  Future<ui.Image> _compose(_Art art, IconSeat seat) async {
    final side = pixels.toDouble();
    final bounds = Offset.zero & Size.square(side);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final outline = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(side * shape.radiusFraction),
    );
    canvas
      ..clipRRect(outline)
      ..drawColor(Color(seat.background), BlendMode.src);
    final canvasSide = side * seat.scale;
    art.paint(
      canvas,
      Rect.fromCenter(
        center:
            bounds.center + Offset(seat.dx * canvasSide, seat.dy * canvasSide),
        width: canvasSide,
        height: canvasSide,
      ),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(pixels, pixels);
    picture.dispose();
    return image;
  }

  @override
  bool operator ==(Object other) =>
      other is ShapedIconImage &&
      other.path == path &&
      other.pixels == pixels &&
      other.shape == shape &&
      other.currentColor == currentColor;

  @override
  int get hashCode => Object.hash(path, pixels, shape, currentColor);
}

/// Decoded artwork, drawn whole into any square.
class _Art {
  _Art(this.size, {this.picture, this.image});

  final Size size;
  final ui.Picture? picture;
  final ui.Image? image;

  void paint(Canvas canvas, Rect square) {
    if (size.isEmpty) return;
    final fitted = applyBoxFit(BoxFit.contain, size, square.size).destination;
    final target = Alignment.center.inscribe(fitted, square);
    if (image case final image?) {
      canvas.drawImageRect(
        image,
        Offset.zero & size,
        target,
        Paint()..filterQuality = FilterQuality.medium,
      );
    } else if (picture case final picture?) {
      canvas
        ..save()
        ..translate(target.left, target.top)
        ..scale(target.width / size.width, target.height / size.height)
        ..clipRect(Offset.zero & size)
        ..drawPicture(picture)
        ..restore();
    }
  }

  void dispose() {
    picture?.dispose();
    image?.dispose();
  }
}
