import 'package:denial_material_you/src/color/scheme.dart';
import 'package:denial_material_you/src/panels/qs_math.dart';
import 'package:test/test.dart';

void main() {
  group('QsLayoutMetrics (desk-qs.png 60/40 hero geometry)', () {
    test('outer sheet and hero split proportions match Converge spec', () {
      expect(QsLayoutMetrics.panelWidth, 392.0);
      expect(QsLayoutMetrics.panelRadius, 28.0);
      expect(QsLayoutMetrics.contentWidth, 360.0);
      expect(QsLayoutMetrics.heroHeight, inInclusiveRange(152.0, 160.0));
      expect(QsLayoutMetrics.heroHeight, 158.0);

      // Left connectivity pills (~60%) + gap + right 2 vertical sliders (~40%).
      expect(
        QsLayoutMetrics.heroConnectivityWidth +
            QsLayoutMetrics.gap +
            QsLayoutMetrics.heroSlidersColumnWidth,
        QsLayoutMetrics.contentWidth,
      );
      expect(
        QsLayoutMetrics.heroConnectivityRatio,
        inInclusiveRange(0.55, 0.65),
      );
      expect(QsLayoutMetrics.heroSlidersRatio, inInclusiveRange(0.35, 0.45));
    });

    test('3x2 toggle grid and media card metrics stay aligned', () {
      expect(QsLayoutMetrics.gridColumns, 3);
      expect(QsLayoutMetrics.gridRows, 2);
      expect(QsLayoutMetrics.gridTileCount, 6);
      expect(QsLayoutMetrics.gridTileHeight, inInclusiveRange(82.0, 88.0));
      expect(QsLayoutMetrics.gridTileRadius, 20.0);
      expect(QsLayoutMetrics.mediaCardRadius, 20.0);
      expect(QsLayoutMetrics.mediaArtSize, 56.0);
    });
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

  group('Connectivity subtitles', () {
    test('formatWifiSubtitle handles available, connected, off, and busy', () {
      expect(
        formatWifiSubtitle(
          deviceAvailable: true,
          wirelessEnabled: true,
          connectedSsid: 'Home network',
        ),
        'Home network',
      );
      expect(
        formatWifiSubtitle(deviceAvailable: true, wirelessEnabled: true),
        'Not connected',
      );
      expect(
        formatWifiSubtitle(deviceAvailable: true, wirelessEnabled: false),
        'Off',
      );
      expect(
        formatWifiSubtitle(deviceAvailable: false, wirelessEnabled: false),
        'Unavailable',
      );
      expect(
        formatWifiSubtitle(
          deviceAvailable: true,
          wirelessEnabled: true,
          busy: true,
        ),
        'Working…',
      );
    });

    test('formatBluetoothSubtitle formats single and multi-device lists', () {
      expect(formatBluetoothSubtitle(available: true, powered: false), 'Off');
      expect(
        formatBluetoothSubtitle(available: false, powered: false),
        'Unavailable',
      );
      expect(formatBluetoothSubtitle(available: true, powered: true), 'On');
      expect(
        formatBluetoothSubtitle(
          available: true,
          powered: true,
          connectedNames: const ['Studio Buds'],
        ),
        'Studio Buds',
      );
      expect(
        formatBluetoothSubtitle(
          available: true,
          powered: true,
          connectedNames: const ['Studio Buds', 'Desk Keyboard'],
        ),
        'Studio Buds +1',
      );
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
