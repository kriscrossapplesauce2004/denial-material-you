import 'package:denial_material_you/src/color/scheme.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:denial_material_you/src/widgets/liquid_physics.dart';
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
  test('a panel is as soft in green as in blue', () {
    int light(int seed) =>
        MaterialYouTones.from(seed, dark: false).accent88;
    // Blue is the reference and stays; rose is a little louder than it.
    double kept(int seed) =>
        Hct.fromInt(calmSurface(light(seed))).chroma /
        Hct.fromInt(light(seed)).chroma;
    expect(calmSurface(light(0xFF4C8DF6)), light(0xFF4C8DF6));
    expect(kept(0xFFB4637A), greaterThan(0.65));
    expect(kept(0xFF5E8C51), lessThan(kept(0xFFB4637A)));
    for (final seed in [0xFF5E8C51, 0xFFFDD835]) {
      final loud = light(seed);
      final calm = calmSurface(loud);
      expect(calm, isNot(loud));
      expect(Hct.fromInt(calm).chroma, lessThan(Hct.fromInt(loud).chroma));
      expect(Hct.fromInt(calm).chroma, greaterThan(8), reason: 'still tinted');
      expect(Hct.fromInt(calm).tone, closeTo(Hct.fromInt(loud).tone, 1.5));
    }
  });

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

    test('Content style matches SchemeContent reference exactly', () {
      for (final seed in seeds) {
        for (final dark in [true, false]) {
          final ours = MaterialYouTones.from(
            seed,
            style: ColorStyle.content,
            dark: dark,
          );
          final reference = SchemeContent(
            sourceColorHct: Hct.fromInt(seed),
            isDark: dark,
            contrastLevel: 0,
          );
          expect(ours.primary, reference.primary);
          expect(ours.tertiary, reference.tertiary);
          expect(ours.surfaceContainer, reference.surfaceContainer);
        }
      }
    });

    test('every style and contrast level gives readable text on surfaces', () {
      for (final style in ColorStyle.values) {
        for (final contrast in ContrastMode.values) {
          for (final seed in seeds) {
            for (final dark in [true, false]) {
              final t = MaterialYouTones.from(
                seed,
                style: style,
                dark: dark,
                contrast: contrast.level,
              );
              expect(
                contrastRatio(t.onSurface, t.surfaceContainer),
                greaterThanOrEqualTo(4.5),
                reason: '$style $contrast ${seed.toRadixString(16)} dark=$dark',
              );
              expect(
                contrastRatio(t.onPrimary, t.primary),
                greaterThanOrEqualTo(4.5),
                reason: '$style $contrast ${seed.toRadixString(16)} dark=$dark',
              );
            }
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

  group('ColorStyle and ContrastMode', () {
    test('parses its own keys and falls back to Soft', () {
      for (final style in ColorStyle.values) {
        expect(ColorStyle.parse(style.key), style);
      }
      expect(ColorStyle.parse('nonsense'), ColorStyle.tonalSpot);
      expect(ColorStyle.parse(null), ColorStyle.tonalSpot);
      expect(ColorStyle.parse(3), ColorStyle.tonalSpot);
    });

    test('ContrastMode parses keys and falls back to standard', () {
      for (final mode in ContrastMode.values) {
        expect(ContrastMode.parse(mode.key), mode);
      }
      expect(ContrastMode.parse('unknown'), ContrastMode.standard);
      expect(ContrastMode.parse(null), ContrastMode.standard);
    });

    test('labels are plain words without internals', () {
      for (final style in ColorStyle.values) {
        expect(style.label.toLowerCase(), isNot(contains('tonal')));
        expect(style.label.trim(), isNotEmpty);
      }
      for (final mode in ContrastMode.values) {
        expect(mode.label.trim(), isNotEmpty);
      }
    });
  });

  group('MyColorScheme and GlassTier readability floors', () {
    test('every glass tier keeps text readable over its blurred backdrops', () {
      for (final style in ColorStyle.values) {
        for (final seed in [
          0xFF8AB4F8,
          0xFFE53935,
          0xFF6750A4,
          0xFF000000,
          0xFFFFFFFF,
        ]) {
          for (final dark in [true, false]) {
            final scheme = MyColorScheme.fromSeed(
              seed,
              style: style,
              dark: dark,
            );
            for (final tier in GlassTier.values) {
              final fill = scheme.fillFor(tier);
              final floor = scheme.floorFor(tier);
              expect(floor, inInclusiveRange(0, 1));
              final backdrops = glassBackdropsFor(tier, dark: dark);
              for (final backdrop in backdrops) {
                final behind = composite(fill, backdrop, floor);
                expect(
                  contrastRatio(scheme.tones.onSurface, behind),
                  greaterThanOrEqualTo(tier.minContrast),
                  reason: '$style $tier ${seed.toRadixString(16)} dark=$dark',
                );
              }
            }
          }
        }
      }
    });

    test(
      'dark tinted glass stays genuinely translucent (never muddy opaque)',
      () {
        final scheme = MyColorScheme.fromSeed(0xFF6B3F73, dark: true);
        expect(scheme.barFloor, inInclusiveRange(0.30, 0.58));
        expect(scheme.panelFloor, inInclusiveRange(0.38, 0.65));
        expect(scheme.menuFloor, inInclusiveRange(0.48, 0.76));
        expect(scheme.pillFloor, inInclusiveRange(0.15, 0.48));
        expect(GlassTier.panel.defaultRadius, 28);
        expect(GlassTier.menu.defaultRadius, 20);
        expect(GlassTier.bar.defaultRadius, 0);
        expect(GlassTier.pill.defaultRadius, 999);
      },
    );

    test(
      'light tinted glass stays frosted and readable over dark wallpaper',
      () {
        final scheme = MyColorScheme.fromSeed(0xFF6B3F73, dark: false);
        expect(scheme.barFloor, inInclusiveRange(0.45, 0.72));
        expect(scheme.panelFloor, inInclusiveRange(0.50, 0.75));
        expect(
          contrastRatio(
            scheme.tones.onSurface,
            composite(scheme.panelFill, 0xFF000000, scheme.panelFloor),
          ),
          greaterThanOrEqualTo(4.5),
        );
      },
    );

    test('shellRoles produces WCAG AA readable shell surfaces', () {
      for (final seed in seeds) {
        for (final dark in [true, false]) {
          final scheme = MyColorScheme.fromSeed(seed, dark: dark);
          final roles = scheme.shellRoles();
          expect(roles.dark, dark);
          expect(
            contrastRatio(roles.textPrimary, roles.background | 0xFF000000),
            greaterThanOrEqualTo(7.0),
          );
          expect(
            contrastRatio(
              roles.textSecondary,
              roles.surfaceContainer | 0xFF000000,
            ),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            contrastRatio(roles.panelText, roles.panelBackground | 0xFF000000),
            greaterThanOrEqualTo(4.5),
          );
        }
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

    test('blendArgb interpolates channels accurately', () {
      expect(blendArgb(0xFF000000, 0xFFFFFFFF, 0), 0xFF000000);
      expect(blendArgb(0xFF000000, 0xFFFFFFFF, 1), 0xFFFFFFFF);
      expect(blendArgb(0xFF000000, 0xFFFFFFFF, 0.5), 0xFF808080);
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

  group('LiquidSpring and LiquidTuning', () {
    test('growIn overshoots (~10%) and settles cleanly', () {
      final s = LiquidTuning.growIn(0)..target = 1;
      var peak = 0.0;
      for (var i = 0; i < 120; i++) {
        s.step(1 / 60);
        if (s.value > peak) peak = s.value;
      }
      expect(peak, greaterThan(1.06));
      expect(peak, lessThan(1.16));
      expect(s.resting(0.002), isTrue);
    });

    test('growOut is critically damped and never overshoots', () {
      final s = LiquidTuning.growOut(1)..target = 0;
      var minVal = 1.0;
      for (var i = 0; i < 90; i++) {
        s.step(1 / 60);
        if (s.value < minVal) minVal = s.value;
      }
      expect(minVal, greaterThanOrEqualTo(-0.001));
      expect(s.resting(0.002), isTrue);
    });

    test('sub-stepping stays stable even with huge frame dt', () {
      final s = LiquidTuning.grab(0)..target = 1;
      for (var i = 0; i < 60; i++) {
        s.step(1.0); // Clamped to maxFrameDt and sub-stepped at 1/480s.
      }
      expect(s.value.isFinite, isTrue);
      expect(s.value, closeTo(1.0, 0.01));
    });

    test('liquid helper curves match LIQUID_MOTION spec', () {
      expect(LiquidTuning.surfaceTarget(1000), 14.0);
      expect(LiquidTuning.surfaceTarget(-1000), -14.0);
      expect(LiquidTuning.rubberBand(0), 0.0);
      expect(LiquidTuning.rubberBand(60), closeTo(14.0, 0.01));
      expect(LiquidTuning.rubberBand(10000), lessThan(28.0));
      expect(LiquidTuning.stretchWidthScale(0), 1.0);
      expect(LiquidTuning.stretchWidthScale(10), closeTo(0.97, 1e-6));
      expect(LiquidTuning.stretchWidthScale(100), closeTo(0.955, 1e-6));
      expect(LiquidTuning.contentReveal(0.50), 0.0);
      expect(LiquidTuning.contentReveal(0.75), closeTo(0.5, 1e-6));
      expect(LiquidTuning.contentReveal(0.95), 1.0);
    });
  });

  group('MaterialYouPreferences', () {
    test('round-trips all fields and keeps unknown keys', () {
      final prefs = MaterialYouPreferences.fromJson({
        'colorStyle': 'vibrant',
        'contrast': 'medium',
        'launcher': 'fullScreen',
        'pinnedApps': ['files', 'music'],
        'touchDensity': true,
        'somethingElse': 42,
      });
      expect(prefs.colorStyle, ColorStyle.vibrant);
      expect(prefs.contrast, ContrastMode.medium);
      expect(prefs.launcherFullScreen, isTrue);
      expect(prefs.pinnedApps, ['files', 'music']);
      expect(prefs.touchDensity, isTrue);
      final json = prefs.mergeInto({'somethingElse': 42});
      expect(json['somethingElse'], 42);
      expect(json['colorStyle'], 'vibrant');
      expect(json['contrast'], 'medium');
      expect(json['launcher'], 'fullScreen');
      expect(json['touchDensity'], isTrue);
    });

    test('a broken file gives the defaults', () {
      final prefs = MaterialYouPreferences.fromJson({
        'colorStyle': 7,
        'contrast': 99,
        'launcher': ['x'],
        'touchDensity': 'yes',
      });
      expect(prefs.colorStyle, ColorStyle.tonalSpot);
      expect(prefs.contrast, ContrastMode.standard);
      expect(prefs.launcherFullScreen, isFalse);
      expect(prefs.touchDensity, isNull);
    });
  });
}
