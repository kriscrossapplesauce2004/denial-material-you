import 'package:denial_material_you/src/bar/bar_math.dart';
import 'package:denial_material_you/src/bar/shelf_motion_math.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:test/test.dart';

void main() {
  group('ShelfMetrics Googlebook shelf geometry', () {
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
