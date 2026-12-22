import 'dart:io';

import 'package:denial_material_you/src/color/scheme.dart';
import 'package:denial_material_you/src/panels/qs_math.dart';
import 'package:denial_material_you/src/preferences_model.dart';
import 'package:test/test.dart';

void main() {
  test('tile order, visibility and sizes survive a TOML round trip', () {
    final prefs = const MaterialYouPreferences().copyWith(
      quickTiles: [DenialQuickTiles.dnd, 'some_plugin.vpn'],
      compactTiles: ['some_plugin.vpn'],
      hiddenTiles: [DenialQuickTiles.airplaneMode],
    );
    expect(MaterialYouPreferences.fromToml(prefs.toToml()), prefs);
    expect(MaterialYouPreferences.fromJson(prefs.mergeInto({})), prefs);
  });
  test(
    'saved tiles move to Denial IDs, without duplicates or dropped ones',
    () {
      final prefs = MaterialYouPreferences.fromJson({
        'quick_settings': {
          'tiles': ['record', 'sound', 'dnd', 'builtin:dnd', 'a_plugin.tile'],
          'compact_tiles': ['power', 'touch'],
        },
      });
      expect(prefs.quickTiles, [
        DenialQuickTiles.screenRecording,
        DenialQuickTiles.dnd,
        'a_plugin.tile',
      ]);
      expect(prefs.compactTiles, [DenialQuickTiles.powerProfile]);
      expect(MaterialYouPreferences.fromJson({}).quickTiles, isEmpty);
    },
  );

  group('Same tiles as stock Denial', () {
    final stock = File(
      '/usr/lib/denial/plugin-build-kit/runtime/plugins/denial_desktop/lib/src/'
      'state/mobile_quick_tile_layout.dart',
    );
    test('every stock tile is in the panel or left out on purpose', () {
      final ids = {
        for (final m in RegExp(
          r"'(builtin:\w+)'",
        ).allMatches(stock.readAsStringSync()))
          m[1]!,
      };
      expect(ids, isNotEmpty);
      expect({
        ...DenialQuickTiles.grid,
        ...DenialQuickTiles.fixed,
        ...DenialQuickTiles.notOffered,
      }, ids);
    }, skip: stock.existsSync() ? false : 'Denial is not installed');

    test('the grid keeps the stock order', () {
      final panel = File(
        '${stock.parent.parent.path}/widgets/shade/quick_settings_panel.dart',
      ).readAsStringSync();
      final body = panel.substring(
        panel.indexOf('class _QuickSettingsTilesSection'),
      );
      const names = {
        'wifi': DenialQuickTiles.wifi,
        'bluetooth': DenialQuickTiles.bluetooth,
        'mobileData': DenialQuickTiles.mobileData,
        'powerProfile': DenialQuickTiles.powerProfile,
        'dnd': DenialQuickTiles.dnd,
        'autoRotate': DenialQuickTiles.autoRotate,
        'screenRecording': DenialQuickTiles.screenRecording,
        'airplaneMode': DenialQuickTiles.airplaneMode,
        'flashlight': DenialQuickTiles.flashlight,
      };
      final order = [
        for (final m in RegExp(
          r'id: MobileQuickTileIds\.(\w+)',
        ).allMatches(body))
          if (names[m[1]] case final id?) id,
      ];
      expect(DenialQuickTiles.grid, order);
    }, skip: stock.existsSync() ? false : 'Denial is not installed');
  });

  group('resolveQsTiles', () {
    const available = ['builtin:mobile_data', 'builtin:dnd', 'p.tile'];
    test('an untouched layout shows everything in stock order', () {
      final r = resolveQsTiles(
        saved: const [],
        compact: const [],
        hidden: const [],
        available: available,
      );
      expect(r.order, available);
      expect(r.sizes, {
        'builtin:mobile_data': QsTileSize.wide,
        'builtin:dnd': QsTileSize.small,
        'p.tile': QsTileSize.small,
      });
    });
    test('hidden tiles stay out, new ones join, absent ones keep a place', () {
      final r = resolveQsTiles(
        saved: const ['builtin:flashlight', 'p.tile'],
        compact: const [],
        hidden: const ['builtin:dnd'],
        available: available,
      );
      expect(r.order, ['builtin:flashlight', 'p.tile', 'builtin:mobile_data']);
      expect(r.sizes.values.toSet(), {QsTileSize.wide});
    });
    test('Wi-Fi and Bluetooth join a saved layout at the front', () {
      final r = resolveQsTiles(
        saved: const ['p.tile'],
        compact: const ['p.tile'],
        hidden: const [],
        available: const ['builtin:wifi', 'builtin:bluetooth', 'p.tile'],
      );
      expect(r.order, ['builtin:wifi', 'builtin:bluetooth', 'p.tile']);
      expect(r.sizes.values, [
        QsTileSize.wide,
        QsTileSize.wide,
        QsTileSize.small,
      ]);
    });
    test('only the player is two by two, and it follows the connections', () {
      final fresh = resolveQsTiles(
        saved: const [],
        compact: const [],
        hidden: const [],
        available: [...DenialQuickTiles.grid, DenialQuickTiles.media, 'p.tile'],
      );
      expect(fresh.order.take(3), [
        DenialQuickTiles.wifi,
        DenialQuickTiles.bluetooth,
        DenialQuickTiles.media,
      ]);
      expect(fresh.order.toSet().length, fresh.order.length);
      expect(
        [
          for (final MapEntry(:key, :value) in fresh.sizes.entries)
            if (value == QsTileSize.large) key,
        ],
        [DenialQuickTiles.media],
      );
      final placed = resolveQsTiles(
        saved: const ['p.tile', DenialQuickTiles.media],
        compact: const [DenialQuickTiles.media],
        hidden: const [DenialQuickTiles.wifi],
        available: const ['p.tile', DenialQuickTiles.media],
      );
      expect(placed.order, ['p.tile', DenialQuickTiles.media]);
      expect(placed.sizes[DenialQuickTiles.media], QsTileSize.large);
    });
  });

  group('Quick Settings layout', () {
    test('matches the reference panel geometry', () {
      expect(QsLayoutMetrics.panelWidth, 408);
      expect(QsLayoutMetrics.contentWidth, 372);
      expect(QsLayoutMetrics.sliderTrackHeight, 34);
      expect(QsLayoutMetrics.roundButtonSize, 34);
      expect(
        QsLayoutMetrics.sliderTrackHeight,
        lessThan(QsLayoutMetrics.sliderHeight),
      );
      expect(QsLayoutMetrics.gridColumns, 4);
      expect(QsLayoutMetrics.gridTileHeight, 60);
    });
    test('tiles fill the first gap they fit', () {
      const sizes = {
        'a': QsTileSize.small,
        'big': QsTileSize.large,
        'wide': QsTileSize.wide,
      };
      List<(String, int, int)> place(List<String> keys) => [
        for (final p in placeQsTiles(
          keys,
          (key) => sizes[key] ?? QsTileSize.small,
        ))
          (p.key, p.column, p.row),
      ];
      expect(place(['a', 'wide', 'big', 'c', 'd']), [
        ('a', 0, 0),
        ('wide', 1, 0),
        ('big', 0, 1),
        ('c', 3, 0),
        ('d', 2, 1),
      ]);
      expect(qsGridHeight(const []), 0);
      expect(
        qsGridHeight(placeQsTiles(['big'], (key) => sizes[key]!)),
        2 * QsLayoutMetrics.gridTileHeight + QsLayoutMetrics.gridGap,
      );
    });
    test('uptime reads like a person said it', () {
      expect(qsUptimeLabel(const Duration(minutes: 5)), '5 min');
      expect(
        qsUptimeLabel(const Duration(hours: 4, minutes: 20)),
        '4 h 20 min',
      );
      expect(qsUptimeLabel(const Duration(days: 3, hours: 2)), '3 days');
    });
  });

  group('Edit tiles', () {
    test('every tile appears in exactly one section', () {
      final listed = [for (final (_, keys) in qsTileSections) ...keys];
      expect(listed.toSet().length, listed.length);
      expect(listed.toSet(), DenialQuickTiles.grid.toSet());
    });
    test(
      'moving a tile lands after a later tile and before an earlier one',
      () {
        const order = ['a', 'b', 'c', 'd'];
        expect(moveQsTile(order, 'a', 'c'), ['b', 'c', 'a', 'd']);
        expect(moveQsTile(order, 'd', 'b'), ['a', 'd', 'b', 'c']);
        expect(moveQsTile(order, 'b', 'b'), order);
        expect(moveQsTile(order, 'x', 'b'), order);
      },
    );
  });

  group('formatQsHeaderStatus', () {
    test(
      'formats battery percentage, charging, plugged-in, and low states',
      () {
        final normal = formatQsHeaderStatus(
          batteryCapacity: 84,
          batteryCharging: false,
        );
        expect(normal.headline, '84%');
        expect(normal.subtitle, 'On battery');
        expect(normal.isLowBattery, isFalse);
        expect(normal.hasBattery, isTrue);

        final saver = formatQsHeaderStatus(
          batteryCapacity: 62,
          batteryCharging: false,
          powerProfile: 'power-save',
        );
        expect(saver.headline, '62%');
        expect(saver.subtitle, 'Battery saver');

        final charging = formatQsHeaderStatus(
          batteryCapacity: 47,
          batteryCharging: true,
          chargeWatts: 45,
        );
        expect(charging.headline, '47%');
        expect(charging.subtitle, 'Charging · 45 W');
        expect(charging.isLowBattery, isFalse);

        final plugged = formatQsHeaderStatus(
          batteryCapacity: 100,
          batteryCharging: false,
        );
        expect(plugged.subtitle, 'Plugged in');

        final low = formatQsHeaderStatus(
          batteryCapacity: 11,
          batteryCharging: false,
        );
        expect(low.headline, '11%');
        expect(low.subtitle, 'Low battery');
        expect(low.isLowBattery, isTrue);
      },
    );

    test('gracefully displays Desktop and active profile without battery', () {
      final desktop = formatQsHeaderStatus(
        batteryCapacity: null,
        batteryCharging: false,
        powerProfile: 'balanced',
      );
      expect(desktop.headline, 'Desktop');
      expect(desktop.subtitle, 'Balanced');
      expect(desktop.hasBattery, isFalse);
      expect(desktop.isLowBattery, isFalse);

      final perf = formatQsHeaderStatus(
        batteryCapacity: null,
        batteryCharging: false,
        powerProfile: 'performance',
      );
      expect(perf.subtitle, 'Performance');

      final fallback = formatQsHeaderStatus(
        batteryCapacity: null,
        batteryCharging: false,
      );
      expect(fallback.subtitle, 'Plugged in');
    });
  });

  group('QsVolumeMuteMemory', () {
    test('toggles mute cleanly and restores previous listening volume', () {
      final memory = QsVolumeMuteMemory();
      expect(memory.toggleTarget(0.72), 0.0);
      expect(memory.remembered, closeTo(0.72, 0.0001));
      expect(memory.toggleTarget(0.0), closeTo(0.72, 0.0001));

      memory.observe(0.35);
      expect(memory.toggleTarget(0.0), closeTo(0.35, 0.0001));
    });

    test('falls back to safe audible level when muted from start', () {
      final memory = QsVolumeMuteMemory(fallback: 0.5);
      expect(memory.toggleTarget(0.0), closeTo(0.5, 0.0001));
    });
  });

  group('QsPowerChoice, ColorStyle picker, and media progress', () {
    test('destructive power actions always require confirmation', () {
      expect(QsPowerChoice.lock.alwaysConfirm, isFalse);
      expect(QsPowerChoice.logout.alwaysConfirm, isTrue);
      expect(QsPowerChoice.suspend.alwaysConfirm, isFalse);
      expect(QsPowerChoice.reboot.alwaysConfirm, isTrue);
      expect(QsPowerChoice.powerOff.alwaysConfirm, isTrue);
      expect(QsPowerChoice.powerOff.confirmPrompt, contains('Shut down'));
    });

    test('ordered ColorStyle picker covers every ColorStyle variant', () {
      expect(qsOrderedColorStyles.toSet(), ColorStyle.values.toSet());
      expect(qsOrderedColorStyles.length, ColorStyle.values.length);
      expect(qsOrderedColorStyles.take(6).toList(), [
        ColorStyle.tonalSpot,
        ColorStyle.vibrant,
        ColorStyle.expressive,
        ColorStyle.content,
        ColorStyle.fidelity,
        ColorStyle.monochrome,
      ]);
      for (final style in ColorStyle.values) {
        expect(qsColorStyleLabel(style), isNotEmpty);
      }
    });

    test('normalizeMediaProgress clamps cleanly and handles zero length', () {
      expect(
        normalizeMediaProgress(
          const Duration(seconds: 73),
          const Duration(seconds: 214),
        ),
        closeTo(73 / 214, 0.0001),
      );
      expect(
        normalizeMediaProgress(const Duration(seconds: 5), Duration.zero),
        0.0,
      );
      expect(
        normalizeMediaProgress(
          const Duration(seconds: 300),
          const Duration(seconds: 100),
        ),
        1.0,
      );
    });
  });
}
