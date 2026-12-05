/// Draws [AccentCursorPlan]s into Denial cursor themes. Only `dart:io`, so
/// it can be tested without Flutter.
///
/// rsvg-convert draws each artwork frame twice per cursor size, once with
/// Bibata's placeholder fills blacked out (the *base*: the spinner's wedges
/// and the shadow) and once as drawn. Their difference holds, per pixel and
/// channel, how much of the body (green), outline (blue) and spinner backing
/// (red) shows there. Any colours are then painted in Dart, exactly and in
/// milliseconds, so a colour change never waits on rsvg-convert.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'cursor_artwork.dart';
import 'png.dart';

/// rsvg-convert is not installed; there is nothing to draw with.
final class AccentCursorRendererMissing implements Exception {
  const AccentCursorRendererMissing();
}

/// One artwork frame at one size: its base and its placeholder shares,
/// both straight-alpha RGBA.
final class AccentCursorKey {
  const AccentCursorKey(this.base, this.share);

  final Uint8List base, share;
}

/// Every artwork frame at one size, ready to be painted in any colours.
final class AccentCursorKeys {
  AccentCursorKeys._(this.pixels, this.roles);

  final int pixels;

  /// Per role in [accentCursorRoles] order, per artwork frame.
  final List<List<AccentCursorKey>> roles;

  static const _magic = 'DMYCURSOR';

  /// From [cacheDirectory] when drawn before, otherwise drawn now with
  /// rsvg-convert and saved there for next time.
  static Future<AccentCursorKeys> load(
    int pixels, {
    required String cacheDirectory,
    required Future<String> Function(String asset) loadSvg,
    int concurrency = 4,
    List<AccentCursorRole> roleSet = accentCursorRoles,
  }) async {
    final suffix = roleSet.length == accentCursorRoles.length
        ? ''
        : '-r${roleSet.length}';
    final cache = File(
      '$cacheDirectory/keys-v$accentCursorFormat-$pixels$suffix.bin',
    );
    final cached = await _read(cache, pixels, roleSet);
    if (cached != null) return cached;
    final keys = await _draw(pixels, loadSvg, concurrency, roleSet);
    await _write(cache, keys);
    return keys;
  }

  /// Loads keys for every size in [sizes] (defaults to
  /// [accentCursorHiDpiSizes]: `24, 32, 48, 64` px).
  static Future<Map<int, AccentCursorKeys>> loadHiDpi({
    required String cacheDirectory,
    required Future<String> Function(String asset) loadSvg,
    List<int> sizes = accentCursorHiDpiSizes,
    List<AccentCursorRole> roleSet = accentCursorRoles,
    int concurrency = 4,
  }) async {
    final result = <int, AccentCursorKeys>{};
    for (final px in sizes) {
      result[px] = await load(
        px,
        cacheDirectory: cacheDirectory,
        loadSvg: loadSvg,
        concurrency: concurrency,
        roleSet: roleSet,
      );
    }
    return result;
  }

  static Future<AccentCursorKeys> _draw(
    int pixels,
    Future<String> Function(String asset) loadSvg,
    int concurrency,
    List<AccentCursorRole> roleSet,
  ) async {
    final roles = [
      for (final role in roleSet)
        List<AccentCursorKey?>.filled(role.frames, null),
    ];
    final jobs = <Future<void> Function()>[
      for (var r = 0; r < roleSet.length; r++)
        for (var f = 0; f < roleSet[r].frames; f++)
          () async {
            final svg = await loadSvg(roleSet[r].assetFor(f));
            final drawn = await _rasterize(svg, pixels);
            final base = await _rasterize(_blackout.recolor(svg), pixels);
            roles[r][f] = AccentCursorKey(base, _share(drawn, base));
          },
    ];
    await _runPooled(jobs, concurrency: concurrency);
    return AccentCursorKeys._(pixels, [
      for (final frames in roles) [for (final key in frames) key!],
    ]);
  }

  static Future<AccentCursorKeys?> _read(
    File file,
    int pixels,
    List<AccentCursorRole> roleSet,
  ) async {
    try {
      final bytes = await file.readAsBytes();
      final size = pixels * pixels * 4;
      final frames = roleSet.fold(0, (sum, r) => sum + r.frames);
      final header = _magic.length;
      if (bytes.length != header + frames * size * 2 ||
          String.fromCharCodes(bytes, 0, header) != _magic) {
        return null;
      }
      var offset = header;
      Uint8List next() => Uint8List.sublistView(bytes, offset, offset += size);
      return AccentCursorKeys._(pixels, [
        for (final role in roleSet)
          [
            for (var f = 0; f < role.frames; f++)
              AccentCursorKey(next(), next()),
          ],
      ]);
    } on FileSystemException {
      return null;
    }
  }

  static Future<void> _write(File file, AccentCursorKeys keys) async {
    try {
      await file.parent.create(recursive: true);
      final out = BytesBuilder(copy: false)..add(_magic.codeUnits);
      for (final frames in keys.roles) {
        for (final key in frames) {
          out
            ..add(key.base)
            ..add(key.share);
        }
      }
      final temp = File('${file.path}.$pid.tmp');
      await temp.writeAsBytes(out.takeBytes(), flush: true);
      await temp.rename(file.path);
    } on FileSystemException {
      // Only a cache: the next change draws again.
    }
  }

  /// [key] in [colours], as straight-alpha RGBA.
  Uint8List paint(AccentCursorKey key, AccentCursorSpec colours) =>
      _paint(key, (_, _) => colours);

  /// [key] with [to] poured over [from] out to [front] pixels from
  /// [hotspot]: a soft edge [pourSoftness] wide, mixed in Oklab, and a sheen
  /// of [to]'s outline colour lifting the body as the edge passes.
  Uint8List paintPour(
    AccentCursorKey key, {
    required AccentCursorSpec from,
    required AccentCursorSpec to,
    required ({int x, int y}) hotspot,
    required double front,
  }) {
    final soft = pourSoftness(pixels);
    // The edge in 32 steps: enough to look smooth, cheap to mix.
    const steps = 32;
    final mixes = List.generate(steps + 1, (k) {
      final t = k / steps;
      final eased = t * t * (3 - 2 * t);
      final mix = AccentCursorSpec.lerp(from, to, eased);
      // A bell over the edge, at most a third of the way to the outline.
      final sheen = 4 * t * (1 - t) * 0.35;
      return AccentCursorSpec(
        body: lerpOklab(mix.body, to.outline, sheen),
        outline: mix.outline,
        spinner: lerpOklab(mix.spinner, to.outline, sheen),
        pixels: pixels,
      );
    });
    return _paint(key, (x, y) {
      final dx = x + 0.5 - (hotspot.x + 0.5), dy = y + 0.5 - (hotspot.y + 0.5);
      final reached = (front - math.sqrt(dx * dx + dy * dy)) / soft;
      return mixes[(reached.clamp(0.0, 1.0) * steps).round()];
    });
  }

  Uint8List _paint(
    AccentCursorKey key,
    AccentCursorSpec Function(int x, int y) colourAt,
  ) {
    final out = Uint8List(key.base.length);
    for (var i = 0; i < out.length; i += 4) {
      final alpha = key.base[i + 3];
      if (alpha == 0) continue;
      final pixel = i ~/ 4;
      final colours = colourAt(pixel % pixels, pixel ~/ pixels);
      final body = colours.body, outline = colours.outline;
      final spinner = colours.spinner;
      final r = key.share[i], g = key.share[i + 1], b = key.share[i + 2];
      for (var c = 0, shift = 16; c < 3; c++, shift -= 8) {
        final mixed =
            key.base[i + c] * 255 +
            g * (body >> shift & 0xFF) +
            b * (outline >> shift & 0xFF) +
            r * (spinner >> shift & 0xFF);
        out[i + c] = ((mixed + 127) ~/ 255).clamp(0, 255);
      }
      out[i + 3] = alpha;
    }
    return out;
  }
}

/// Every placeholder black: what is left is the artwork's own colour.
const _blackout = AccentCursorSpec(
  body: 0xFF000000,
  outline: 0xFF000000,
  spinner: 0xFF000000,
  pixels: 0,
);

/// Placeholders are pure green, blue and red, so drawn minus base is, per
/// channel, the share of that placeholder (0 to 255) at each pixel.
Uint8List _share(Uint8List drawn, Uint8List base) {
  final share = Uint8List(drawn.length);
  for (var i = 0; i < drawn.length; i += 4) {
    for (var c = 0; c < 3; c++) {
      share[i + c] = (drawn[i + c] - base[i + c]).clamp(0, 255);
    }
    share[i + 3] = drawn[i + 3];
  }
  return share;
}

/// Paints [plan] from [keys] into a hidden folder in [root], Denial's cursor
/// catalog, and moves it into place whole, so Denial never sees half a
/// theme. Returns the theme's folder; one already there is kept.
Future<Directory> writeAccentCursorTheme(
  AccentCursorPlan plan, {
  required AccentCursorKeys keys,
  required String root,
}) async {
  assert(plan.pixels == keys.pixels);
  final directory = Directory('$root/${plan.digest}');
  if (await File('${directory.path}/theme.json').exists()) return directory;
  await Directory(root).create(recursive: true);
  final staging = Directory(
    '$root/.material-you-$pid-${DateTime.now().microsecondsSinceEpoch}',
  );
  await staging.create();
  try {
    final writes = <Future<void>>[];
    for (var r = 0; r < plan.frames.length; r++) {
      await Directory('${staging.path}/${accentCursorRoles[r].role}').create();
      // Frames painted alike share one painting.
      final painted =
          <(int, AccentCursorSpec, AccentCursorSpec?, double), Uint8List>{};
      final hotspot = accentCursorRoles[r].hotspotAt(keys.pixels);
      for (var f = 0; f < plan.frames[r].length; f++) {
        final frame = plan.frames[r][f];
        final key = keys.roles[r][frame.artwork];
        final from = frame.from;
        final png = painted.putIfAbsent(
          (frame.artwork, frame.colours, from, frame.front),
          () => encodeRgbaPng(
            keys.pixels,
            keys.pixels,
            from == null
                ? keys.paint(key, frame.colours)
                : keys.paintPour(
                    key,
                    from: from,
                    to: frame.colours,
                    hotspot: hotspot,
                    front: frame.front,
                  ),
          ),
        );
        writes.add(
          File('${staging.path}/${plan.pathFor(r, f)}').writeAsBytes(png),
        );
      }
    }
    await Future.wait(writes);
    await File('${staging.path}/theme.json').writeAsString(
      '${const JsonEncoder.withIndent('  ').convert(plan.manifest())}\n',
      flush: true,
    );
    try {
      await staging.rename(directory.path);
    } on FileSystemException {
      // Another shell finished the same theme first.
      if (!await directory.exists()) rethrow;
    }
  } finally {
    if (await staging.exists()) await staging.delete(recursive: true);
  }
  return directory;
}

Future<Uint8List> _rasterize(String svg, int pixels) async {
  final Process process;
  try {
    process = await Process.start('rsvg-convert', [
      '--width=$pixels',
      '--height=$pixels',
      '--keep-aspect-ratio',
      '--format=png',
    ]);
  } on ProcessException {
    throw const AccentCursorRendererMissing();
  }
  final errors = process.stderr.transform(utf8.decoder).join();
  final output = process.stdout.fold<BytesBuilder>(
    BytesBuilder(copy: false),
    (builder, chunk) => builder..add(chunk),
  );
  process.stdin.write(svg);
  await process.stdin.close();
  final code = await process.exitCode;
  if (code != 0) {
    throw ProcessException('rsvg-convert', const [], await errors, code);
  }
  final image = decodeRgbaPng((await output).takeBytes());
  if (image.width != pixels || image.height != pixels) {
    throw ProcessException(
      'rsvg-convert',
      const [],
      'drew ${image.width}×${image.height}, not $pixels×$pixels',
    );
  }
  return image.rgba;
}

Future<void> _runPooled(
  List<Future<void> Function()> jobs, {
  required int concurrency,
}) async {
  var next = 0;
  Future<void> worker() async {
    while (next < jobs.length) {
      await jobs[next++]();
    }
  }

  await Future.wait([
    for (var i = 0; i < math.min(concurrency, jobs.length); i++) worker(),
  ]);
}
