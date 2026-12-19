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
    final low =
        battery.capacity != null && battery.capacity! < 15 && !battery.charging;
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
                  _BatteryCapsule(
                    capacity: battery.capacity!,
                    charging: battery.charging,
                    low: low,
                    touch: metrics.touch,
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

/// Compact Googlebook / M3E horizontal battery capsule:
/// - Charging: vibrant `#34DE62` two-tone fuel gauge with AAA `#052E16` digits
///   and a crisp shadowed white lightning bolt hugging the right terminal.
/// - Low (`< 15%` discharging): high-contrast `#D93025` capsule with white digits.
/// - Normal discharging: dual-color clipped white / frosted-slate gauge with
///   a tiny rounded right-side terminal nub.
class _BatteryCapsule extends StatelessWidget {
  const _BatteryCapsule({
    required this.capacity,
    required this.charging,
    required this.low,
    required this.touch,
  });

  final int capacity;
  final bool charging;
  final bool low;
  final bool touch;

  static const Color _chargingFill = Color(0xFF34DE62);
  static const Color _chargingInk = Color(0xFF052E16);
  static const Color _chargingTrack = Color(0xBD0A2A14);
  static const Color _chargingTrackInk = Color(0xFFD2F8DC);
  static const Color _lowFill = Color(0xFFD93025);
  static const Color _normalFill = Color(0xF5FFFFFF);
  static const Color _normalInk = Color(0xFF10151A);
  static const Color _normalTrack = Color(0x6E0F141A);

  @override
  Widget build(BuildContext context) {
    final pct = capacity.clamp(0, 100);
    final fraction = pct / 100.0;
    final height = touch ? 19.0 : 16.5;
    final radius = BorderRadius.circular(touch ? 6.5 : 5.5);
    final textStyle = TextStyle(
      fontSize: touch ? 12.0 : 10.5,
      height: 1.0,
      letterSpacing: -0.25,
      fontWeight: FontWeight.w800,
      fontVariations: const [FontVariation('wght', 760)],
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    final Color trackColor;
    final Color fillColor;
    final Color trackInk;
    final Color fillInk;
    final Border? rim;

    if (charging) {
      trackColor = _chargingTrack;
      fillColor = _chargingFill;
      trackInk = _chargingTrackInk;
      fillInk = _chargingInk;
      rim = pct < 100
          ? Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.5)
          : null;
    } else if (low) {
      trackColor = _lowFill;
      fillColor = _lowFill;
      trackInk = Colors.white;
      fillInk = Colors.white;
      rim = Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.6);
    } else {
      trackColor = _normalTrack;
      fillColor = _normalFill;
      trackInk = Colors.white;
      fillInk = _normalInk;
      rim = Border.all(
        color: Colors.white.withValues(alpha: 0.72),
        width: 0.75,
      );
    }

    Widget labelWith(Color color) => Padding(
      padding: EdgeInsets.symmetric(horizontal: touch ? 6.0 : 5.0),
      child: Center(
        widthFactor: 1.0,
        child: Text('$pct', style: textStyle.copyWith(color: color)),
      ),
    );

    final capsule = DecoratedBox(
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x38000000),
            blurRadius: 3.0,
            offset: Offset(0, 0.5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: touch ? 31.0 : 27.0,
            minHeight: height,
            maxHeight: height,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Track-side digits (visible in the unfilled region).
              labelWith(trackInk),
              // Live proportional fill with clipped high-contrast digits.
              if (fraction > 0)
                Positioned.fill(
                  child: ClipRect(
                    clipper: _FractionClipper(fraction),
                    child: ColoredBox(
                      color: fillColor,
                      child: labelWith(fillInk),
                    ),
                  ),
                ),
              if (rim != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radius,
                        border: rim,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (charging) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          capsule,
          SizedBox(
            width: touch ? 11.5 : 10.0,
            height: height,
            child: OverflowBox(
              maxWidth: touch ? 16.0 : 14.0,
              maxHeight: height + 2,
              child: Icon(
                Icons.bolt_rounded,
                size: touch ? 16.0 : 14.0,
                color: Colors.white,
                shadows: const [
                  Shadow(
                    color: Color(0x8A000000),
                    offset: Offset(0, 0.5),
                    blurRadius: 2.5,
                  ),
                  Shadow(
                    color: Color(0x45000000),
                    offset: Offset(0, 1.0),
                    blurRadius: 5.0,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        capsule,
        const SizedBox(width: 1.5),
        Container(
          width: touch ? 2.2 : 1.9,
          height: touch ? 7.5 : 6.5,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: low ? 0.85 : 0.80),
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(1.5),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x48000000),
                blurRadius: 2.0,
                offset: Offset(0, 0.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FractionClipper extends CustomClipper<Rect> {
  const _FractionClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(_FractionClipper oldClipper) =>
      oldClipper.fraction != fraction;
}
