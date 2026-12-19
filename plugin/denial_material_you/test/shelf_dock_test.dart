import 'package:denial_material_you/src/bar/bar_math.dart';
import 'package:denial_material_you/src/bar/shelf_motion_math.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:test/test.dart';

void main() {
  group('ShelfMetrics Googlebook shelf geometry', () {
    test('a solid bar with no floating margins', () {
      expect(ShelfMetrics.height, inInclusiveRange(48.0, 60.0));
      expect(ShelfMetrics.topPadding + ShelfMetrics.bottomMargin, 0);
    });

    test('icon sizes are ordered and default is the fallback', () {
      final sizes = ShelfSizes.named('default');
      expect(sizes.disc, 38);
      expect(sizes.slot, greaterThan(sizes.disc));
      expect(sizes.icon, lessThan(sizes.disc));
      expect(ShelfSizes.named('bogus').disc, sizes.disc);
      expect(ShelfSizes.named('compact').disc, lessThan(ShelfSizes.named('small').disc));
      expect(ShelfSizes.named('small').disc, lessThan(sizes.disc));
      expect(ShelfSizes.named('large').disc, greaterThan(sizes.disc));
      expect(ShelfSizes.named('xlarge').disc, greaterThan(ShelfSizes.named('large').disc));
    });

    test('spacing presets expand slot width monotonically', () {
      final tight = ShelfSizes.named('default', spacing: 'tight');
      final normal = ShelfSizes.named('default', spacing: 'normal');
      final relaxed = ShelfSizes.named('default', spacing: 'relaxed');
      final airy = ShelfSizes.named('default', spacing: 'airy');
      expect(tight.slot, lessThan(normal.slot));
      expect(normal.slot, lessThan(relaxed.slot));
      expect(relaxed.slot, lessThan(airy.slot));
    });

    test('floating bar height caps disc size so it never overflows', () {
      final floatingXl = ShelfSizes.named('xlarge', barHeight: 48.0);
      expect(floatingXl.disc, lessThanOrEqualTo(42.0));
      expect(floatingXl.barHeight, 48.0);
    });

    test('every disc size leaves room for the running dash', () {
      for (final name in ['small', 'default', 'large']) {
        final disc = ShelfSizes.named(name).disc;
        final discBottom = (ShelfMetrics.height + disc) / 2;
        const dashTop =
            ShelfMetrics.height -
            ShelfMetrics.dashBottom -
            ShelfMetrics.dashHeight;
        expect(dashTop, greaterThanOrEqualTo(discBottom), reason: name);
      }
    });

    test('strip width adds the divider only when separated', () {
      expect(ShelfMetrics.stripWidth(0, separated: false, slot: 71), 0);
      expect(ShelfMetrics.stripWidth(3, separated: false, slot: 71), 213);
      expect(
        ShelfMetrics.stripWidth(3, separated: true, slot: 71),
        213 + ShelfMetrics.divider,
      );
    });
  });

  group('Taskbar animation math', () {
    test('wave magnification peaks under cursor, decays smoothly and is symmetric', () {
      const slot = 58.0;
      const center = 300.0;

      final rest = computeWaveMagnification(
        pointerX: null,
        itemCenterX: center,
        slotWidth: slot,
      );
      expect(rest.scale, 1.0);
      expect(rest.liftY, 0.0);
      expect(rest.spreadX, 0.0);

      final direct = computeWaveMagnification(
        pointerX: center,
        itemCenterX: center,
        slotWidth: slot,
      );
      expect(direct.scale, closeTo(1.34, 0.001));
      expect(direct.liftY, closeTo(-11.0, 0.001));
      expect(direct.spreadX, 0.0);

      final leftNeighbor = computeWaveMagnification(
        pointerX: center,
        itemCenterX: center - slot,
        slotWidth: slot,
      );
      final rightNeighbor = computeWaveMagnification(
        pointerX: center,
        itemCenterX: center + slot,
        slotWidth: slot,
      );
      expect(leftNeighbor.scale, greaterThan(1.0));
      expect(leftNeighbor.scale, lessThan(direct.scale));
      expect(leftNeighbor.scale, closeTo(rightNeighbor.scale, 0.0001));
      expect(leftNeighbor.spreadX, lessThan(0));
      expect(rightNeighbor.spreadX, closeTo(-leftNeighbor.spreadX, 0.0001));

      final far = computeWaveMagnification(
        pointerX: center,
        itemCenterX: center + slot * 4,
        slotWidth: slot,
      );
      expect(far.scale, 1.0);
      expect(far.liftY, 0.0);
    });

    test('launch bounce squashes on takeoff, jumps, damps and returns to rest', () {
      expect(computeLaunchBounce(0.0).offsetY, 0.0);
      expect(computeLaunchBounce(1.0).offsetY, 0.0);

      final takeoff = computeLaunchBounce(0.04);
      expect(takeoff.scaleX, greaterThan(1.0));
      expect(takeoff.scaleY, lessThan(1.0));

      final hop1 = computeLaunchBounce(0.28);
      final hop2 = computeLaunchBounce(0.63);
      final hop3 = computeLaunchBounce(0.89);
      expect(hop1.offsetY, lessThan(hop2.offsetY));
      expect(hop2.offsetY, lessThan(hop3.offsetY));
      expect(hop3.offsetY, lessThan(0.0));
    });

    test('launch wiggle and pulse ring vanish cleanly at boundaries', () {
      expect(computeLaunchWiggle(0.0), 0.0);
      expect(computeLaunchWiggle(1.0), 0.0);
      expect(computeLaunchWiggle(0.22).abs(), greaterThan(0.01));

      expect(computePulseRing(0.0).opacity, 0.0);
      expect(computePulseRing(1.0).opacity, 0.0);
      final mid = computePulseRing(0.4);
      expect(mid.opacity, greaterThan(0.0));
      expect(mid.scale, greaterThan(1.0));

      final delayedEarly = computePulseRing(0.2, delay: 0.28);
      expect(delayedEarly.opacity, 0.0);
      final delayedMid = computePulseRing(0.6, delay: 0.28);
      expect(delayedMid.opacity, greaterThan(0.0));
    });

    test('spring presets tune stiffness and damping ratio', () {
      final fluid = shelfSpringParams('fluid');
      final snappy = shelfSpringParams('snappy');
      final bouncy = shelfSpringParams('bouncy');
      final reduced = shelfSpringParams('reduced');
      expect(snappy.stiffness, greaterThan(fluid.stiffness));
      expect(bouncy.dampingRatio, lessThan(fluid.dampingRatio));
      expect(reduced.dampingRatio, 1.0);
      expect(shelfSpringParams('unknown').stiffness, fluid.stiffness);
    });
  });

  group('Smart intellihide geometry', () {
    const baseWindows = [
      ShelfWindowFootprint(
        monitorId: 1,
        workspaceId: 1,
        minimized: false,
        maximized: false,
        fullscreen: false,
        top: 100,
        height: 600,
      ),
    ];

    test('stays visible when windows do not reach the taskbar', () {
      expect(
        shouldIntellihideShelf(
          windows: baseWindows,
          monitorId: 1,
          activeWorkspaceId: 1,
          outputBottom: 1080,
          shelfHeight: 52,
        ),
        isFalse,
      );
    });

    test('hides when a window overlaps the taskbar strip or is maximized', () {
      expect(
        shouldIntellihideShelf(
          windows: const [
            ShelfWindowFootprint(
              monitorId: 1,
              workspaceId: 1,
              minimized: false,
              maximized: false,
              fullscreen: false,
              top: 500,
              height: 550,
            ),
          ],
          monitorId: 1,
          activeWorkspaceId: 1,
          outputBottom: 1080,
          shelfHeight: 52,
        ),
        isTrue,
      );
      expect(
        shouldIntellihideShelf(
          windows: const [
            ShelfWindowFootprint(
              monitorId: 1,
              workspaceId: 1,
              minimized: false,
              maximized: true,
              fullscreen: false,
              top: 0,
              height: 900,
            ),
          ],
          monitorId: 1,
          activeWorkspaceId: 1,
          outputBottom: 1080,
          shelfHeight: 52,
        ),
        isTrue,
      );
    });

    test('ignores minimized, other-workspace and other-monitor windows', () {
      expect(
        shouldIntellihideShelf(
          windows: const [
            ShelfWindowFootprint(
              monitorId: 1,
              workspaceId: 1,
              minimized: true,
              maximized: true,
              fullscreen: false,
              top: 0,
              height: 1080,
            ),
            ShelfWindowFootprint(
              monitorId: 1,
              workspaceId: 2,
              minimized: false,
              maximized: true,
              fullscreen: false,
              top: 0,
              height: 1080,
            ),
            ShelfWindowFootprint(
              monitorId: 2,
              workspaceId: 1,
              minimized: false,
              maximized: true,
              fullscreen: false,
              top: 0,
              height: 1080,
            ),
          ],
          monitorId: 1,
          activeWorkspaceId: 1,
          outputBottom: 1080,
          shelfHeight: 52,
        ),
        isFalse,
      );
    });
  });

  group('Taskbar preferences persistence', () {
    test('roundtrips every taskbar customisation field through TOML and JSON', () {
      const custom = MaterialYouPreferences(
        shelfAlignment: 'end',
        shelfIconSize: 'xlarge',
        shelfShowPhone: false,
        shelfShowWorkspaces: false,
        shelfIconSpacing: 'airy',
        shelfIconShape: 'squircle',
        shelfIndicatorStyle: 'pill',
        shelfLauncherStyle: 'circle',
        shelfShowLauncher: false,
        shelfShowDivider: false,
        shelfShowLabels: true,
        shelfShowBadges: false,
        shelfShowClock: true,
        shelfShowDesktop: true,
        shelfAutoHide: 'intellihide',
        shelfHoverEffect: 'magnify',
        shelfLaunchAnimation: 'pulse',
        shelfMotionPreset: 'bouncy',
        shelfClickAction: 'preview',
        shelfScrollAction: 'workspace',
        shelfLeft: <String>['launcher'],
        shelfCenter: <String>['apps'],
        shelfRight: <String>['workspaces', 'clock'],
      );

      final fromToml = MaterialYouPreferences.fromToml(custom.toToml());
      expect(fromToml, custom);

      final fromJson = MaterialYouPreferences.fromJson(custom.mergeInto({}));
      expect(fromJson, custom);
    });

    test('migrates legacy alignment + shelf_show_* flags into exact zones', () {
      final centered = MaterialYouPreferences.fromToml('''
schema = 1
[bar]
shelf_alignment = "center"
shelf_show_launcher = true
shelf_show_phone = true
shelf_show_workspaces = false
shelf_show_clock = true
''');
      expect(centered.shelfLeft, isEmpty);
      expect(centered.shelfCenter, ['launcher', 'phone', 'apps']);
      expect(centered.shelfRight, ['clock']);

      final startAligned = MaterialYouPreferences.fromToml('''
schema = 1
[bar]
shelf_alignment = "start"
shelf_show_launcher = true
shelf_show_phone = false
shelf_show_workspaces = true
''');
      expect(startAligned.shelfLeft, ['launcher', 'workspaces', 'apps']);
      expect(startAligned.shelfCenter, isEmpty);
      expect(startAligned.shelfRight, isEmpty);
    });

    test('invalid or out-of-range taskbar values fall back safely', () {
      final parsed = MaterialYouPreferences.fromToml('''
schema = 1
[bar]
shelf_hover_effect = "explode"
shelf_launch_animation = "telekinesis"
shelf_auto_hide = "quantum"
''');
      expect(parsed.shelfHoverEffect, 'scale');
      expect(parsed.shelfLaunchAnimation, 'bounce');
      expect(parsed.shelfAutoHide, 'never');
    });
  });

  group('3-zone drag-and-drop bar components', () {
    test('defaults start centred with empty left and right zones', () {
      expect(ShelfZones.defaults.left, isEmpty);
      expect(ShelfZones.defaults.center, ['launcher', 'phone', 'workspaces', 'apps']);
      expect(ShelfZones.defaults.right, isEmpty);
    });

    test('sanitizes unknown IDs, deduplicates singletons across zones and keeps apps', () {
      final clean = sanitizeShelfZones(
        left: ['launcher', 'bogus', 'divider'],
        center: ['launcher', 'divider'],
        right: ['clock', 'clock'],
      );
      expect(clean.left, ['launcher', 'divider']);
      expect(clean.center, ['divider', 'apps']);
      expect(clean.right, ['clock']);
    });

    test('moves components across Left, Centre, and Right zones cleanly', () {
      const start = ShelfZones.defaults;
      final movedLeft = moveShelfComponent(
        start,
        fromZone: ShelfZone.center,
        fromIndex: 0,
        toZone: ShelfZone.left,
        toIndex: 0,
      );
      expect(movedLeft.left, ['launcher']);
      expect(movedLeft.center, ['phone', 'workspaces', 'apps']);

      // Reorder inside the same zone.
      final reordered = moveShelfComponent(
        movedLeft,
        fromZone: ShelfZone.center,
        fromIndex: 2,
        toZone: ShelfZone.center,
        toIndex: 0,
      );
      expect(reordered.center, ['apps', 'phone', 'workspaces']);
    });

    test('inserts new components, moves existing singletons and repeats dividers', () {
      const base = ShelfZones(left: ['launcher'], center: ['apps']);
      final withClock = insertShelfComponentInZone(
        base,
        componentId: 'clock',
        toZone: ShelfZone.right,
        toIndex: 0,
      );
      expect(withClock.right, ['clock']);

      // Inserting an existing singleton into another zone moves it.
      final movedClock = insertShelfComponentInZone(
        withClock,
        componentId: 'clock',
        toZone: ShelfZone.left,
        toIndex: 1,
      );
      expect(movedClock.left, ['launcher', 'clock']);
      expect(movedClock.right, isEmpty);

      // Repeatable dividers can appear in multiple zones.
      final d1 = insertShelfComponentInZone(
        movedClock,
        componentId: 'divider',
        toZone: ShelfZone.left,
        toIndex: 1,
      );
      final d2 = insertShelfComponentInZone(
        d1,
        componentId: 'divider',
        toZone: ShelfZone.right,
        toIndex: 0,
      );
      expect(d2.left, ['launcher', 'divider', 'clock']);
      expect(d2.right, ['divider']);
    });

    test('removes removable components while protecting the apps strip', () {
      const zones = ShelfZones(
        left: ['launcher'],
        center: ['apps'],
        right: ['clock'],
      );
      final removedClock = removeShelfComponentInZone(
        zones,
        zone: ShelfZone.right,
        index: 0,
      );
      expect(removedClock.right, isEmpty);
      final protectedApps = removeShelfComponentInZone(
        removedClock,
        zone: ShelfZone.center,
        index: 0,
      );
      expect(protectedApps.center, ['apps']);
    });
  });
}
