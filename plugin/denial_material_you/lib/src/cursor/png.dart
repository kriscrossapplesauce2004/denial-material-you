/// Just enough PNG for cursor frames: 8-bit RGBA, not interlaced, which is
/// what rsvg-convert writes and what Denial reads. Only `dart:io`.
library;

import 'dart:io';
import 'dart:typed_data';

const _signature = [137, 80, 78, 71, 13, 10, 26, 10];

/// Straight-alpha RGBA pixels of a PNG made by rsvg-convert.
({int width, int height, Uint8List rgba}) decodeRgbaPng(Uint8List png) {
  for (var i = 0; i < _signature.length; i++) {
    if (png.length < 8 || png[i] != _signature[i]) {
      throw const FormatException('Not a PNG.');
    }
  }
  final view = ByteData.sublistView(png);
  var offset = 8;
  int? width, height;
  final data = BytesBuilder(copy: false);
  while (offset + 8 <= png.length) {
    final length = view.getUint32(offset);
    final type = String.fromCharCodes(png, offset + 4, offset + 8);
    final body = Uint8List.sublistView(png, offset + 8, offset + 8 + length);
    switch (type) {
      case 'IHDR':
        width = view.getUint32(offset + 8);
        height = view.getUint32(offset + 12);
        final depth = body[8], colour = body[9], interlace = body[12];
        if (depth != 8 || colour != 6 || interlace != 0) {
          throw const FormatException('Only 8-bit RGBA, not interlaced.');
        }
      case 'IDAT':
        data.add(body);
      case 'IEND':
        offset = png.length;
        continue;
    }
    offset += 12 + length;
  }
  if (width == null || height == null) {
    throw const FormatException('PNG has no header.');
  }
  final raw = Uint8List.fromList(zlib.decode(data.takeBytes()));
  final stride = width * 4;
  if (raw.length != (stride + 1) * height) {
    throw const FormatException('PNG data has the wrong size.');
  }
  final out = Uint8List(stride * height);
  for (var y = 0; y < height; y++) {
    final filter = raw[y * (stride + 1)];
    final from = y * (stride + 1) + 1, row = y * stride;
    for (var x = 0; x < stride; x++) {
      final a = x >= 4 ? out[row + x - 4] : 0;
      final b = y > 0 ? out[row - stride + x] : 0;
      final c = x >= 4 && y > 0 ? out[row - stride + x - 4] : 0;
      final value = raw[from + x];
      out[row + x] = switch (filter) {
        0 => value,
        1 => value + a,
        2 => value + b,
        3 => value + ((a + b) >> 1),
        4 => value + _paeth(a, b, c),
        _ => throw const FormatException('Unknown PNG filter.'),
      };
    }
  }
  return (width: width, height: height, rgba: out);
}

int _paeth(int a, int b, int c) {
  final p = a + b - c;
  final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
  if (pa <= pb && pa <= pc) return a;
  return pb <= pc ? b : c;
}

/// An 8-bit RGBA PNG of straight-alpha [rgba].
Uint8List encodeRgbaPng(int width, int height, Uint8List rgba) {
  final stride = width * 4;
  final raw = Uint8List((stride + 1) * height);
  for (var y = 0; y < height; y++) {
    // Filter 0 (none): cursor frames are tiny and compress well anyway.
    raw.setRange(
      y * (stride + 1) + 1,
      (y + 1) * (stride + 1),
      rgba,
      y * stride,
    );
  }
  final header = ByteData(13)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint8(8, 8)
    ..setUint8(9, 6);
  final out = BytesBuilder(copy: false)
    ..add(_signature)
    ..add(_chunk('IHDR', header.buffer.asUint8List()))
    ..add(_chunk('IDAT', Uint8List.fromList(zlib.encode(raw))))
    ..add(_chunk('IEND', Uint8List(0)));
  return out.takeBytes();
}

Uint8List _chunk(String type, Uint8List body) {
  final chunk = ByteData(12 + body.length);
  chunk.setUint32(0, body.length);
  final bytes = chunk.buffer.asUint8List();
  bytes.setRange(4, 8, type.codeUnits);
  bytes.setRange(8, 8 + body.length, body);
  chunk.setUint32(8 + body.length, _crc32(bytes, 4, 8 + body.length));
  return bytes;
}

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(Uint8List bytes, int start, int end) {
  var crc = 0xFFFFFFFF;
  for (var i = start; i < end; i++) {
    crc = _crcTable[(crc ^ bytes[i]) & 0xFF] ^ (crc >> 8);
  }
  return crc ^ 0xFFFFFFFF;
}
