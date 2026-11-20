import 'package:denial_material_you/src/color/scheme.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:test/test.dart';

/// Seeds that stress the maths: the Trails accent, saturated primaries, a
/// near-grey and pure black and white.
const seeds = <int>[
  0xFF8AB4F8,
  0xFFE53935,
  0xFF43A047,
  0xFFFDD835,
  0xFF6750A4,
  0xFF7A7A7A,
  0xFF000000,
  0xFFFFFFFF,
];

void main() {
  group('MaterialYouTones', () {
    test('Tonal Spot matches the reference scheme exactly', () {
      for (final seed in seeds) {
        for (final dark in [true, false]) {
          final ours = MaterialYouTones.from(seed, dark: dark);
          final reference = SchemeTonalSpot(
            sourceColorHct: Hct.fromInt(seed),
            isDark: dark,
            contrastLevel: 0,
          );
          expect(ours.primary, reference.primary);
          expect(ours.surfaceContainer, reference.surfaceContainer);
          expect(ours.onSurfaceVariant, reference.onSurfaceVariant);
          expect(ours.dark, dark);
        }
      }
    });

    test('every style gives readable text on its own surfaces', () {
      for (final style in ColorStyle.values) {
        for (final seed in seeds) {
          for (final dark in [true, false]) {
            final t = MaterialYouTones.from(seed, style: style, dark: dark);
            expect(
              contrastRatio(t.onSurface, t.surfaceContainer),
              greaterThanOrEqualTo(4.5),
              reason: '$style ${seed.toRadixString(16)} dark=$dark',
            );
            expect(
              contrastRatio(t.onPrimary, t.primary),
              greaterThanOrEqualTo(4.5),
              reason: '$style ${seed.toRadixString(16)} dark=$dark',
            );
          }
        }
      }
    });

    test('dark first: the dark surface is darker than the light one', () {
      for (final seed in seeds) {
        final dark = MaterialYouTones.from(seed);
        final light = MaterialYouTones.from(seed, dark: false);
        expect(
          relativeLuminance(dark.surface),
          lessThan(relativeLuminance(light.surface)),
        );
      }
    });

    test('an alpha channel on the seed is ignored', () {
      final opaque = MaterialYouTones.from(0xFF8AB4F8);
      final translucent = MaterialYouTones.from(0x208AB4F8);
      expect(translucent.primary, opaque.primary);
    });
  });

  group('ColorStyle', () {
    test('parses its own keys and falls back to Soft', () {
      for (final style in ColorStyle.values) {
        expect(ColorStyle.parse(style.key), style);
      }
      expect(ColorStyle.parse('nonsense'), ColorStyle.tonalSpot);
      expect(ColorStyle.parse(null), ColorStyle.tonalSpot);
      expect(ColorStyle.parse(3), ColorStyle.tonalSpot);
    });

    test('labels are plain words without internals', () {
      for (final style in ColorStyle.values) {
        expect(style.label, isNot(contains('tonal')));
        expect(style.label.trim(), isNotEmpty);
      }
    });
  });

  group('contrast helpers', () {
    test('black on white is 21 and a colour on itself is 1', () {
      expect(contrastRatio(0xFF000000, 0xFFFFFFFF), closeTo(21, 0.01));
      expect(contrastRatio(0xFF8AB4F8, 0xFF8AB4F8), closeTo(1, 1e-9));
    });

    test('composite reaches both ends', () {
      expect(composite(0xFF123456, 0xFFFFFFFF, 1), 0xFF123456);
      expect(composite(0xFF123456, 0xFFFFFFFF, 0), 0xFFFFFFFF);
    });
  });

  group('glassFloor', () {
    test('keeps every text colour readable over every backdrop', () {
      for (final style in ColorStyle.values) {
        for (final seed in seeds) {
          for (final dark in [true, false]) {
            final t = MaterialYouTones.from(seed, style: style, dark: dark);
            final text = [t.onSurface, t.onSurfaceVariant];
            final floor = glassFloor(fill: t.surfaceContainer, text: text);
            expect(floor, inInclusiveRange(0, 1));
            for (final backdrop in glassWorstBackdrops) {
              final behind = composite(t.surfaceContainer, backdrop, floor);
              for (final colour in text) {
                expect(
                  contrastRatio(colour, behind),
                  greaterThanOrEqualTo(4.5),
                  reason: '$style ${seed.toRadixString(16)} dark=$dark',
                );
              }
            }
          }
        }
      }
    });

    test('is the least such opacity, within one 8-bit step', () {
      final t = MaterialYouTones.from(0xFF8AB4F8);
      final text = [t.onSurface, t.onSurfaceVariant];
      final floor = glassFloor(fill: t.surfaceContainer, text: text);
      final lower = floor - 1 / 255;
      final stillReadable = glassWorstBackdrops.every((backdrop) {
        final behind = composite(t.surfaceContainer, backdrop, lower);
        return text.every((c) => contrastRatio(c, behind) >= 4.5);
      });
      expect(stillReadable, isFalse);
    });

    test('dark glass needs real opacity: it is not see-through', () {
      final t = MaterialYouTones.from(0xFF8AB4F8);
      final floor = glassFloor(
        fill: t.surfaceContainer,
        text: [t.onSurface, t.onSurfaceVariant],
      );
      expect(floor, greaterThan(0.4));
      expect(floor, lessThan(1));
    });

    test('returns 1 when nothing can make the text readable', () {
      expect(glassFloor(fill: 0xFF777777, text: [0xFF787878]), 1);
    });

    test('a stronger requirement never lowers the floor', () {
      final t = MaterialYouTones.from(0xFFE53935);
      final text = [t.onSurfaceVariant];
      final a = glassFloor(fill: t.surfaceContainer, text: text);
      final b = glassFloor(
        fill: t.surfaceContainer,
        text: text,
        minContrast: 7,
      );
      expect(b, greaterThanOrEqualTo(a));
    });

    test('glassOpacity only ever raises the user setting', () {
      expect(glassOpacity(userOpacity: 0.3, floor: 0.7), 0.7);
      expect(glassOpacity(userOpacity: 0.9, floor: 0.7), 0.9);
      expect(glassOpacity(userOpacity: 2, floor: 0.7), 1);
    });
  });

  group('MaterialYouPreferences', () {
    test('round-trips and keeps unknown keys', () {
      final prefs = MaterialYouPreferences.fromJson({
        'colorStyle': 'vibrant',
        'launcher': 'fullScreen',
        'somethingElse': 42,
      });
      expect(prefs.colorStyle, ColorStyle.vibrant);
      expect(prefs.launcherFullScreen, isTrue);
      final json = prefs.mergeInto({'somethingElse': 42});
      expect(json['somethingElse'], 42);
      expect(json['colorStyle'], 'vibrant');
      expect(json['launcher'], 'fullScreen');
    });

    test('a broken file gives the defaults', () {
      final prefs = MaterialYouPreferences.fromJson({
        'colorStyle': 7,
        'launcher': ['x'],
      });
      expect(prefs.colorStyle, ColorStyle.tonalSpot);
      expect(prefs.launcherFullScreen, isFalse);
    });
  });
}
