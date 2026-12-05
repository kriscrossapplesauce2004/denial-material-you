import 'dart:convert';
import 'dart:io';

import 'package:denial_material_you/src/color/scheme.dart';
import 'package:test/test.dart';

/// Golden seeds covering cool (Trails accent), warm (crimson), and green
/// (emerald) hues across all 9 [ColorStyle]s (including all 8 ROADMAP styles)
/// and all 3 [ContrastMode]s.
const _goldenSeeds = <int>[0xFF8AB4F8, 0xFFE53935, 0xFF43A047];

const _fixturePath = 'test/fixtures/color_golden_vectors.json';

Map<String, Object> buildGoldenPayload() {
  final vectors = <Map<String, Object>>[];
  for (final seed in _goldenSeeds) {
    for (final style in ColorStyle.values) {
      for (final contrast in ContrastMode.values) {
        for (final dark in const [true, false]) {
          final tones = MaterialYouTones.from(
            seed,
            style: style,
            dark: dark,
            contrast: contrast.level,
          );
          vectors.add(<String, Object>{
            'seed': argbToHex(seed),
            'seedArgb': seed,
            'style': style.key,
            'contrast': contrast.key,
            'contrastLevel': contrast.level,
            'dark': dark,
            'roles': tones.toHexMap(),
            'obsidian': tones.obsidianAppSurfaces().toHexMap(),
            'ansi16': tones.ansi16(seed).toHexList(),
          });
        }
      }
    }
  }
  return <String, Object>{
    'schema': 1,
    'materialColorUtilitiesVersion': '0.13.0',
    'count': vectors.length,
    'vectors': vectors,
  };
}

void main() {
  group('Material 3 + Obsidian + ANSI-16 golden vectors', () {
    test(
      'fixture exists and matches material_color_utilities 0.13.0 0-bit',
      () {
        final file = File(_fixturePath);
        expect(file.existsSync(), isTrue, reason: 'Missing $_fixturePath');
        final decoded =
            jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
        final expected = buildGoldenPayload();
        expect(decoded['schema'], expected['schema']);
        expect(
          decoded['materialColorUtilitiesVersion'],
          expected['materialColorUtilitiesVersion'],
        );
        expect(decoded['count'], expected['count']);
        expect(decoded['vectors'], equals(expected['vectors']));
      },
    );

    test('obsidian app surfaces maintain crisp dark/light contrast', () {
      for (final seed in _goldenSeeds) {
        for (final dark in const [true, false]) {
          final tones = MaterialYouTones.from(seed, dark: dark);
          final obs = tones.obsidianAppSurfaces();
          expect(obs.dark, dark);
          expect(
            contrastRatio(obs.onBackground, obs.background),
            greaterThanOrEqualTo(10.0),
          );
          expect(
            contrastRatio(obs.onBackgroundMuted, obs.background),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });

    test('harmonized ANSI-16 terminal palette stays legible on obsidian', () {
      for (final seed in _goldenSeeds) {
        for (final dark in const [true, false]) {
          final tones = MaterialYouTones.from(seed, dark: dark);
          final obs = tones.obsidianAppSurfaces();
          final ansi = tones.ansi16(seed);
          expect(ansi.colors.length, 16);
          // Chromatic ANSI colors (1..6 normal, 9..14 bright) must stay legible.
          for (final index in const [1, 2, 3, 4, 5, 6, 9, 10, 11, 12, 13, 14]) {
            expect(
              contrastRatio(ansi.colors[index], obs.background),
              greaterThanOrEqualTo(4.5),
              reason:
                  'ANSI $index seed=${argbToHex(seed)} dark=$dark failed WCAG AA',
            );
          }
        }
      }
    });
  });
}
