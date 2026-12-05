import 'package:denial_flutter_sdk/controls.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../panels/quick_settings.dart';
import '../widgets/flyout.dart';
import 'bar.dart';
import 'bar_button.dart';

IconData batteryIcon(int? capacity, bool charging) {
  if (capacity == null) return Icons.battery_unknown_rounded;
  if (charging) return Icons.battery_charging_full_rounded;
  return switch (capacity) {
    >= 95 => Icons.battery_full_rounded,
    >= 80 => Icons.battery_6_bar_rounded,
    >= 65 => Icons.battery_5_bar_rounded,
    >= 50 => Icons.battery_4_bar_rounded,
    >= 35 => Icons.battery_3_bar_rounded,
    >= 20 => Icons.battery_2_bar_rounded,
    >= 8 => Icons.battery_1_bar_rounded,
    _ => Icons.battery_alert_rounded,
  };
}

IconData volumeIcon(double volume) => volume <= 0.01
    ? Icons.volume_off_rounded
    : volume < 0.5
    ? Icons.volume_down_rounded
    : Icons.volume_up_rounded;

/// Status pill (`.spill`): Wi-Fi, Bluetooth (when connected), Volume, and
/// Battery icon + bold tabular percentage. Opens the 392 px Quick Settings
/// flyout anchored cleanly beneath the pill.
class StatusPill extends ConsumerWidget {
  const StatusPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final wifi = ref.watch(services.connectedWifi);
    final btConnected = ref.watch(
      bluetoothProvider.select(
        (s) => s.powered && s.devices.any((d) => d.connected),
      ),
    );
    final volume = ref.watch(services.volume);
    final battery = ref.watch(services.battery);
    final bounds = ref.watch(services.monitorBounds(monitorId));
    final strings = services.strings(context);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final low =
        battery.capacity != null && battery.capacity! < 15 && !battery.charging;

    return BarFlyout(
      actionKey: 'quickSettings',
      size: const Size(392, 760),
      monitorBounds: bounds,
      debugLabel: 'Material You quick settings',
      contentBuilder: (context, handle) =>
          QuickSettingsPanel(monitorId: monitorId, handle: handle),
      anchorBuilder: (context, open, toggle) => BarButton(
        selected: open,
        onPressed: toggle,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        label: [
          '${strings.wifiTitle}, ${wifi?.ssid ?? strings.notConnected}',
          if (btConnected) 'Bluetooth connected',
          '${strings.volumeTitle}, ${(volume * 100).round()}${strings.percentSign}',
          if (battery.capacity != null)
            '${strings.batteryTitle}, ${strings.batteryLine(battery.charging ? 'charging' : 'discharging', battery.capacity!)}',
        ].join('; '),
        child: Builder(
          builder: (context) {
            final ink = IconTheme.of(context).color;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WifiStatusIcon(
                  active: wifi != null,
                  strength: wifi?.strength ?? 0,
                  size: metrics.icon,
                  color: ink,
                ),
                if (btConnected) ...[
                  const SizedBox(width: 7),
                  const Icon(Icons.bluetooth_connected_rounded),
                ],
                const SizedBox(width: 9),
                Icon(volumeIcon(volume)),
                if (battery.capacity != null) ...[
                  const SizedBox(width: 9),
                  Icon(
                    batteryIcon(battery.capacity, battery.charging),
                    // A low battery is the one status worth colour.
                    color: low ? scheme.error : null,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${battery.capacity}${strings.percentSign}',
                    style: TextStyle(
                      color: low ? scheme.error : null,
                      fontVariations: const [FontVariation('wght', 600)],
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
