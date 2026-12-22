import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences_model.dart';
import '../widgets/liquid_slider.dart';
import 'qs_catalog.dart';
import 'qs_hero.dart' show qsSliderColors;
import 'qs_math.dart';
import 'qs_page.dart' show QsPageSignal;
import 'qs_tile_page.dart' show quietTimerProvider;

/// What a 2×2 tile has under its name: the part of its page that is used
/// most, small enough to use without opening it.
class QsMiniWidget extends StatelessWidget {
  const QsMiniWidget({required this.tile, this.onOpen, super.key});

  final QsTileView tile;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => switch (tile.id) {
    DenialQuickTiles.wifi => _Networks(onOpen: onOpen),
    DenialQuickTiles.bluetooth => _Devices(onOpen: onOpen),
    DenialQuickTiles.powerProfile => const _PowerModes(),
    DenialQuickTiles.dnd => const _QuietFor(),
    DenialQuickTiles.flashlight => const _Beam(),
    DenialQuickTiles.airplaneMode => const _Radios(),
    DenialQuickTiles.autoRotate => const _Turning(),
    DenialQuickTiles.mobileData => const _Cellular(),
    _ => _MiniChoices<bool>(
      choices: const [
        (false, 'Off', Icons.close_rounded),
        (true, 'On', Icons.check_rounded),
      ],
      value: tile.on,
      onChanged: tile.enabled && !tile.busy
          ? (on) {
              if (on != tile.on) tile.onTap();
            }
          : null,
    ),
  };
}

/// Buttons side by side, one of them chosen: words, or pictures with the
/// words as their tooltips.
class _MiniChoices<T> extends StatelessWidget {
  const _MiniChoices({
    required this.choices,
    required this.value,
    required this.onChanged,
    this.words = false,
  });

  final List<(T, String, IconData?)> choices;
  final T? value;
  final ValueChanged<T>? onChanged;
  final bool words;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 5,
    children: [
      for (final (choice, label, icon) in choices)
        Expanded(
          child: _MiniButton(
            label: label,
            icon: words ? null : icon,
            on: choice == value,
            onTap: onChanged == null ? null : () => onChanged!(choice),
          ),
        ),
    ],
  );
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.label,
    required this.icon,
    required this.on,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final ink = (on ? sys.onControlOn : sys.onPanel).withValues(
      alpha: onTap == null ? 0.38 : 1,
    );
    final button = Material(
      color: on ? sys.controlOn : sys.onPanel.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(on ? 13 : 21),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: ink.withValues(alpha: 0.08),
        child: SizedBox(
          height: 42,
          child: Center(
            child: icon == null
                ? Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: _miniText(context).copyWith(color: ink),
                  )
                : Icon(icon, size: 20, color: ink),
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: icon == null ? button : Tooltip(message: label, child: button),
    );
  }
}

TextStyle _miniText(BuildContext context) =>
    (Theme.of(context).textTheme.bodyMedium ?? const TextStyle()).copyWith(
      fontSize: 13.5,
      height: 1.2,
      color: MaterialYouScope.of(context).sys.onPanel,
      fontVariations: const [FontVariation('wght', 480)],
    );

/// One thing to connect to. Lit when it is connected.
class _MiniRow extends StatelessWidget {
  const _MiniRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on = false,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool on;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final sys = MaterialYouScope.of(context).sys;
    final ink = on ? sys.onPanelVariant : sys.onPanel;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        type: MaterialType.transparency,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : onTap,
          hoverColor: sys.onPanel.withValues(alpha: 0.08),
          child: SizedBox(
            height: 30,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                spacing: 9,
                children: [
                  SizedBox.square(
                    dimension: 18,
                    child: busy
                        ? CircularProgressIndicator(
                            strokeWidth: 2,
                            padding: const EdgeInsets.all(2),
                            color: ink,
                          )
                        : Icon(icon, size: 18, color: ink),
                  ),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _miniText(context).copyWith(color: ink),
                    ),
                  ),
                  if (on) Icon(Icons.check_rounded, size: 16, color: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniNote extends StatelessWidget {
  const _MiniNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: _miniText(context).copyWith(
          color: MaterialYouScope.of(context).sys.onPanel
              .withValues(alpha: 0.75),
        ),
      ),
    ),
  );
}

/// The best networks around besides the one in use, which the tile names.
class _Networks extends ConsumerStatefulWidget {
  const _Networks({required this.onOpen});

  final VoidCallback? onOpen;

  @override
  ConsumerState<_Networks> createState() => _NetworksState();
}

class _NetworksState extends ConsumerState<_Networks> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(networkConnectivityProvider.notifier).scan());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(networkConnectivityProvider);
    final wifi = state.snapshot;
    if (!wifi.wifiDeviceAvailable) return const _MiniNote('No Wi-Fi adapter');
    if (!wifi.wirelessEnabled) {
      return const _MiniNote('Turn on to see networks');
    }
    final others = [
      for (final network in qsWifiNetworks(wifi))
        if (!network.connected) network,
    ];
    if (others.isEmpty) {
      return _MiniNote(
        state.scanning ? 'Looking for networks…' : 'No other networks',
      );
    }
    return Column(
      children: [
        for (final network in others.take(2))
          _MiniRow(
            icon: qsWifiSignalIcon(network.strength),
            label: network.ssid,
            busy: state.busyNetworks.contains(network.identity),
            // One that wants a password asks for it on the page.
            onTap: !network.connectable || qsWifiNeedsPassword(network)
                ? widget.onOpen
                : () => unawaited(
                    ref
                        .read(networkConnectivityProvider.notifier)
                        .connect(network),
                  ),
          ),
      ],
    );
  }
}

/// The paired devices, connected ones first.
class _Devices extends ConsumerWidget {
  const _Devices({required this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bluetoothProvider);
    if (!state.available) return const _MiniNote('No Bluetooth adapter');
    if (!state.powered) return const _MiniNote('Turn on to see devices');
    final devices = [
      for (final device in state.devices)
        if (device.paired && device.connected) device,
      for (final device in state.devices)
        if (device.paired && !device.connected) device,
    ];
    if (devices.isEmpty) {
      return _MiniRow(
        icon: Icons.add_rounded,
        label: 'Pair a device',
        onTap: onOpen,
      );
    }
    return Column(
      children: [
        for (final device in devices.take(2))
          _MiniRow(
            icon: qsBluetoothDeviceIcon(device.icon),
            label: device.name.isEmpty ? device.address : device.name,
            on: device.connected,
            busy: state.busyDevices.contains(device.objectPath),
            onTap: () => unawaited(
              ref.read(bluetoothProvider.notifier).toggleConnection(device),
            ),
          ),
      ],
    );
  }
}

class _PowerModes extends ConsumerWidget {
  const _PowerModes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final power = ref.watch(qsPowerProfileProvider);
    final hasBattery = ref.watch(
      batteryProvider.select((battery) => battery.capacity != null),
    );
    return _MiniChoices<String>(
      choices: [
        for (final mode in power?.available ?? const <String>[])
          (
            mode,
            qsPowerLabel(mode, context.l10n, hasBattery: hasBattery),
            qsPowerIcon(mode, hasBattery: hasBattery),
          ),
      ],
      value: power?.active,
      onChanged: (mode) =>
          unawaited(ref.read(qsPowerProfileProvider.notifier).select(mode)),
    );
  }
}

class _QuietFor extends ConsumerWidget {
  const _QuietFor();

  @override
  Widget build(BuildContext context, WidgetRef ref) => _MiniChoices<int>(
    words: true,
    choices: const [(30, '30 m', null), (60, '1 h', null), (120, '2 h', null)],
    value: ref.watch(quietTimerProvider)?.minutes,
    onChanged: ref.read(quietTimerProvider.notifier).start,
  );
}

class _Beam extends ConsumerWidget {
  const _Beam();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(flashlightProvider);
    final controller = ref.read(flashlightProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: SizedBox(
        height: QsLayoutMetrics.sliderHeight,
        child: LiquidSlider(
          value: state.on ? state.level : 0,
          icon: Icons.flashlight_on_rounded,
          label: 'Flashlight strength',
          splitTrack: true,
          axis: Axis.horizontal,
          radius: QsLayoutMetrics.sliderRadius,
          colors: qsSliderColors(context).onControl(context),
          onChanged: controller.setLevel,
          onChangeEnd: controller.commitLevel,
        ),
      ),
    );
  }
}

extension on LiquidSliderColors {
  /// The track stands out from a tile, not from the panel.
  LiquidSliderColors onControl(BuildContext context) => LiquidSliderColors(
    track: MaterialYouScope.of(context).sys.onPanel.withValues(alpha: 0.14),
    fill: fill,
    onTrack: onTrack,
    onFill: onFill,
  );
}

/// The radios airplane mode turns off, which may come back one by one.
class _Radios extends ConsumerWidget {
  const _Radios();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wifi = ref.watch(networkConnectivityProvider);
    final bluetooth = ref.watch(bluetoothProvider);
    return Row(
      spacing: 5,
      children: [
        Expanded(
          child: _MiniButton(
            label: context.l10n.commonWifi,
            icon: Icons.wifi_rounded,
            on:
                wifi.snapshot.wifiDeviceAvailable &&
                wifi.snapshot.wirelessEnabled,
            onTap: qsWifiCanToggle(wifi)
                ? () => unawaited(
                    ref
                        .read(networkConnectivityProvider.notifier)
                        .toggleWireless(),
                  )
                : null,
          ),
        ),
        Expanded(
          child: _MiniButton(
            label: context.l10n.commonBluetooth,
            icon: Icons.bluetooth_rounded,
            on: bluetooth.available && bluetooth.powered,
            onTap: qsBluetoothCanToggle(bluetooth)
                ? () => unawaited(
                    ref.read(bluetoothProvider.notifier).togglePower(),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

class _Turning extends ConsumerWidget {
  const _Turning();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(rotationLockProvider);
    return _MiniChoices<bool>(
      choices: const [
        (false, 'Turn with the device', Icons.screen_rotation_rounded),
        (true, 'Keep it this way', Icons.screen_lock_rotation_rounded),
      ],
      value: state.locked,
      onChanged: state.busy
          ? null
          : (locked) {
              if (locked != state.locked) {
                unawaited(ref.read(rotationLockProvider.notifier).toggle());
              }
            },
    );
  }
}

class _Cellular extends ConsumerWidget {
  const _Cellular();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(mobileNetworkProvider).value;
    if (state == null || !state.registered) {
      return const _MiniNote('No service');
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              state.technology.isEmpty
                  ? '${state.strength}%'
                  : state.technology,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _miniText(context).copyWith(fontSize: 20),
            ),
          ),
          SizedBox(
            height: 38,
            child: FittedBox(child: QsPageSignal(strength: state.strength)),
          ),
        ],
      ),
    );
  }
}
