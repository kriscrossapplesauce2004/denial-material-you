import 'dart:async';

import 'package:denial_flutter_sdk/glass_configuration.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/liquid_slider.dart';
import '../widgets/motion.dart';
import 'qs_catalog.dart';
import 'qs_math.dart';
import 'qs_tiles.dart' show QsWideTile;

/// Brightness (with the theme button) and volume (with the sound output
/// button) above the paired Wi-Fi and Bluetooth tiles. Without a brightness
/// control (most external monitors), the theme button joins the volume row.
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
    final network = ref.watch(networkConnectivityProvider);
    final bluetooth = ref.watch(bluetoothProvider);
    final snapshot = network.snapshot;
    final wifiOn = snapshot.wifiDeviceAvailable && snapshot.wirelessEnabled;
    final btOn = bluetooth.available && bluetooth.powered;

    final outputs = ref.watch(displayLayoutProvider)?.outputs ?? const [];
    DisplayOutput? brightnessOutput;
    for (final o in outputs) {
      if (o.monitorId == monitorId) brightnessOutput = o;
    }
    final brightnessLevel = ref.watch(
      displayBrightnessProvider.select((s) => s.levels[monitorId]),
    );
    final hasBrightness = brightnessOutput != null && brightnessLevel != null;

    final l10n = context.l10n;
    final wifiStatus = qsWifiStatus(network, l10n);
    final btStatus = qsBluetoothStatus(bluetooth, l10n);
    // Only say something the title and icon don't already.
    String worthSaying(String status) =>
        status == l10n.commonOn || status == l10n.commonOff ? '' : status;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasBrightness) ...[
          SizedBox(
            height: QsLayoutMetrics.sliderHeight,
            child: Row(
              children: [
                Expanded(
                  child: _BrightnessBar(
                    output: brightnessOutput,
                    level: brightnessLevel,
                  ),
                ),
                const SizedBox(width: QsLayoutMetrics.gap),
                const _ThemeButton(),
              ],
            ),
          ),
          const SizedBox(height: QsLayoutMetrics.sliderRowGap),
        ],
        SizedBox(
          height: QsLayoutMetrics.sliderHeight,
          child: Row(
            children: [
              Expanded(child: QsVolumeBar(onDevices: onOpenSound)),
              if (!hasBrightness) ...[
                const SizedBox(width: QsLayoutMetrics.gap),
                const _ThemeButton(),
              ],
              const SizedBox(width: QsLayoutMetrics.gap),
              QsRoundButton(
                icon: Icons.tune_rounded,
                tooltip: 'Volume',
                onPressed: onOpenSound,
              ),
            ],
          ),
        ),
        const SizedBox(height: QsLayoutMetrics.sectionGap),
        SizedBox(
          height: QsLayoutMetrics.heroTileHeight,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: QsWideTile(
                  icon: wifiOn ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                  title: l10n.commonWifi,
                  subtitle: worthSaying(wifiStatus),
                  on: wifiOn,
                  onToggle: qsWifiCanToggle(network)
                      ? () => unawaited(
                          ref
                              .read(networkConnectivityProvider.notifier)
                              .toggleWireless(),
                        )
                      : null,
                  onOpen: onOpenWifi,
                ),
              ),
              const SizedBox(width: QsLayoutMetrics.gap),
              Expanded(
                child: QsWideTile(
                  icon: btOn
                      ? Icons.bluetooth_rounded
                      : Icons.bluetooth_disabled_rounded,
                  title: l10n.commonBluetooth,
                  subtitle: worthSaying(btStatus),
                  on: btOn,
                  onToggle: qsBluetoothCanToggle(bluetooth)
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
      ],
    );
  }
}

/// The round button beside a level row: same tone as the slider track, a
/// bare icon in the middle.
class QsRoundButton extends StatelessWidget {
  const QsRoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Squash(
          scaleX: 0.06,
          scaleY: 0.06,
          child: Material(
            color: sys.control,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              hoverColor: sys.onPanel.withValues(alpha: 0.08),
              child: SizedBox.square(
                dimension: QsLayoutMetrics.roundButtonSize,
                child: Icon(icon, size: 20, color: sys.onPanel),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Switches between the dark and light theme.
class _ThemeButton extends ConsumerWidget {
  const _ThemeButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(
      shellSettingsProvider.select((s) => s.appearance),
    );
    // Same rule Denial uses for the shell: glass mode follows the glass
    // appearance, otherwise the colour-scheme preference.
    final glassMode =
        appearance.transparencyMode == ShellTransparencyMode.glass;
    final dark = glassMode
        ? appearance.glass.appearance == ShellGlassAppearance.dark
        : appearance.colorSchemePreference.effectiveBrightness ==
              Brightness.dark;
    return QsRoundButton(
      icon: dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
      tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
      onPressed: () {
        final settings = ref.read(shellSettingsProvider.notifier);
        // Apps follow the colour-scheme preference; the shell follows glass.
        settings.setColorSchemePreference(
          dark
              ? DesktopColorSchemePreference.preferLight
              : DesktopColorSchemePreference.preferDark,
        );
        if (glassMode) {
          settings.setGlassConfiguration(
            appearance.glass.copyWith(
              appearance: dark
                  ? ShellGlassAppearance.light
                  : ShellGlassAppearance.dark,
            ),
          );
        }
      },
    );
  }
}

/// Solid slider colours from the system roles.
LiquidSliderColors qsSliderColors(BuildContext context) {
  final sys = MaterialYouScope.of(context).sys;
  return LiquidSliderColors(
    track: sys.control,
    fill: sys.controlOn,
    onTrack: sys.onPanel,
    onFill: sys.onControlOn,
  );
}

class _BrightnessBar extends ConsumerWidget {
  const _BrightnessBar({required this.output, required this.level});

  final DisplayOutput output;
  final double level;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(displayBrightnessProvider.notifier);
    return LiquidSlider(
      value: level,
      icon: Icons.brightness_medium_rounded,
      label: 'Brightness',
      splitTrack: true,
      axis: Axis.horizontal,
      radius: QsLayoutMetrics.sliderRadius,
      showPercentOnInteract: true,
      colors: qsSliderColors(context),
      onChanged: (v) => controller.setLevel(output, v),
      onChangeEnd: (v) => controller.commitLevel(output, v),
    );
  }
}

class QsVolumeBar extends ConsumerStatefulWidget {
  const QsVolumeBar({this.onDevices, super.key});

  final VoidCallback? onDevices;

  @override
  ConsumerState<QsVolumeBar> createState() => _QsVolumeBarState();
}

class _QsVolumeBarState extends ConsumerState<QsVolumeBar> {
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
        child: const _UnavailableBar(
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
            icon: muted ? Icons.music_off_rounded : Icons.music_note_rounded,
            label: services.strings(context).volumeTitle,
            splitTrack: true,
            axis: Axis.horizontal,
            radius: QsLayoutMetrics.sliderRadius,
            showPercentOnInteract: true,
            colors: qsSliderColors(context),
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
          // Leave the rest of the track available for taps and scrubbing.
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 44,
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

/// Clearly labelled translucent fallback when an audio endpoint is absent.
class _UnavailableBar extends StatelessWidget {
  const _UnavailableBar({required this.icon, required this.tooltip});

  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final text = Theme.of(context).textTheme;
    return Semantics(
      enabled: false,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Container(
          margin: const EdgeInsets.symmetric(
            vertical:
                (QsLayoutMetrics.sliderHeight -
                    QsLayoutMetrics.sliderTrackHeight) /
                2,
          ),
          decoration: BoxDecoration(
            color: sys.control,
            borderRadius: BorderRadius.circular(QsLayoutMetrics.sliderRadius),
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Icon(icon, size: 18, color: sys.onPanel.withValues(alpha: 0.6)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tooltip,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelMedium?.copyWith(
                    color: sys.onPanel.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
