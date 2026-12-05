import 'package:denial_material_you/src/mobile/mobile_math.dart';
import 'package:test/test.dart';

void _expectNoOverlaps(List<MobileRect> rects, String contextLabel) {
  for (var i = 0; i < rects.length; i++) {
    expect(
      rects[i].isValid,
      isTrue,
      reason: '$contextLabel rect[$i] must have positive size: ${rects[i]}',
    );
    for (var j = i + 1; j < rects.length; j++) {
      expect(
        rects[i].overlaps(rects[j]),
        isFalse,
        reason:
            '$contextLabel rect[$i] (${rects[i]}) overlaps '
            'rect[$j] (${rects[j]})',
      );
    }
  }
}

void main() {
  const expansionSteps = [0.0, 0.25, 0.5, 0.75, 1.0];

  group('Two-Step Accordion Split Shade zero-overlap & scale invariants', () {
    for (final entry in {
      'Phone Portrait (412x892)': MobileViewportGeometry.phonePortrait,
      'Phone Landscape (892x412)': MobileViewportGeometry.phoneLandscape,
      'Dual-Output (412x892 + 2560x1440)': MobileViewportGeometry.dualOutput,
    }.entries) {
      test('${entry.key}: zero-overlap rects across E = 0..1', () {
        for (final e in expansionSteps) {
          final shade = computeSplitShadeLayout(
            viewport: entry.value,
            expansion: e,
          );
          final controls = shade.controlsLayout;

          expect(
            controls.toggleScale,
            greaterThanOrEqualTo(SplitShadeMetrics.minToggleScale),
          );
          expect(
            controls.toggleScale,
            lessThanOrEqualTo(SplitShadeMetrics.maxToggleScale),
          );

          if (e == 0.0) {
            expect(controls.toggleRects, isEmpty);
          } else {
            expect(controls.toggleRects, hasLength(6));
          }

          _expectNoOverlaps(controls.allModuleRects, '${entry.key} E=$e');

          for (final rect in controls.allModuleRects) {
            expect(
              controls.sheetRect.containsRect(rect),
              isTrue,
              reason:
                  '${entry.key} E=$e module $rect escaped sheet '
                  '${controls.sheetRect}',
            );
          }
        }
      });
    }

    test('toggleScaleFor never drops below 0.86 even for clamped inputs', () {
      expect(SplitShadeMetrics.toggleScaleFor(-0.5), closeTo(0.86, 1e-9));
      expect(SplitShadeMetrics.toggleScaleFor(0.0), closeTo(0.86, 1e-9));
      expect(SplitShadeMetrics.toggleScaleFor(0.5), closeTo(0.93, 1e-9));
      expect(SplitShadeMetrics.toggleScaleFor(1.0), closeTo(1.0, 1e-9));
      expect(SplitShadeMetrics.toggleScaleFor(1.8), closeTo(1.0, 1e-9));
    });

    test('portrait vs landscape side-by-side breakpoint (width >= 680)', () {
      final portrait = computeSplitShadeLayout(
        viewport: MobileViewportGeometry.phonePortrait,
        expansion: 1.0,
      );
      expect(portrait.isSideBySide, isFalse);
      expect(portrait.controlsLayout.sheetRect.width, 412.0);
      expect(portrait.pullLength, 420.0);
      expect(portrait.bottomCornerRadius, 32.0);

      final landscape = computeSplitShadeLayout(
        viewport: MobileViewportGeometry.phoneLandscape,
        expansion: 1.0,
      );
      expect(landscape.isSideBySide, isTrue);
      expect(
        landscape.notificationsSheetRect.overlaps(
          landscape.controlsLayout.sheetRect,
        ),
        isFalse,
      );
      expect(
        landscape.notificationsSheetRect.right,
        lessThan(landscape.controlsLayout.sheetRect.left),
      );
    });

    test('left 0..50% opens Notifications, right 50..100% opens Controls', () {
      expect(SplitShadeMetrics.isControlsPullZone(0.0), isFalse);
      expect(SplitShadeMetrics.isControlsPullZone(0.49), isFalse);
      expect(SplitShadeMetrics.isControlsPullZone(0.50), isTrue);
      expect(SplitShadeMetrics.isControlsPullZone(0.95), isTrue);
    });
  });
}
