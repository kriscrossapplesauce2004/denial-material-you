import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show IconButtonM3E, IconButtonM3ESize, IconButtonM3EVariant;

import '../bar/status_pill.dart' show volumeIcon;
import '../widgets/liquid_slider.dart';
import '../widgets/motion.dart';
import 'qs_math.dart';

/// The signature 60/40 hero split matching `desk-qs.png`:
/// - Left (~60%): two equal-height stacked split connectivity pills (Wi-Fi and
///   Bluetooth) with radial water-ripple active fill and right `>` chevron.
/// - Right (~40%): two tall vertical liquid pill sliders (Brightness and
///   Volume) spanning the exact combined height of the two left pills.
class QsHeroSection extends ConsumerWidget {
  const QsHeroSection({
    required this.monitorId,
    required this.onOpenWifi,
    required this.onOpenBluetooth,
    required this.onOpenSound,
    super.key,
  });

  final int monitorId;
  final VoidCallback onOpenWifi;
  final VoidCallback onOpenBluetooth;
  final VoidCallback onOpenSound;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final network = ref.watch(networkConnectivityProvider);
    final bluetooth = ref.watch(bluetoothProvider);
    final wifi = ref.watch(services.connectedWifi);
    final snapshot = network.snapshot;
    final connectedBt = [
      for (final device in bluetooth.devices)
        if (device.connected) device.name,
    ];

    final wifiOn = snapshot.wifiDeviceAvailable && snapshot.wirelessEnabled;
    final btOn = bluetooth.available && bluetooth.powered;

    return SizedBox(
      height: QsLayoutMetrics.heroHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: QsTile(
                    icon: wifiOn ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                    title: 'Wi-Fi',
                    subtitle: formatWifiSubtitle(
                      deviceAvailable: snapshot.wifiDeviceAvailable,
                      wirelessEnabled: snapshot.wirelessEnabled,
                      connectedSsid: wifi?.ssid,
                      busy: network.radioChanging,
                    ),
                    on: wifiOn,
                    busy: network.radioChanging,
                    onToggle: snapshot.wifiDeviceAvailable
                        ? () => unawaited(
                            ref
                                .read(networkConnectivityProvider.notifier)
                                .toggleWireless(),
                          )
                        : null,
                    onOpen: onOpenWifi,
                  ),
                ),
                const SizedBox(height: QsLayoutMetrics.gap),
                Expanded(
                  child: QsTile(
                    icon: btOn
                        ? Icons.bluetooth_rounded
                        : Icons.bluetooth_disabled_rounded,
                    title: 'Bluetooth',
                    subtitle: formatBluetoothSubtitle(
                      available: bluetooth.available,
                      powered: bluetooth.powered,
                      connectedNames: connectedBt,
                      busy: bluetooth.powerChanging,
                    ),
                    on: btOn,
                    busy: bluetooth.powerChanging,
                    onToggle: bluetooth.available
                        ? () => unawaited(
                            ref.read(bluetoothProvider.notifier).togglePower(),
                          )
                        : null,
                    onOpen: onOpenBluetooth,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: QsLayoutMetrics.gap),
          SizedBox(
            width: QsLayoutMetrics.heroSliderWidth,
            child: _VerticalBrightnessBar(monitorId: monitorId),
          ),
          const SizedBox(width: QsLayoutMetrics.gap),
          SizedBox(
            width: QsLayoutMetrics.heroSliderWidth,
            child: _VerticalVolumeBar(onDevices: onOpenSound),
          ),
        ],
      ),
    );
  }
}

/// A split Quick Settings connectivity pill matching `desk-qs.png` and
/// `SplitButtonM3E` semantics:
/// - Tapping the main left body (icon badge + title + subtitle) toggles the
///   radio on/off with a radial water-ripple expansion from the tap point.
/// - Tapping the right `>` chevron strip pushes the detail page (networks /
///   paired devices).
class QsTile extends StatefulWidget {
  const QsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.on,
    required this.onToggle,
    this.onOpen,
    this.busy = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool on;
  final bool busy;
  final VoidCallback? onToggle;
  final VoidCallback? onOpen;

  static const height = QsLayoutMetrics.heroTileHeight;

  @override
  State<QsTile> createState() => _QsTileState();
}

class _QsTileState extends State<QsTile> {
  Alignment _origin = const Alignment(-0.7, 0);

  void _recordTap(TapDownDetails details, BoxConstraints constraints) {
    if (constraints.maxWidth <= 0 || constraints.maxHeight <= 0) return;
    final ax = (details.localPosition.dx / constraints.maxWidth) * 2 - 1;
    final ay = (details.localPosition.dy / constraints.maxHeight) * 2 - 1;
    _origin = Alignment(ax.clamp(-1.0, 1.0), ay.clamp(-1.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;
    final fg = widget.on ? scheme.onPrimary : scheme.onSurface;
    final sub = widget.on
        ? scheme.onPrimary.withValues(alpha: 0.82)
        : scheme.onSurfaceVariant;
    final toggle = widget.busy ? null : widget.onToggle;
    final openDetails = widget.onOpen;
    final baseFill = scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.08);
    final rimColor = widget.on
        ? scheme.primary.withValues(alpha: 0.35)
        : scheme.onSurface.withValues(alpha: dark ? 0.12 : 0.10);

    final iconBadge = SpringValue(
      value: widget.on ? 14.0 : 19.0,
      spring: LiquidSprings.stretch,
      builder: (context, r, child) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r.clamp(12.0, 19.0)),
          color: widget.on
              ? scheme.onPrimary.withValues(alpha: 0.16)
              : scheme.onSurface.withValues(alpha: dark ? 0.13 : 0.10),
        ),
        child: child,
      ),
      child: Center(child: Icon(widget.icon, size: 20, color: fg)),
    );

    return LayoutBuilder(
      builder: (context, constraints) => Squash(
        enabled: toggle != null || openDetails != null,
        scaleX: 0.03,
        scaleY: 0.05,
        child: SpringValue(
          value: widget.on
              ? QsLayoutMetrics.heroTileOnRadius
              : QsLayoutMetrics.heroTileOffRadius,
          spring: LiquidSprings.stretch,
          builder: (context, radius, child) {
            final shape = RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius.clamp(14.0, 28.0)),
              side: BorderSide(color: rimColor, width: 0.75),
            );
            return Material(
              color: baseFill,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.passthrough,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: SpringValue(
                        value: widget.on ? 1.0 : 0.0,
                        spring: LiquidSprings.layout,
                        builder: (context, t, _) => CustomPaint(
                          painter: _RadialRipplePainter(
                            progress: t.clamp(0.0, 1.0),
                            origin: _origin,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  child!,
                ],
              ),
            );
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapDown: (d) => _recordTap(d, constraints),
            child: SizedBox(
              height: QsTile.height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      toggled: widget.on,
                      label: '${widget.title}, ${widget.subtitle}',
                      child: InkWell(
                        onTap: toggle ?? openDetails,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 12, right: 6),
                          child: Row(
                            children: [
                              iconBadge,
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.labelLarge?.copyWith(
                                        color: fg,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      widget.busy
                                          ? 'Working…'
                                          : widget.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(
                                        color: sub,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (openDetails != null)
                    Semantics(
                      button: true,
                      label: '${widget.title} details',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.on
                              ? Colors.black.withValues(alpha: 0.08)
                              : Colors.transparent,
                          border: Border(
                            left: BorderSide(
                              color: widget.on
                                  ? scheme.onPrimary.withValues(alpha: 0.14)
                                  : scheme.onSurface.withValues(alpha: 0.08),
                              width: 0.75,
                            ),
                          ),
                        ),
                        child: InkWell(
                          onTap: openDetails,
                          child: SizedBox(
                            width: 36,
                            child: Center(
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: sub,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RadialRipplePainter extends CustomPainter {
  const _RadialRipplePainter({
    required this.progress,
    required this.origin,
    required this.color,
  });

  final double progress;
  final Alignment origin;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.005) return;
    if (progress >= 0.995) {
      canvas.drawRect(Offset.zero & size, Paint()..color = color);
      return;
    }
    final cx = (origin.x + 1) * 0.5 * size.width;
    final cy = (origin.y + 1) * 0.5 * size.height;
    final center = Offset(cx, cy);
    final maxR = math.max(
      math.max(center.distance, (center - Offset(size.width, 0)).distance),
      math.max(
        (center - Offset(0, size.height)).distance,
        (center - Offset(size.width, size.height)).distance,
      ),
    );
    canvas.drawCircle(center, maxR * progress, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RadialRipplePainter old) =>
      old.progress != progress || old.origin != origin || old.color != color;
}

// ---------------------------------------------------------------------------
// Vertical & horizontal liquid sliders.

class _VerticalBrightnessBar extends ConsumerWidget {
  const _VerticalBrightnessBar({required this.monitorId});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outputs = ref.watch(displayLayoutProvider)?.outputs ?? const [];
    DisplayOutput? output;
    for (final o in outputs) {
      if (o.monitorId == monitorId) output = o;
    }
    final level = ref.watch(
      displayBrightnessProvider.select((s) => s.levels[monitorId]),
    );
    if (output == null || level == null) {
      return const _UnavailableVerticalBar(
        icon: Icons.brightness_high_rounded,
        tooltip: 'Brightness unavailable',
      );
    }
    final targetOutput = output;
    final controller = ref.read(displayBrightnessProvider.notifier);
    return LiquidSlider(
      value: level,
      icon: Icons.brightness_high_rounded,
      label: 'Brightness',
      axis: Axis.vertical,
      radius: QsLayoutMetrics.sliderRadius,
      onChanged: (v) => controller.setLevel(targetOutput, v),
      onChangeEnd: (v) => controller.commitLevel(targetOutput, v),
    );
  }
}

class _VerticalVolumeBar extends ConsumerStatefulWidget {
  const _VerticalVolumeBar({required this.onDevices});

  final VoidCallback onDevices;

  @override
  ConsumerState<_VerticalVolumeBar> createState() => _VerticalVolumeBarState();
}

class _VerticalVolumeBarState extends ConsumerState<_VerticalVolumeBar> {
  final _muteMemory = QsVolumeMuteMemory();
  ShellAudioServices? _audio;
  double? _pending;

  @override
  void dispose() {
    if (_pending case final value?) _audio?.commitVolume(value);
    super.dispose();
  }

  void _toggleMute(ShellAudioServices services, double currentVolume) {
    final next = _muteMemory.toggleTarget(currentVolume);
    services.beginVolumeInteraction();
    services.setVolume(next);
    services.commitVolume(next);
  }

  @override
  Widget build(BuildContext context) {
    final services = _audio = ShellServicesScope.of(context);
    if (!ref.watch(services.volumeAvailable)) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTap: widget.onDevices,
        child: const _UnavailableVerticalBar(
          icon: Icons.volume_off_rounded,
          tooltip: 'Audio unavailable',
        ),
      );
    }
    final volume = ref.watch(services.volume);
    _muteMemory.observe(volume);
    final muted = volume <= QsVolumeMuteMemory.muteThreshold;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTap: widget.onDevices,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LiquidSlider(
            value: volume,
            icon: volumeIcon(volume),
            label: services.strings(context).volumeTitle,
            axis: Axis.vertical,
            radius: QsLayoutMetrics.sliderRadius,
            muted: muted,
            onChangeStart: () {
              _pending = volume;
              services.beginVolumeInteraction();
            },
            onChanged: (v) {
              _pending = v;
              _muteMemory.observe(v);
              services.setVolume(v);
            },
            onChangeEnd: (v) {
              _pending = null;
              _muteMemory.observe(v);
              services.commitVolume(v);
            },
          ),
          // Tapping the bottom icon zone toggles mute/unmute while vertical
          // drags starting anywhere on the pill still scrub volume smoothly.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 44,
            child: Semantics(
              button: true,
              toggled: muted,
              label: muted ? 'Unmute volume' : 'Mute volume',
              child: Tooltip(
                message: muted ? 'Unmute' : 'Mute',
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => _toggleMute(services, volume),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Subtle disabled vertical pill rendered when brightness or audio hardware
/// control is unavailable, keeping the 60/40 hero geometry balanced.
class _UnavailableVerticalBar extends StatelessWidget {
  const _UnavailableVerticalBar({required this.icon, required this.tooltip});

  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Semantics(
      enabled: false,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Container(
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: dark ? 0.07 : 0.06),
            borderRadius: BorderRadius.circular(QsLayoutMetrics.sliderRadius),
            border: Border.all(
              color: scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.08),
              width: 0.75,
            ),
          ),
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.only(bottom: 14),
          child: Icon(
            icon,
            size: 20,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
          ),
        ),
      ),
    );
  }
}

/// Horizontal liquid bar wrapper retained for backwards compatibility.
class LevelBar extends StatelessWidget {
  const LevelBar({
    required this.value,
    required this.icon,
    required this.label,
    required this.onChanged,
    required this.onChangeEnd,
    this.onChangeStart,
    this.trailing,
    this.muted = false,
    super.key,
  });

  final double value;
  final IconData icon;
  final String label;
  final VoidCallback? onChangeStart;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;
  final Widget? trailing;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 48,
              child: LiquidSlider(
                value: value,
                icon: icon,
                label: label,
                axis: Axis.horizontal,
                muted: muted,
                onChangeStart: onChangeStart,
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ),
          if (trailing case final trailing?) ...[
            const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    );
  }
}

/// Reusable horizontal sound-output icon button helper for wide fallback bars.
class QsSoundDevicesIconButton extends StatelessWidget {
  const QsSoundDevicesIconButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButtonM3E(
      tooltip: 'Sound output',
      variant: IconButtonM3EVariant.tonal,
      size: IconButtonM3ESize.sm,
      onPressed: onPressed,
      icon: const Icon(Icons.speaker_group_outlined),
    );
  }
}
