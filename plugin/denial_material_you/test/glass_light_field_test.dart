import 'dart:math' as math;

import 'package:denial_material_you/src/widgets/glass_light_math.dart';
import 'package:test/test.dart';

void main() {
  group('GlassLightField math', () {
    test('computes exact active pointer angles and distance attenuation', () {
      // Pointer directly to the right -> angle 0, close -> intensity 1.0
      final right = computeActiveGlassLight(
        centerX: 500,
        centerY: 300,
        pointerX: 550,
        pointerY: 300,
      );
      expect(right.angle, closeTo(0.0, 1e-6));
      expect(right.intensity, closeTo(1.0, 1e-6));

      // Pointer directly above -> angle -pi/2
      final up = computeActiveGlassLight(
        centerX: 500,
        centerY: 300,
        pointerX: 500,
        pointerY: 100,
      );
      expect(up.angle, closeTo(-math.pi / 2, 1e-6));
      expect(up.intensity, closeTo(1.1 - 200 / 900, 1e-6));

      // Very far pointer clamps intensity floor at 0.35
      final far = computeActiveGlassLight(
        centerX: 0,
        centerY: 0,
        pointerX: 2000,
        pointerY: 0,
      );
      expect(far.intensity, closeTo(0.35, 1e-6));
    });

    test('tracks active pointer < 2.5s then drifts at 14 deg/s at >= 2.5s', () {
      final model = GlassLightModel(initialAngle: 0.0);
      model.recordPointer(600, 300);
      expect(model.isPointerActive, isTrue);

      final activeSample = model.sampleAt(500, 300);
      expect(activeSample.angle, closeTo(0.0, 1e-6));

      // Still active at 2.0 s
      model.step(2.0);
      expect(model.isPointerActive, isTrue);

      // Crosses 2.5 s idle threshold -> ambient drift
      model.step(0.6);
      expect(model.isPointerActive, isFalse);

      final angleBefore = model.ambientAngle;
      // Drift for 1 full second in 30 Hz steps
      for (var i = 0; i < 30; i++) {
        model.step(1.0 / 30.0);
      }
      final delta = model.ambientAngle - angleBefore;
      expect(delta, closeTo(glassLightDriftRadPerSec, 1e-3));
      expect(model.ambientIntensity, closeTo(glassLightAmbientIntensity, 0.02));
    });

    test('clearPointer hands off immediately to ambient drift', () {
      final model = GlassLightModel(initialAngle: 0.5);
      model.recordPointer(100, 100);
      expect(model.isPointerActive, isTrue);

      model.clearPointer();
      expect(model.isPointerActive, isFalse);
      final sample = model.sampleAt(500, 500);
      expect(sample.angle, closeTo(0.5, 1e-6));
    });
  });
}
