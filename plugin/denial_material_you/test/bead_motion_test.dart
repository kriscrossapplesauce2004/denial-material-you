import 'dart:math' as math;

import 'package:denial_material_you/src/widgets/bead_math.dart';
import 'package:denial_material_you/src/widgets/liquid_physics.dart';
import 'package:denial_material_you/src/widgets/theme_reveal_math.dart';
import 'package:test/test.dart';

void main() {
  group('BeadBody geometry (bead_math)', () {
    test('starts as a 44x44 circular bead directly under anchorX at g = 0', () {
      final frame = evaluateBeadFrame(
        grow: 0.0,
        targetWidth: 392,
        targetHeight: 520,
        anchorX: 340,
      );
      expect(frame.width, closeTo(44.0, 1e-6));
      expect(frame.height, closeTo(44.0, 1e-6));
      expect(frame.left, closeTo(340 - 22.0, 1e-6));
      expect(frame.corners.topLeft, closeTo(22.0, 1e-6));
      expect(frame.corners.bottomRight, closeTo(22.0, 1e-6));
      expect(frame.overshootPx, 0.0);
    });

    test('reaches full width early at g = 0.38 like a liquid curtain', () {
      final frame = evaluateBeadFrame(
        grow: 0.38,
        targetWidth: 392,
        targetHeight: 520,
        anchorX: 340,
      );
      expect(frame.width, closeTo(392.0, 1e-6));
      expect(frame.left, closeTo(0.0, 1e-6));
      expect(frame.height, lessThan(520.0));
      expect(frame.height, greaterThan(44.0));
    });

    test('overshoots vertically with overshootStretch(g) when g > 1.0', () {
      final atRest = evaluateBeadFrame(
        grow: 1.0,
        targetWidth: 392,
        targetHeight: 500,
        anchorX: 340,
        targetCorners: const BeadCorners.circular(28),
      );
      expect(atRest.width, closeTo(392.0, 1e-6));
      expect(atRest.height, closeTo(500.0, 1e-6));
      expect(atRest.corners.topLeft, closeTo(28.0, 1e-6));
      expect(atRest.overshootPx, 0.0);

      final overshoot = evaluateBeadFrame(
        grow: 1.1,
        targetWidth: 392,
        targetHeight: 500,
        anchorX: 340,
      );
      // overshootStretch(1.1) = 0.1 * 500 * 0.28 = 14.0 px
      expect(overshoot.overshootPx, closeTo(14.0, 1e-6));
      expect(overshoot.height, closeTo(514.0, 1e-6));
      expect(overshoot.width, closeTo(392.0, 1e-6));
    });

    test('anchorX clamps safely within panel bounds', () {
      final leftEdge = evaluateBeadFrame(
        grow: 0.0,
        targetWidth: 300,
        targetHeight: 400,
        anchorX: -50,
      );
      expect(leftEdge.left, 0.0);

      final rightEdge = evaluateBeadFrame(
        grow: 0.0,
        targetWidth: 300,
        targetHeight: 400,
        anchorX: 999,
      );
      expect(rightEdge.left, closeTo(300 - 44.0, 1e-6));
    });

    test('LiquidTuning.growIn drives BeadBody smoothly through overshoot', () {
      final spring = LiquidTuning.growIn()..target = 1.0;
      var maxHeight = 0.0;
      for (var i = 0; i < 120; i++) {
        spring.step(1 / 120);
        final f = evaluateBeadFrame(
          grow: spring.value,
          targetWidth: 392,
          targetHeight: 480,
          anchorX: 350,
        );
        maxHeight = math.max(maxHeight, f.height);
      }
      expect(maxHeight, greaterThan(480.0));
      expect(spring.resting(0.01), isTrue);
    });
  });

  group('EdgeWaveReveal math', () {
    test('curtain progress stays 0 before sectionTop and reaches 1 after', () {
      expect(
        edgeWaveCurtainProgress(edgeY: 40, sectionTop: 60, sectionBottom: 140),
        0.0,
      );
      final mid = edgeWaveCurtainProgress(
        edgeY: 103,
        sectionTop: 60,
        sectionBottom: 140,
      );
      expect(mid, inExclusiveRange(0.2, 0.8));
      expect(
        edgeWaveCurtainProgress(edgeY: 150, sectionTop: 60, sectionBottom: 140),
        1.0,
      );
    });

    test(
      'hides below 0.02 and maps progress to scale 0.68..1.0, dy -14..0',
      () {
        final hidden = evaluateEdgeWaveTransform(0.01);
        expect(hidden.visible, isFalse);

        final shown = evaluateEdgeWaveTransform(0.02);
        expect(shown.visible, isTrue);

        final rest = evaluateEdgeWaveTransform(1.0);
        expect(rest.visible, isTrue);
        expect(rest.scale, closeTo(1.0, 1e-6));
        expect(rest.dy, closeTo(0.0, 1e-6));

        final start = evaluateEdgeWaveTransform(0.0);
        expect(start.scale, closeTo(0.68, 1e-6));
        expect(start.dy, closeTo(-14.0, 1e-6));
      },
    );
  });

  group('ThemeRevealWavefront math', () {
    test('maxCornerDistance finds farthest corner accurately', () {
      // Origin at top-left (0, 0) on 1920x1080 -> hypot(1920, 1080)
      expect(
        themeRevealMaxCornerDistance(
          width: 1920,
          height: 1080,
          originX: 0,
          originY: 0,
        ),
        closeTo(math.sqrt(1920 * 1920 + 1080 * 1080), 1e-6),
      );
      // Origin at center (500, 500) on 1000x1000 -> hypot(500, 500)
      expect(
        themeRevealMaxCornerDistance(
          width: 1000,
          height: 1000,
          originX: 500,
          originY: 500,
        ),
        closeTo(math.sqrt(500 * 500 + 500 * 500), 1e-6),
      );
    });

    test('wavefront expands on slideIn and rests cleanly', () {
      final wave = ThemeRevealWavefront();
      expect(wave.active, isFalse);
      wave.trigger(originX: 1800, originY: 18);
      expect(wave.active, isTrue);
      expect(wave.ringStrength(), closeTo(1.0, 1e-6));

      var rested = false;
      for (var i = 0; i < 240; i++) {
        if (wave.step(1 / 120)) {
          rested = true;
          break;
        }
      }
      expect(rested, isTrue);
      expect(wave.active, isFalse);
      expect(wave.ringStrength(), 0.0);
    });

    test('reduced motion settles instantaneously without becoming active', () {
      final wave = ThemeRevealWavefront();
      wave.trigger(originX: 100, originY: 100, reduceMotion: true);
      expect(wave.active, isFalse);
      expect(wave.progress, 1.0);
    });
  });
}
