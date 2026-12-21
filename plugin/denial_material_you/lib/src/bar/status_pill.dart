import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../panels/quick_settings.dart';
import '../widgets/flyout.dart';
import 'bar.dart';
import 'bar_button.dart';
import 'bar_math.dart';
import 'battery_capsule.dart';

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

/// Status pill: DND (when active), Bluetooth (when connected), Mute (when
/// muted), crisp 3-arc Wi-Fi glyph, and iconic horizontal battery fuel capsule.
/// Opens the `436 px` Quick Settings flyout on tap OR direct downward
/// finger/mouse pull-out (`pullLength = 300 px`, rubber-band
/// `28 * (1 - 1 / (1 + p / 60))`, `±2.2 /s` flick threshold).
class StatusPill extends ConsumerStatefulWidget {
  const StatusPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<StatusPill> createState() => _StatusPillState();
}

class _StatusPillState extends ConsumerState<StatusPill> {
  double _pullDeltaY = 0.0;
  bool _pulling = false;

  void _handlePullStart(DragStartDetails details) {
    setState(() {
      _pulling = true;
      _pullDeltaY = 0.0;
    });
  }

  void _handlePullUpdate(DragUpdateDetails details) {
    setState(() {
      _pullDeltaY = (_pullDeltaY + details.delta.dy).clamp(0.0, 600.0);
    });
  }

  void _handlePullEnd(
    DragEndDetails details, {
    required bool isOpen,
    required VoidCallback toggle,
  }) {
    final progress = StatusPullPhysics.progress(_pullDeltaY);
    final velocityPerSec =
        details.velocity.pixelsPerSecond.dy / StatusPullPhysics.pullLength;
    final commitOpen = StatusPullPhysics.shouldCommitOpen(
      progress: progress,
      velocityPerSecond: velocityPerSec,
    );
    setState(() {
      _pulling = false;
      _pullDeltaY = 0.0;
    });
    if (commitOpen && !isOpen) {
      toggle();
    } else if (!commitOpen && isOpen) {
      toggle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final wifi = ref.watch(services.connectedWifi);
    final btConnected = ref.watch(
      bluetoothProvider.select(
        (s) => s.powered && s.devices.any((d) => d.connected),
      ),
    );
    final volume = ref.watch(services.volume);
    final battery = ref.watch(services.battery);
    final bounds = ref.watch(services.monitorBounds(widget.monitorId));
    final strings = services.strings(context);
    final metrics = BarMetrics.of(context);
    final dnd = ref.watch(
      desktopNotificationsProvider.select((s) => s.doNotDisturb),
    );
    final rubberOffset = _pulling
        ? StatusPullPhysics.rubberBandPx(_pullDeltaY) * 0.25 +
              StatusPullPhysics.progress(_pullDeltaY) * 4.0
        : 0.0;
    final glyphColor = Colors.white.withValues(alpha: 0.96);
    final onOpen = MaterialYouScope.of(context).sys.onControlOn;

    return BarFlyout(
      actionKey: 'quickSettings',
      size: const Size(QsLayoutMetrics.panelWidth, 760),
      radius: QsLayoutMetrics.panelRadius,
      solidFill: MaterialYouScope.of(context).sys.panel,
      monitorBounds: bounds,
      debugLabel: 'Material You quick settings',
      contentBuilder: (context, handle) =>
          QuickSettingsPanel(monitorId: widget.monitorId, handle: handle),
      anchorBuilder: (context, open, toggle) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragStart: _handlePullStart,
        onVerticalDragUpdate: _handlePullUpdate,
        onVerticalDragEnd: (d) =>
            _handlePullEnd(d, isOpen: open, toggle: toggle),
        onVerticalDragCancel: () => setState(() {
          _pulling = false;
          _pullDeltaY = 0.0;
        }),
        child: Transform.translate(
          offset: Offset(0, rubberOffset),
          child: BarButton(
            selected: open,
            onScrim: true,
            onPressed: toggle,
            padding: EdgeInsets.only(
              left: metrics.touch ? 9 : 6,
              right: metrics.touch ? 10 : 7,
            ),
            label: [
              if (dnd) 'Do not disturb on',
              '${strings.wifiTitle}, ${wifi?.ssid ?? strings.notConnected}',
              if (btConnected) 'Bluetooth connected',
              '${strings.volumeTitle}, ${(volume * 100).round()}${strings.percentSign}',
              if (battery.capacity != null)
                '${strings.batteryTitle}, ${strings.batteryLine(battery.charging ? 'charging' : 'discharging', battery.capacity!)}',
            ].join('; '),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dnd) ...[
                  Icon(
                    Icons.do_not_disturb_on_rounded,
                    size: metrics.touch ? 17 : 14.5,
                    color: open ? onOpen : glyphColor,
                    shadows: open ? null : barScrimShadows,
                  ),
                  SizedBox(width: metrics.touch ? 9 : 8),
                ],
                if (btConnected) ...[
                  Icon(
                    Icons.bluetooth_connected_rounded,
                    size: metrics.touch ? 17.5 : 15,
                    color: open ? onOpen : glyphColor,
                    shadows: open ? null : barScrimShadows,
                  ),
                  SizedBox(width: metrics.touch ? 8 : 7),
                ],
                if (volume <= 0.01) ...[
                  Icon(
                    volumeIcon(volume),
                    size: metrics.touch ? 17.5 : 15,
                    color: open ? onOpen : glyphColor,
                    shadows: open ? null : barScrimShadows,
                  ),
                  SizedBox(width: metrics.touch ? 8 : 7),
                ],
                _StatusWifiGlyph(
                  open: open,
                  active: wifi != null,
                  strength: wifi?.strength ?? 0,
                  size: metrics.touch ? 18.5 : 15.5,
                  color: open ? onOpen : glyphColor,
                ),
                if (battery.capacity != null) ...[
                  SizedBox(width: metrics.touch ? 10 : 8),
                  BatteryCapsule(
                    capacity: battery.capacity!,
                    charging: battery.charging,
                    touch: metrics.touch,
                    open: open,
                    openInk: onOpen,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp 3-arc Wi-Fi indicator with live signal-strength opacity stepping and
/// subtle shadow parity with the adjacent status glyphs.
class _StatusWifiGlyph extends StatelessWidget {
  const _StatusWifiGlyph({
    required this.open,
    required this.active,
    required this.strength,
    required this.size,
    required this.color,
  });

  final bool open;
  final bool active;
  final int strength;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!active) {
      return Icon(
        Icons.wifi_off_rounded,
        size: size - 0.5,
        color: color.withValues(alpha: 0.62),
        shadows: open ? null : barScrimShadows,
      );
    }
    final bars = (strength.clamp(0, 100) / 25).ceil();
    // Android's filled fan, like the reference desktop.
    final icon = switch (bars) {
      >= 4 => Icons.signal_wifi_4_bar_rounded,
      3 => Icons.network_wifi_3_bar_rounded,
      2 => Icons.network_wifi_2_bar_rounded,
      1 => Icons.network_wifi_1_bar_rounded,
      _ => Icons.signal_wifi_0_bar_rounded,
    };
    return Icon(
      icon,
      size: size + 1,
      color: color,
      shadows: open ? null : barScrimShadows,
    );
  }
}
