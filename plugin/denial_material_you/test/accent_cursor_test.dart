import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:denial_material_you/src/color/scheme.dart';
import 'package:denial_material_you/src/cursor/cursor_artwork.dart';
import 'package:denial_material_you/src/cursor/cursor_render.dart';
import 'package:denial_material_you/src/cursor/png.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:test/test.dart';

const _spec = AccentCursorSpec(
  body: 0xFF1D1B20,
  outline: 0xFFD0BCFF,
  spinner: 0xFF0F0D13,
  pixels: 48,
);

/// Denial's cursor roles (`ShellCursorKind`), in its order.
const _denialRoles = [
  'normal',
  'help',
  'working',
  'text',
  'link',
  'busy',
  'precision',
  'handwriting',
  'unavailable',
  'verticalResize',
  'horizontalResize',
  'diagonalNwSeResize',
  'diagonalNeSwResize',
  'move',
  'alternate',
  'person',
  'pin',
];

String _file(String asset) =>
    asset.replaceFirst('packages/denial_material_you/', '');

/// The bundled SVGs, read from the package folder instead of the bundle.
Future<String> _svg(String asset) => File(_file(asset)).readAsString();

bool get _haveRenderer =>
    Process.runSync('sh', ['-c', 'command -v rsvg-convert']).exitCode == 0;

void main() {
  test('every Denial role is drawn from artwork that ships', () {
    expect(accentCursorRoles.map((role) => role.role), _denialRoles);
    for (final role in accentCursorRoles) {
      for (var frame = 0; frame < role.frames; frame++) {
        final file = File(_file(role.assetFor(frame)));
        expect(file.existsSync(), isTrue, reason: file.path);
      }
    }
  });

  test(
    'every extended Wayland/Xcursor role ships with valid SVG placeholders',
    () {
      const requiredWayland = <String>[
        'xterm',
        'text',
        'grab',
        'grabbing',
        'dnd-move',
        'dnd-copy',
        'dnd-none',
        'col-resize',
        'row-resize',
        'nesw-resize',
        'nwse-resize',
        'zoom-in',
        'zoom-out',
        'context-menu',
        'help',
        'cell',
      ];
      for (final name in requiredWayland) {
        final role = accentCursorRoleForWaylandName(name);
        expect(role, isNotNull, reason: 'Missing Wayland cursor role: $name');
        final file = File(_file(role!.assetFor(0)));
        expect(file.existsSync(), isTrue, reason: file.path);
        final svg = file.readAsStringSync();
        expect(svg, contains('#00FF00'), reason: '${file.path} missing body');
        expect(
          svg,
          contains('#0000FF'),
          reason: '${file.path} missing outline',
        );
      }
      expect(accentCursorHiDpiSizes, equals([24, 32, 48, 64]));
      final specs = AccentCursorSpec.hiDpiSpecs(primary: 0xFF8AB4F8);
      expect(specs.map((s) => s.pixels), equals([24, 32, 48, 64]));
      for (final role in accentCursorAllRoles) {
        for (final px in accentCursorHiDpiSizes) {
          final h = role.hotspotAt(px);
          expect(h.x, inInclusiveRange(0, px - 1));
          expect(h.y, inInclusiveRange(0, px - 1));
        }
      }
    },
  );

  test('recolouring swaps each placeholder once, in one pass', () {
    const swapped = AccentCursorSpec(
      body: 0xFF0000FF, // equal to the outline placeholder
      outline: 0xFF00FF00, // equal to the body placeholder
      spinner: 0xFF123456,
      pixels: 32,
    );
    expect(
      swapped.recolor('#00FF00 #0000ff #FF0000 #FE0000'),
      '#0000FF #00FF00 #123456 #FE0000',
    );
  });

  test('hotspots scale and stay inside the image', () {
    final normal = accentCursorRoles.first;
    expect(normal.hotspotAt(256), (x: 55, y: 17));
    // Denial's own 32 px Bibata pointer has its hotspot at 6, 2.
    expect(normal.hotspotAt(32), (x: 6, y: 2));
    for (final role in accentCursorRoles) {
      for (final pixels in [16, 24, 32, 48, 64, 96, 256]) {
        final hotspot = role.hotspotAt(pixels);
        expect(hotspot.x, inInclusiveRange(0, pixels - 1));
        expect(hotspot.y, inInclusiveRange(0, pixels - 1));
      }
    }
  });

  test('the theme folder follows colours and size, not alpha', () {
    const sameColours = AccentCursorSpec(
      body: 0x001D1B20,
      outline: 0x00D0BCFF,
      spinner: 0x000F0D13,
      pixels: 48,
    );
    expect(sameColours, _spec);
    expect(sameColours.digest, _spec.digest);
    expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(_spec.digest), isTrue);
    const bigger = AccentCursorSpec(
      body: 0xFF1D1B20,
      outline: 0xFFD0BCFF,
      spinner: 0xFF0F0D13,
      pixels: 64,
    );
    expect(bigger.digest, isNot(_spec.digest));
  });

  test('body and spinner backing are OLED black; the edge is primary', () {
    final spec = AccentCursorSpec.fromPrimary(primary: 0xFFFFB695, pixels: 32);
    expect(spec.recolor('#00FF00 #FF0000 #0000FF'), '#000000 #000000 #FFB695');
  });

  test('cursor preferences round-trip and default to following', () {
    expect(const MaterialYouPreferences().accentCursor, isTrue);
    final prefs = const MaterialYouPreferences().copyWith(
      accentCursor: false,
      accentCursorThemeId: _spec.themeId,
    );
    final json = prefs.mergeInto({'other': 1});
    expect(json['other'], 1);
    expect(MaterialYouPreferences.fromJson(json), prefs);
    expect(MaterialYouPreferences.fromJson(const {}).accentCursor, isTrue);
    expect(MaterialYouPreferences.fromJson(const {}).accentCursorThemeId, null);
    // Older keys are left alone.
    expect(
      prefs.copyWith(colorStyle: ColorStyle.vibrant).accentCursorThemeId,
      _spec.themeId,
    );
  });

  test('PNG frames survive a round trip', () {
    final rgba = Uint8List.fromList([
      for (var i = 0; i < 5 * 3; i++) ...[i * 7, 255 - i, i * 3, i * 17 & 0xFF],
    ]);
    final image = decodeRgbaPng(encodeRgbaPng(5, 3, rgba));
    expect((image.width, image.height), (5, 3));
    expect(image.rgba, rgba);
  });

  test('Oklab mixing keeps its ends and stays colourful midway', () {
    expect(lerpOklab(0xFFFF0000, 0xFF00FFFF, 0), 0xFFFF0000);
    expect(lerpOklab(0xFFFF0000, 0xFF00FFFF, 1), 0xFF00FFFF);
    expect(lerpOklab(0xFF000000, 0xFF000000, 0.5), 0xFF000000);
    // Peach to sky blue: the middle is not plain grey.
    final mid = lerpOklab(0xFFFFB695, 0xFF9ECAFF, 0.5);
    final r = mid >> 16 & 0xFF, g = mid >> 8 & 0xFF, b = mid & 0xFF;
    expect(
      [r, g, b].reduce(math.max) - [r, g, b].reduce(math.min),
      greaterThan(8),
    );
  });

  test('the pour runs forward on the level spring and lands exactly', () {
    final progress = pourProgress();
    expect(progress.first, 0);
    expect(progress.last, 1);
    for (var i = 1; i < progress.length; i++) {
      expect(progress[i], greaterThanOrEqualTo(progress[i - 1]));
    }
    final from = AccentCursorSpec.fromPrimary(primary: 0xFFFFB695, pixels: 32);
    final to = AccentCursorSpec.fromPrimary(primary: 0xFF9ECAFF, pixels: 32);
    final pour = AccentCursorPlan.pour(from, to);
    // Long enough to see the front travel, short enough to stay a gesture.
    expect(pour.length.inMilliseconds, inInclusiveRange(450, 900));
    // Most of the way across by 0.4 s.
    expect(progress[20], greaterThan(0.85));
    expect(
      AccentCursorPlan.pour(from, to, timeScale: 2).length,
      pour.length * 2,
    );
    expect(pour.digest, isNot(AccentCursorPlan.still(to).digest));
    for (var r = 0; r < accentCursorRoles.length; r++) {
      final frames = pour.frames[r];
      if (accentCursorRoles[r].animated) {
        expect(frames.length, accentCursorRoles[r].frames);
        // The spinner starts in the old colours, front at its hotspot.
        expect(frames.first.from, from);
        expect(frames.first.front, 0);
      } else {
        expect(frames.last.duration, lessThan(const Duration(minutes: 1)));
        // The front only ever moves outward.
        for (var f = 1; f < frames.length - 1; f++) {
          expect(frames[f].front, greaterThanOrEqualTo(frames[f - 1].front));
        }
      }
      expect(frames.last.colours, to);
      expect(frames.last.from, isNull);
      for (final frame in frames) {
        expect(frame.colours, to);
      }
    }
  });

  group(
    'drawn with rsvg-convert',
    skip: _haveRenderer ? false : 'rsvg-convert is not installed',
    () {
      late Directory home;
      late AccentCursorKeys keys;
      var drawTime = Duration.zero;

      setUpAll(() async {
        home = await Directory.systemTemp.createTemp('accent-cursor-');
        final clock = Stopwatch()..start();
        keys = await AccentCursorKeys.load(
          48,
          cacheDirectory: '${home.path}/cache',
          loadSvg: _svg,
        );
        drawTime = clock.elapsed;
      });
      tearDownAll(() => home.delete(recursive: true));

      test('painting from the keys matches drawing in those colours', () async {
        for (final (role, frame) in [(0, 0), (4, 0), (5, 10), (2, 30)]) {
          final asset = accentCursorRoles[role].assetFor(frame);
          final out = '${home.path}/direct.png';
          final result = await Process.run('rsvg-convert', [
            '--width=48',
            '--height=48',
            '--format=png',
            '--output=$out',
            await _recoloured(home, asset),
          ]);
          expect(result.exitCode, 0, reason: '${result.stderr}');
          final direct = decodeRgbaPng(File(out).readAsBytesSync()).rgba;
          final painted = keys.paint(keys.roles[role][frame], _spec);
          // Compared as seen: each colour weighted by its pixel's alpha.
          var worst = 0.0;
          for (var i = 0; i < direct.length; i += 4) {
            expect(painted[i + 3], direct[i + 3]);
            for (var c = 0; c < 3; c++) {
              final seen =
                  (direct[i + c] * direct[i + 3] -
                          painted[i + c] * painted[i + 3])
                      .abs() /
                  255;
              worst = math.max(worst, seen);
            }
          }
          printOnFailure('worst $worst');
          expect(worst, lessThanOrEqualTo(2), reason: asset);
        }
      });

      test('the pour front starts on the old colours and ends on the new', () {
        const from = AccentCursorSpec(
          body: 0xFF000000,
          outline: 0xFF9ECAFF,
          spinner: 0xFF000000,
          pixels: 48,
        );
        for (var r = 0; r < accentCursorRoles.length; r++) {
          final role = accentCursorRoles[r];
          final key = keys.roles[r][0];
          final hotspot = role.hotspotAt(48);
          expect(
            keys.paintPour(
              key,
              from: from,
              to: _spec,
              hotspot: hotspot,
              front: 0,
            ),
            keys.paint(key, from),
            reason: role.role,
          );
          expect(
            keys.paintPour(
              key,
              from: from,
              to: _spec,
              hotspot: hotspot,
              front: pourReach(role, 48),
            ),
            keys.paint(key, _spec),
            reason: role.role,
          );
        }
      });

      test('a colour change paints quickly once the size is drawn', () async {
        final clock = Stopwatch()..start();
        final cached = await AccentCursorKeys.load(
          48,
          cacheDirectory: '${home.path}/cache',
          loadSvg: (_) => throw StateError('should come from the cache'),
        );
        await writeAccentCursorTheme(
          AccentCursorPlan.still(_spec),
          keys: cached,
          root: '${home.path}/speed',
        );
        final paintTime = clock.elapsed;
        printOnFailure('draw $drawTime, paint $paintTime');
        // ignore: avoid_print
        print(
          'first draw at 48 px: ${drawTime.inMilliseconds} ms; '
          'later colour change: ${paintTime.inMilliseconds} ms',
        );
        expect(paintTime, lessThan(drawTime));
        expect(paintTime, lessThan(const Duration(seconds: 1)));
      });

      for (final (name, plan) in [
        ('still', AccentCursorPlan.still(_spec)),
        (
          'pour',
          AccentCursorPlan.pour(
            AccentCursorSpec.fromPrimary(primary: 0xFF9ECAFF, pixels: 48),
            _spec,
          ),
        ),
      ]) {
        test('the $name theme passes Denial\'s manifest checks', () async {
          final root = '${home.path}/$name/denial/cursors';
          final directory = await writeAccentCursorTheme(
            plan,
            keys: keys,
            root: root,
          );
          expect(directory.path, '$root/${plan.digest}');
          // Only the finished theme is left: no staging folder.
          expect(Directory(root).listSync().map((e) => e.path), [
            directory.path,
          ]);

          // The checks CursorThemeRepository._loadManifest makes.
          final manifest = jsonDecode(
            File('${directory.path}/theme.json').readAsStringSync(),
          ) as Map<String, Object?>;
          expect(manifest['version'], 1);
          expect(manifest['id'], 'imported:${plan.digest}');
          expect(manifest['label'], accentCursorLabel);
          expect(manifest['author'], accentCursorAuthor);
          final roles = manifest['roles']! as Map<String, Object?>;
          expect(roles.keys, _denialRoles);
          for (final MapEntry(key: name, value: value) in roles.entries) {
            final role = value! as Map<String, Object?>;
            expect(role['size'], {'width': 48, 'height': 48});
            final frames = role['frames']! as List<Object?>;
            expect(frames, isNotEmpty);
            expect(frames.length, lessThanOrEqualTo(512));
            for (final frame in frames.cast<Map<String, Object?>>()) {
              final path = frame['path']! as String;
              expect(path, startsWith('$name/'));
              expect(
                frame['durationMicroseconds']! as int,
                inInclusiveRange(1, 60 * 1000 * 1000),
              );
              final hotspot = frame['hotspot']! as Map<String, Object?>;
              expect(hotspot['x']! as int, inInclusiveRange(0, 47));
              expect(hotspot['y']! as int, inInclusiveRange(0, 47));
              final image = decodeRgbaPng(
                File('${directory.path}/$path').readAsBytesSync(),
              );
              expect((image.width, image.height), (48, 48));
            }
          }
        });
      }
    },
  );
}

/// [asset] recoloured to [_spec], written next to the test files.
Future<String> _recoloured(Directory home, String asset) async {
  final file = File('${home.path}/${asset.split('/').last}');
  await file.writeAsString(_spec.recolor(await _svg(asset)));
  return file.path;
}
