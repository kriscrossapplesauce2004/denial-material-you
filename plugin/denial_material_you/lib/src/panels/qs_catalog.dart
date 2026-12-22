import 'dart:async';

import 'package:denial_flutter_sdk/dashboard.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences_model.dart';
import 'qs_plugin_cards.dart';

/// Tiles other plugins add to Denial's quick settings. Denial injects them
/// when it builds the shell; the bar surface hands them over here.
List<ShellQuickTile> shellQuickTiles = const [];

/// What one quick settings tile shows now, and what a press does.
@immutable
final class QsTileView {
  const QsTileView({
    required this.id,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle = '',
    this.on = false,
    this.enabled = true,
    this.busy = false,
    this.card,
  });

  final String id;
  final IconData icon;
  final String label;
  final String subtitle;
  final bool on;
  final bool enabled;
  final bool busy;
  final VoidCallback onTap;

  /// Drawn in place of a switch, two by two.
  final ShellDashboardCard? card;
}

/// Denial's own quick settings that work on this computer, then the tiles
/// plugins add and their cards, in Denial's order. Conditions, state and actions are those of
/// the stock shade; a tile whose hardware or service is absent is left out.
///
/// The player is only there while one is open; [editing] keeps it, so it can
/// be placed at any time.
List<QsTileView> watchQsTiles(
  BuildContext context,
  WidgetRef ref, {
  bool editing = false,
}) {
  final l10n = context.l10n;
  String onOff(bool on) => on ? l10n.commonOn : l10n.commonOff;

  final mobile =
      ref.watch(mobileNetworkProvider).value ?? const MobileNetworkSnapshot();
  final mobileSwitch = ref.watch(qsMobileDataSwitchProvider);
  final power = ref.watch(qsPowerProfileProvider);
  final dnd = ref.watch(
    desktopNotificationsProvider.select((s) => s.doNotDisturb),
  );
  final settingsReady = ref.watch(
    shellSettingsSyncStatusProvider.select(
      (s) => s.phase == ShellSettingsSyncPhase.ready,
    ),
  );
  final charge = ref.watch(
    batteryProvider.select((battery) => battery.capacity),
  );
  final hasBattery = charge != null;
  final rotation = ref.watch(rotationLockProvider);
  final recording = ref.watch(screenRecordingProvider);
  final airplane = ref.watch(airplaneModeProvider);
  final flashlight = ref.watch(flashlightProvider);
  final wifi = ref.watch(networkConnectivityProvider);
  final bluetooth = ref.watch(bluetoothProvider);
  final wifiOn =
      wifi.snapshot.wifiDeviceAvailable && wifi.snapshot.wirelessEnabled;
  final playback = ref.watch(mediaPlaybackProvider).value;
  final song = playback != null && playback.available ? playback : null;
  final bluetoothOn = bluetooth.available && bluetooth.powered;
  // Only say something the name and the icon don't already.
  String worthSaying(String status) =>
      status == l10n.commonOn || status == l10n.commonOff ? '' : status;

  return [
    QsTileView(
      id: DenialQuickTiles.wifi,
      icon: wifiOn ? Icons.wifi_rounded : Icons.wifi_off_rounded,
      label: l10n.commonWifi,
      subtitle: worthSaying(qsWifiStatus(wifi, l10n)),
      on: wifiOn,
      enabled: qsWifiCanToggle(wifi),
      onTap: () => unawaited(
        ref.read(networkConnectivityProvider.notifier).toggleWireless(),
      ),
    ),
    QsTileView(
      id: DenialQuickTiles.bluetooth,
      icon: bluetoothOn
          ? Icons.bluetooth_rounded
          : Icons.bluetooth_disabled_rounded,
      label: l10n.commonBluetooth,
      subtitle: worthSaying(qsBluetoothStatus(bluetooth, l10n)),
      on: bluetoothOn,
      enabled: qsBluetoothCanToggle(bluetooth),
      onTap: () =>
          unawaited(ref.read(bluetoothProvider.notifier).togglePower()),
    ),
    if (mobile.modemPath != null)
      QsTileView(
        id: DenialQuickTiles.mobileData,
        icon: Icons.network_cell_rounded,
        label: l10n.mobileData,
        subtitle: mobileSwitch.failed
            ? l10n.mobileChangeFailed
            : !mobile.radioPowered
            ? l10n.commonOff
            : mobile.locked
            ? l10n.simLocked
            : !mobile.enabled
            ? l10n.commonOff
            : !mobile.connected
            ? l10n.mobileDisconnected
            : mobile.operatorName.isEmpty
            ? l10n.mobileConnected
            : mobile.operatorName,
        on: mobile.enabled && mobile.radioPowered,
        enabled: mobile.canToggle,
        busy: mobileSwitch.busy,
        onTap: () => unawaited(
          ref.read(qsMobileDataSwitchProvider.notifier).set(!mobile.enabled),
        ),
      ),
    if (power != null)
      QsTileView(
        id: DenialQuickTiles.powerProfile,
        icon: qsPowerIcon(power.active, hasBattery: hasBattery),
        label: qsPowerLabel(power.active, l10n, hasBattery: hasBattery),
        subtitle: hasBattery ? '$charge% battery' : '',
        on: power.active != PowerProfile.balanced,
        onTap: () =>
            unawaited(ref.read(qsPowerProfileProvider.notifier).cycle()),
      ),
    QsTileView(
      id: DenialQuickTiles.dnd,
      icon: Icons.do_not_disturb_on_rounded,
      label: 'Do not disturb',
      subtitle: settingsReady ? onOff(dnd) : l10n.commonLoading,
      on: dnd,
      enabled: settingsReady,
      onTap: () =>
          ref.read(desktopNotificationsProvider.notifier).toggleDoNotDisturb(),
    ),
    if (rotation.supported)
      QsTileView(
        id: DenialQuickTiles.autoRotate,
        icon: rotation.locked
            ? Icons.screen_lock_rotation_rounded
            : Icons.screen_rotation_rounded,
        label: l10n.quickSettingsAutoRotate,
        subtitle: rotation.error != null
            ? l10n.commonError
            : onOff(!rotation.locked),
        on: !rotation.locked,
        busy: rotation.busy,
        onTap: () => ref.read(rotationLockProvider.notifier).toggle(),
      ),
    if (recording.available)
      QsTileView(
        id: DenialQuickTiles.screenRecording,
        icon: recording.recording
            ? Icons.stop_circle_rounded
            : Icons.radio_button_checked_rounded,
        label: recording.recording
            ? l10n.quickSettingsRecording
            : l10n.quickSettingsScreenRecording,
        on: recording.recording,
        busy: recording.busy,
        onTap: () => ref.read(screenRecordingProvider.notifier).toggle(),
      ),
    QsTileView(
      id: DenialQuickTiles.airplaneMode,
      icon: Icons.airplanemode_active_rounded,
      label: 'Airplane mode',
      subtitle: onOff(airplane.enabled),
      on: airplane.enabled,
      busy: airplane.busy,
      onTap: () => unawaited(ref.read(airplaneModeProvider.notifier).toggle()),
    ),
    if (flashlight.available)
      QsTileView(
        id: DenialQuickTiles.flashlight,
        icon: Icons.flashlight_on_rounded,
        label: 'Flashlight',
        subtitle: flashlight.on
            ? '${(flashlight.level * 100).round().clamp(1, 100)}%'
            : l10n.commonOff,
        on: flashlight.on,
        onTap: () => ref.read(flashlightProvider.notifier).toggle(),
      ),
    if (song != null || editing)
      QsTileView(
        id: DenialQuickTiles.media,
        icon: song?.playing ?? false
            ? Icons.pause_rounded
            : Icons.play_arrow_rounded,
        label: song == null
            ? 'Media'
            : song.title.isEmpty
            ? song.identity
            : song.title,
        subtitle: song?.artistLabel ?? '',
        on: song?.playing ?? false,
        enabled: song != null && (song.canPlay || song.canPause),
        onTap: () =>
            unawaited(ref.read(mediaPlayerServiceProvider).playPause()),
      ),
    for (final tile in shellQuickTiles)
      if (tile.watch(context, ref) case final state?)
        QsTileView(
          id: tile.id,
          icon: state.icon,
          label: state.title,
          subtitle: state.subtitle ?? '',
          on: state.active,
          enabled: state.enabled,
          busy: state.busy,
          onTap: () => tile.activate(ref),
        ),
    for (final card in shellDashboardCards)
      QsTileView(
        id: qsCardTileId(card),
        icon: Icons.widgets_rounded,
        label: qsCardLabel(card.id),
        onTap: () {},
        card: card,
      ),
  ];
}

/// The Wi-Fi tile's second line, worded and ordered as in stock Denial.
String qsWifiStatus(NetworkConnectivityState state, AppLocalizations l10n) {
  final wifi = state.snapshot;
  if (state.initializing) return l10n.wifiLoadingService;
  if (!wifi.serviceAvailable) return l10n.wifiServiceUnavailableShort;
  if (!wifi.wifiDeviceAvailable) return l10n.wifiNoAdapter;
  if (!wifi.wirelessHardwareEnabled) return l10n.wifiHardwareDisabled;
  if (!wifi.wirelessEnabled) return l10n.commonOff;
  final ssid = wifi.connectedNetwork?.ssid;
  String named(String alone, String status) =>
      ssid == null ? alone : l10n.wifiNamedStatus(ssid, status);
  return switch (wifi.status) {
    NetworkConnectivityStatus.connecting => l10n.commonConnecting,
    NetworkConnectivityStatus.online => ssid ?? l10n.commonOnline,
    NetworkConnectivityStatus.captivePortal => named(
      l10n.wifiSignInRequired,
      l10n.wifiSignInRequired,
    ),
    NetworkConnectivityStatus.limited => named(
      l10n.wifiLimitedConnection,
      l10n.commonLimited,
    ),
    NetworkConnectivityStatus.local => named(
      l10n.wifiLocalConnection,
      l10n.wifiLocalOnly,
    ),
    NetworkConnectivityStatus.disconnected => l10n.commonNotConnected,
    NetworkConnectivityStatus.disabled => l10n.commonOff,
    NetworkConnectivityStatus.unavailable => l10n.commonUnavailable,
  };
}

/// Whether the Wi-Fi switch can work now, by stock Denial's rule.
bool qsWifiCanToggle(NetworkConnectivityState state) {
  final wifi = state.snapshot;
  return !state.initializing &&
      wifi.serviceAvailable &&
      wifi.wifiDeviceAvailable &&
      wifi.wirelessHardwareEnabled &&
      wifi.radioPermission != NetworkPermission.denied &&
      !state.radioChanging;
}

/// The Bluetooth tile's second line, worded and ordered as in stock Denial.
String qsBluetoothStatus(BluetoothState state, AppLocalizations l10n) {
  if (state.initializing) return l10n.bluetoothLoadingService;
  if (!state.serviceAvailable) return l10n.bluetoothServiceUnavailableShort;
  if (!state.available) return l10n.bluetoothNoAdapterShort;
  if (!state.powered) return l10n.commonOff;
  final connected = [
    for (final device in state.devices)
      if (device.connected) device.name,
  ];
  if (connected.length == 1) return connected.single;
  if (connected.length > 1) {
    return l10n.bluetoothDevicesConnected(connected.length);
  }
  return state.discovering ? l10n.commonScanning : l10n.commonOn;
}

/// Whether the Bluetooth switch can work now, by stock Denial's rule.
bool qsBluetoothCanToggle(BluetoothState state) =>
    !state.initializing &&
    state.serviceAvailable &&
    state.available &&
    !state.powerChanging;

IconData qsPowerIcon(String profile, {required bool hasBattery}) =>
    switch (profile) {
      PowerProfile.powerSave =>
        hasBattery ? Icons.battery_saver_rounded : Icons.eco_rounded,
      PowerProfile.performance => Icons.speed_rounded,
      _ => Icons.balance_rounded,
    };

String qsPowerLabel(
  String profile,
  AppLocalizations l10n, {
  required bool hasBattery,
}) => switch (profile) {
  PowerProfile.powerSave =>
    hasBattery ? l10n.quickSettingsBatterySaver : 'Power saver',
  PowerProfile.performance => l10n.quickSettingsHighPerformance,
  _ => l10n.quickSettingsBalanced,
};

typedef QsPowerState = ({String active, List<String> available});

/// The running power profile and the ones on offer; null without a service.
final qsPowerProfileProvider =
    NotifierProvider<QsPowerProfileController, QsPowerState?>(
      QsPowerProfileController.new,
    );

class QsPowerProfileController extends Notifier<QsPowerState?> {
  var _writing = false;

  @override
  QsPowerState? build() {
    unawaited(refresh());
    return null;
  }

  /// Reads the profile again: other programs change it too.
  Future<void> refresh() async {
    final profiles = await ref.read(powerProfileServiceProvider).readProfiles();
    if (!ref.mounted || _writing) return;
    state = _from(profiles);
  }

  /// Switches to the next profile the service offers.
  Future<void> cycle() async {
    final current = state;
    if (current == null) return;
    await select(PowerProfile.next(current.active, current.available));
  }

  /// Switches to [next], then shows whichever profile really runs.
  Future<void> select(String next) async {
    final current = state;
    if (current == null || _writing || next == current.active) return;
    _writing = true;
    state = (active: next, available: current.available);
    final service = ref.read(powerProfileServiceProvider);
    try {
      await service.write(next);
      final actual = await service.readProfiles();
      if (ref.mounted) state = _from(actual);
    } finally {
      _writing = false;
    }
  }

  static QsPowerState? _from(PowerProfiles? profiles) => profiles == null
      ? null
      : (active: profiles.active, available: profiles.available);
}

/// Turning mobile data on or off, and whether that last failed.
final qsMobileDataSwitchProvider =
    NotifierProvider<_MobileDataSwitch, ({bool busy, bool failed})>(
      _MobileDataSwitch.new,
    );

class _MobileDataSwitch extends Notifier<({bool busy, bool failed})> {
  @override
  ({bool busy, bool failed}) build() => (busy: false, failed: false);

  Future<void> set(bool enabled) async {
    if (state.busy) return;
    state = (busy: true, failed: false);
    var failed = false;
    try {
      await ref.read(mobileNetworkServiceProvider).setEnabled(enabled);
    } on Object {
      failed = true;
    }
    if (ref.mounted) state = (busy: false, failed: failed);
  }
}

/// What the battery is doing and for how long still.
String qsBatteryNote(UPowerBattery battery) {
  String time(Duration left) => [
    if (left.inHours > 0) '${left.inHours} h',
    if (left.inMinutes % 60 > 0) '${left.inMinutes % 60} min',
  ].join(' ');
  final empty = battery.timeToEmpty;
  final full = battery.timeToFull;
  return switch (battery.state) {
    UPowerBatteryState.fullyCharged => 'Fully charged',
    UPowerBatteryState.pendingCharge => 'Plugged in, not charging',
    UPowerBatteryState.charging =>
      full != null && full.inMinutes > 0 ? 'Full in ${time(full)}' : 'Charging',
    _ =>
      empty != null && empty.inMinutes > 0
          ? 'About ${time(empty)} left'
          : 'On battery',
  };
}

IconData qsWifiSignalIcon(int strength) => switch (strength) {
  >= 75 => Icons.signal_wifi_4_bar_rounded,
  >= 50 => Icons.network_wifi_3_bar_rounded,
  >= 25 => Icons.network_wifi_2_bar_rounded,
  _ => Icons.network_wifi_1_bar_rounded,
};

/// The networks around, one per name: the connected one, then the saved
/// ones, then the strongest.
List<WifiNetwork> qsWifiNetworks(NetworkSnapshot wifi) {
  final best = <String, WifiNetwork>{};
  for (final n in wifi.networks) {
    if (n.ssid.trim().isEmpty || !n.supported) continue;
    final old = best[n.ssid];
    if (old == null ||
        n.connected ||
        (!old.connected && n.strength > old.strength)) {
      best[n.ssid] = n;
    }
  }
  return best.values.toList()..sort((a, b) {
    if (a.connected != b.connected) return a.connected ? -1 : 1;
    if (a.saved != b.saved) return a.saved ? -1 : 1;
    return b.strength.compareTo(a.strength);
  });
}

bool qsWifiNeedsPassword(WifiNetwork network) =>
    !network.saved &&
    network.security != WifiSecurity.open &&
    network.security != WifiSecurity.owe;

IconData qsBluetoothDeviceIcon(String kind) => switch (kind) {
  final k when k.contains('audio') || k.contains('headset') =>
    Icons.headphones_rounded,
  final k when k.contains('phone') => Icons.smartphone_rounded,
  final k when k.contains('keyboard') => Icons.keyboard_rounded,
  final k when k.contains('mouse') => Icons.mouse_rounded,
  final k when k.contains('computer') => Icons.computer_rounded,
  final k when k.contains('game') => Icons.sports_esports_rounded,
  _ => Icons.bluetooth_rounded,
};
