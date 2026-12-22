import 'package:denial_material_you/src/color/scheme.dart';
import 'package:test/test.dart';

/// A cool, a warm and a green one.
const _seeds = <int>[0xFF8AB4F8, 0xFFE53935, 0xFF43A047];

void main() {
  group('app and terminal colors', () {
    test('obsidian app surfaces maintain crisp dark/light contrast', () {
      for (final seed in _seeds) {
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
      for (final seed in _seeds) {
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
