import 'package:denial_material_you/src/mobile/mobile_math.dart';
import 'package:test/test.dart';

void _expectNoOverlaps(List<MobileRect> rects, String label) {
  for (var i = 0; i < rects.length; i++) {
    expect(rects[i].isValid, isTrue, reason: '$label rect[$i] invalid');
    for (var j = i + 1; j < rects.length; j++) {
      expect(
        rects[i].overlaps(rects[j]),
        isFalse,
        reason: '$label rect[$i] (${rects[i]}) overlaps rect[$j] (${rects[j]})',
      );
    }
  }
}

void main() {
  group('Phone Home grid & ShellHomeWidget spans across topologies', () {
    test(
      'places 2x1, 2x2, and 4x2 widget spans with zero overlap in portrait',
      () {
        final layout = computeHomeGridLayout(
          viewport: MobileViewportGeometry.phonePortrait,
          widgets: const [
            HomeWidgetSlotRequest(id: 'w_4x2', span: HomeWidgetSpan.s4x2),
            HomeWidgetSlotRequest(id: 'w_2x2', span: HomeWidgetSpan.s2x2),
            HomeWidgetSlotRequest(id: 'w_2x1', span: HomeWidgetSpan.s2x1),
          ],
          iconCount: 6,
        );

        expect(layout.columns, 4);
        expect(layout.rows, 5);
        expect(layout.widgetPlacements, hasLength(3));
        expect(layout.searchPillRect.height, 52.0);
        expect(layout.medallionDiameter, 54.0);

        _expectNoOverlaps([
          layout.glanceRect,
          for (final w in layout.widgetPlacements) w.rect,
          ...layout.iconSlots,
          layout.pageIndicatorRect,
          layout.dockRect,
          layout.searchPillRect,
        ], 'Portrait Home');
      },
    );

    test('adapts to Phone landscape (892x412) and Dual-Output topologies', () {
      final landscape = computeHomeGridLayout(
        viewport: MobileViewportGeometry.phoneLandscape,
        widgets: const [
          HomeWidgetSlotRequest(id: 'w_2x2', span: HomeWidgetSpan.s2x2),
          HomeWidgetSlotRequest(id: 'w_2x1', span: HomeWidgetSpan.s2x1),
        ],
        iconCount: 8,
      );
      expect(landscape.columns, 6);
      expect(landscape.rows, 3);
      _expectNoOverlaps([
        landscape.glanceRect,
        for (final w in landscape.widgetPlacements) w.rect,
        ...landscape.iconSlots,
        landscape.pageIndicatorRect,
        landscape.dockRect,
        landscape.searchPillRect,
      ], 'Landscape Home');

      final dual = computeHomeGridLayout(
        viewport: MobileViewportGeometry.dualOutput,
        widgets: const [
          HomeWidgetSlotRequest(id: 'w_4x2', span: HomeWidgetSpan.s4x2),
        ],
        iconCount: 8,
      );
      expect(dual.columns, 4);
      expect(dual.widgetPlacements, hasLength(1));
    });

    test('A-Z thumb scrubber maps endpoints cleanly and dot stretches', () {
      expect(MobileHomeMetrics.scrubberLetterForY(0, 500), 'A');
      expect(MobileHomeMetrics.scrubberLetterForY(500, 500), 'Z');
      expect(MobileHomeMetrics.scrubberLetterForY(250, 500), anyOf('M', 'N'));

      expect(MobileHomeMetrics.pageIndicatorDotWidth(0.0), 6.0);
      expect(MobileHomeMetrics.pageIndicatorDotWidth(1.0), 24.0);
    });
  });

  group('Recents 0.63x deck, catch squash, and gesture handle', () {
    test('0.63x cards have 16px gap, 48px icon, and ZERO Clear all button', () {
      final portraitDeck = computeRecentsDeckLayout(
        viewport: MobileViewportGeometry.phonePortrait,
        cardCount: 3,
      );
      expect(portraitDeck.scale, closeTo(0.63, 1e-9));
      expect(portraitDeck.cardGap, 16.0);
      expect(portraitDeck.hasClearAllButton, isFalse);
      expect(portraitDeck.cards, hasLength(3));
      expect(portraitDeck.cards[0].iconRect.width, 48.0);
      expect(portraitDeck.cards[0].moveToMonitorRect, isNull);
      expect(
        portraitDeck.cards[1].cardRect.left -
            portraitDeck.cards[0].cardRect.right,
        closeTo(16.0, 1e-6),
      );

      final dualDeck = computeRecentsDeckLayout(
        viewport: MobileViewportGeometry.dualOutput,
        cardCount: 2,
      );
      expect(dualDeck.hasClearAllButton, isFalse);
      expect(dualDeck.cards[0].moveToMonitorRect, isNotNull);
      expect(dualDeck.cards[0].moveToMonitorRect!.isValid, isTrue);
    });

    test('home-return icon catch squash reaches scale(1.16, 0.86)', () {
      final rest = RecentsMetrics.catchSquash(0.0);
      expect(rest.scaleX, 1.0);
      expect(rest.scaleY, 1.0);

      final peak = RecentsMetrics.catchSquash(1.0);
      expect(peak.scaleX, closeTo(1.16, 1e-9));
      expect(peak.scaleY, closeTo(0.86, 1e-9));

      final restHandle = RecentsMetrics.gestureHandleSize(0.0);
      expect(restHandle.width, 118.0);
      expect(restHandle.height, 5.0);
      final heldHandle = RecentsMetrics.gestureHandleSize(1.0);
      expect(heldHandle.width, 140.0);
      expect(heldHandle.height, 6.0);
    });
  });

  group('Lock / AOD variable-font interpolation and PIN shake spring', () {
    test('interpolates RobotoFlex wght smoothly from 800 -> 150', () {
      expect(LockAodMath.robotoFlexWeightForAod(0.0), 800.0);
      expect(LockAodMath.robotoFlexWeightForAod(0.5), 475.0);
      expect(LockAodMath.robotoFlexWeightForAod(1.0), 150.0);

      expect(LockAodMath.pinKeyRadius(0.0), 36.0);
      expect(LockAodMath.pinKeyRadius(1.0), 24.0);
    });

    test('PIN wrong-attempt spring oscillates both sides and settles to 0', () {
      final shake = PinShakeSpring();
      expect(shake.resting, isTrue);

      shake.trigger();
      var sawPositive = false;
      var sawNegative = false;
      for (var i = 0; i < 180; i++) {
        shake.step(1 / 120);
        if (shake.offsetX > 4.0) sawPositive = true;
        if (shake.offsetX < -4.0) sawNegative = true;
      }

      expect(sawPositive, isTrue);
      expect(sawNegative, isTrue);
      expect(shake.offsetX.abs(), lessThan(0.5));
    });
  });
}
