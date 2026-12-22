import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../preferences_model.dart';
import 'qs_catalog.dart';
import 'qs_page.dart';
import 'qs_plugin_cards.dart';

/// The settings behind a tile's name.
class QsTilePage extends ConsumerStatefulWidget {
  const QsTilePage({
    required this.id,
    required this.onBack,
    required this.onClose,
    super.key,
  });

  final String id;
  final VoidCallback onBack;

  /// Closes the whole panel.
  final VoidCallback onClose;

  @override
  ConsumerState<QsTilePage> createState() => _QsTilePageState();
}

class _QsTilePageState extends ConsumerState<QsTilePage> {
  @override
  Widget build(BuildContext context) => switch (widget.id) {
    DenialQuickTiles.mobileData => _mobileData(),
    DenialQuickTiles.powerProfile => _power(),
    DenialQuickTiles.dnd => _doNotDisturb(),
    DenialQuickTiles.autoRotate => _autoRotate(),
    DenialQuickTiles.screenRecording => _recording(),
    DenialQuickTiles.airplaneMode => _airplane(),
    DenialQuickTiles.flashlight => _flashlight(),
    _ => _fromPlugin(),
  };

  Widget _page({required String title, required List<Widget> children}) =>
      QsPage(title: title, onBack: widget.onBack, children: children);

  /// A plugin's tile has no settings to show, so its page is a big switch
  /// with all it says about itself. Its card is there in full size.
  Widget _fromPlugin() {
    final tile = watchQsTiles(
      context,
      ref,
    ).where((tile) => tile.id == widget.id).firstOrNull;
    if (tile == null) {
      return _page(
        title: '',
        children: const [QsPageNote('This is not available any more')],
      );
    }
    if (tile.card case final card?) {
      return _page(
        title: tile.label,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: QsCardContent(card: card),
          ),
        ],
      );
    }
    return _page(
      title: tile.label,
      children: [
        QsPageSwitch(
          title: 'Use ${tile.label}',
          note: tile.busy
              ? 'Working…'
              : tile.subtitle.isEmpty
              ? null
              : tile.subtitle,
          value: tile.on,
          onChanged: tile.enabled && !tile.busy ? (_) => tile.onTap() : null,
        ),
      ],
    );
  }

  Widget _mobileData() {
    final l10n = context.l10n;
    final state =
        ref.watch(mobileNetworkProvider).value ?? const MobileNetworkSnapshot();
    final airplane = ref.watch(airplaneModeProvider);
    final change = ref.watch(qsMobileDataSwitchProvider);
    return _page(
      title: l10n.mobileData,
      children: [
        QsPageSwitch(
          title: 'Use mobile data',
          note: change.failed ? l10n.mobileChangeFailed : null,
          value: state.enabled && state.radioPowered,
          onChanged: state.canToggle && !change.busy
              ? (value) => unawaited(
                  ref.read(qsMobileDataSwitchProvider.notifier).set(value),
                )
              : null,
        ),
        if (state.registered) ...[
          const SizedBox(height: 10),
          QsPageHero(
            value: state.operatorName.isEmpty
                ? l10n.mobileConnected
                : state.operatorName,
            note: state.connected ? 'Connected' : 'Data is not in use',
            trailing: QsPageSignal(strength: state.strength),
          ),
          QsPageFacts([
            ('Signal', '${state.strength}%'),
            if (state.technology.isNotEmpty) ('Network', state.technology),
          ]),
        ] else
          QsPageRow(
            icon: Icons.signal_cellular_off_rounded,
            title: state.modemPath == null
                ? l10n.mobileUnavailable
                : state.locked
                ? l10n.simLocked
                : l10n.mobileDisconnected,
          ),
        const QsPageSection('More'),
        QsPageRow(
          icon: Icons.airplanemode_active_rounded,
          title: 'Airplane mode',
          value: airplane.enabled,
          onTap: airplane.busy
              ? null
              : () => unawaited(
                  ref
                      .read(airplaneModeProvider.notifier)
                      .setEnabled(!airplane.enabled),
                ),
        ),
      ],
    );
  }

  Widget _power() {
    final power = ref.watch(qsPowerProfileProvider);
    final hasBattery = ref.watch(
      batteryProvider.select((battery) => battery.capacity != null),
    );
    final upower = ref.watch(upowerProvider);
    final battery = upower.snapshot?.batteries.firstOrNull;
    final charge = battery?.percentage;
    final limit = battery?.chargeEndThreshold;
    String number(double value) => value.toStringAsFixed(1);
    final facts = [
      if (battery?.energyRate case final rate? when rate > 0.05)
        (
          battery!.state == UPowerBatteryState.charging
              ? 'Charging at'
              : 'Using now',
          '${number(rate)} W',
        ),
      if (battery?.temperature case final heat? when heat > 0)
        ('Temperature', '${heat.round()} °C'),
      if (battery?.healthPercentage case final health? when health > 0)
        ('Battery health', '${health.round()}%'),
      if (battery?.chargeCycles case final cycles? when cycles > 0)
        ('Charge cycles', '$cycles'),
    ];
    return _page(
      title: 'Power',
      children: [
        if (battery != null && charge != null) ...[
          QsPageHero(value: '${charge.round()}%', note: qsBatteryNote(battery)),
          QsPageLevel(level: charge / 100),
          if (facts.isNotEmpty) QsPageFacts(facts),
        ],
        const QsPageSection('Power mode'),
        for (final choice in power?.available ?? const <String>[])
          QsPageRow(
            icon: qsPowerIcon(choice, hasBattery: hasBattery),
            title: qsPowerLabel(choice, context.l10n, hasBattery: hasBattery),
            subtitle: switch (choice) {
              PowerProfile.powerSave =>
                hasBattery ? 'Slower, lasts longer' : 'Slower, uses less power',
              PowerProfile.performance => 'Faster, uses more power',
              _ => 'For everyday use',
            },
            selected: choice == power!.active,
            onTap: () => unawaited(
              ref.read(qsPowerProfileProvider.notifier).select(choice),
            ),
          ),
        if (battery != null && battery.chargeThresholdSupported) ...[
          const QsPageSection('Battery care'),
          QsPageRow(
            icon: Icons.battery_saver_rounded,
            title: 'Limit charging',
            subtitle: limit != null && limit < 100
                ? 'Stops at $limit% so the battery ages slower'
                : 'So the battery ages slower',
            value: battery.chargeThresholdEnabled,
            onTap: upower.changingThresholds.contains(battery.objectPath)
                ? null
                : () => unawaited(
                    ref
                        .read(upowerProvider.notifier)
                        .setChargeThresholdEnabled(
                          battery,
                          !battery.chargeThresholdEnabled,
                        ),
                  ),
          ),
        ],
        ..._screenOff(),
      ],
    );
  }

  /// How long the screen stays on by itself. Left out when a battery-only
  /// time overrides the one this sets.
  List<Widget> _screenOff() {
    final power = ref.watch(shellSettingsProvider.select((s) => s.power));
    if (power.onBattery.idleDpmsTimeoutSeconds != null ||
        power.onBattery.idleDpmsEnabled != null) {
      return const [];
    }
    final settings = ref.read(shellSettingsProvider.notifier);
    final seconds = power.idleDpmsTimeoutSeconds;
    return [
      // A time set in Settings may be none of these, so say it.
      QsPageSection(
        const [30, 60, 120, 300, 600].contains(seconds) ||
                !power.idleDpmsEnabled
            ? 'Turn the screen off after'
            : 'Turn the screen off after ${seconds < 60 ? '$seconds s' : '${(seconds / 60).round()} min'}',
      ),
      QsPagePick<int>(
        choices: const [
          (30, '30 s'),
          (60, '1 min'),
          (120, '2 min'),
          (300, '5 min'),
          (600, '10 min'),
          (0, 'Never'),
        ],
        value: power.idleDpmsEnabled ? power.idleDpmsTimeoutSeconds : 0,
        onChanged: _settingsReady
            ? (seconds) {
                if (seconds > 0) settings.setIdleDpmsTimeoutSeconds(seconds);
                settings.setIdleDpmsEnabled(seconds > 0);
              }
            : null,
      ),
    ];
  }

  String _clock(DateTime time) {
    final minute = time.minute.toString().padLeft(2, '0');
    final full = ref.watch(
      shellSettingsProvider.select((s) => s.localization.twentyFourHourClock),
    );
    if (full) return '${time.hour.toString().padLeft(2, '0')}:$minute';
    final hour = (time.hour + 11) % 12 + 1;
    return '$hour:$minute ${time.hour < 12 ? 'AM' : 'PM'}';
  }

  bool get _settingsReady => ref.watch(
    shellSettingsSyncStatusProvider.select(
      (status) => status.phase == ShellSettingsSyncPhase.ready,
    ),
  );

  Widget _doNotDisturb() {
    final on = ref.watch(
      desktopNotificationsProvider.select((state) => state.doNotDisturb),
    );
    final ready = _settingsReady;
    final (notifications, sound) = ref.watch(
      shellSettingsProvider.select((s) => (s.notifications, s.sound)),
    );
    final settings = ref.read(shellSettingsProvider.notifier);
    final previews = notifications.lockPreview == NotificationPreviewMode.full;
    final timer = ref.watch(quietTimerProvider);
    final quiet = ref.read(quietTimerProvider.notifier);
    return _page(
      title: 'Do not disturb',
      children: [
        QsPageSwitch(
          title: 'Use do not disturb',
          note: !on
              ? 'Only urgent notifications pop up'
              : timer == null
              ? 'On until you turn it off'
              : 'Until ${_clock(timer.until)}',
          value: on,
          onChanged: ready
              ? ref.read(desktopNotificationsProvider.notifier).setDoNotDisturb
              : null,
        ),
        const QsPageSection('For how long'),
        QsPagePick<int>(
          choices: const [
            (30, '30 min'),
            (60, '1 hour'),
            (120, '2 hours'),
            (480, '8 hours'),
            (0, 'Always'),
          ],
          value: on ? timer?.minutes ?? 0 : null,
          onChanged: ready ? quiet.start : null,
        ),
        const QsPageSection('Notifications'),
        QsPageRow(
          icon: Icons.lock_outline_rounded,
          title: 'Previews on lock screen',
          subtitle: previews
              ? 'Shows what they say'
              : 'Shows only which app they are from',
          value: previews,
          onTap: ready
              ? () => settings.setLockPreview(
                  previews
                      ? NotificationPreviewMode.hidden
                      : NotificationPreviewMode.full,
                )
              : null,
        ),
        QsPageRow(
          icon: Icons.light_mode_outlined,
          title: 'Wake the screen',
          subtitle: 'When a notification comes in',
          value: notifications.wakeScreen,
          onTap: ready
              ? () => settings.setWakeScreen(!notifications.wakeScreen)
              : null,
        ),
        const QsPageSection('Vibration'),
        QsPageRow(
          icon: Icons.vibration_rounded,
          title: 'Vibrate',
          value: sound.vibration,
          onTap: ready ? () => settings.setVibration(!sound.vibration) : null,
        ),
        if (sound.vibration && ready)
          QsPageSlider(
            label: 'Vibration strength',
            icon: Icons.graphic_eq_rounded,
            value: _vibration ?? sound.vibrationStrength,
            onChanged: (value) => setState(() => _vibration = value),
            onChangeEnd: (value) {
              settings.setVibrationStrength(value);
              setState(() => _vibration = null);
            },
          ),
      ],
    );
  }

  /// The strength being dragged to; saved when let go.
  double? _vibration;

  Widget _autoRotate() {
    final state = ref.watch(rotationLockProvider);
    final toggle = state.supported && !state.busy
        ? () => unawaited(ref.read(rotationLockProvider.notifier).toggle())
        : null;
    return _page(
      title: context.l10n.quickSettingsAutoRotate,
      children: [
        if (state.error != null) QsPageSection(context.l10n.commonError),
        QsPageRow(
          icon: Icons.screen_rotation_rounded,
          title: 'Turn with the device',
          subtitle: 'The screen follows how you hold it',
          selected: !state.locked,
          onTap: state.locked ? toggle : () {},
        ),
        QsPageRow(
          icon: Icons.screen_lock_rotation_rounded,
          title: 'Keep it this way',
          subtitle: 'The screen stays the way it is now',
          selected: state.locked,
          onTap: state.locked ? () {} : toggle,
        ),
        ..._screenOff(),
      ],
    );
  }

  Widget _recording() {
    final state = ref.watch(screenRecordingProvider);
    final quiet = ref.watch(
      desktopNotificationsProvider.select((state) => state.doNotDisturb),
    );
    final sound = ref.watch(shellSettingsProvider.select((s) => s.power));
    return _page(
      title: context.l10n.quickSettingsScreenRecording,
      children: [
        QsPageSwitch(
          title: state.recording ? 'Recording now' : 'Record the screen',
          note: state.recording
              ? 'Turn this off to finish the video'
              : 'Everything on it, until you turn this off',
          value: state.recording,
          onChanged: state.available && !state.busy
              ? (_) {
                  ref.read(screenRecordingProvider.notifier).toggle();
                  // It would be the first thing in the video.
                  if (!state.recording) widget.onClose();
                }
              : null,
        ),
        const QsPageSection('While recording'),
        QsPageRow(
          icon: Icons.do_not_disturb_on_rounded,
          title: 'Keep notifications out',
          subtitle: 'Turns on Do not disturb',
          value: quiet,
          onTap: _settingsReady
              ? () => ref
                    .read(desktopNotificationsProvider.notifier)
                    .setDoNotDisturb(!quiet)
              : null,
        ),
        if (sound.idleDpmsEnabled) ..._screenOff(),
      ],
    );
  }

  Widget _airplane() {
    final l10n = context.l10n;
    final state = ref.watch(airplaneModeProvider);
    final wifi = ref.watch(networkConnectivityProvider);
    final bluetooth = ref.watch(bluetoothProvider);
    final network = wifi.snapshot;
    final mobile =
        ref.watch(mobileNetworkProvider).value ?? const MobileNetworkSnapshot();
    return _page(
      title: 'Airplane mode',
      children: [
        QsPageSwitch(
          title: 'Use airplane mode',
          note: state.enabled
              ? 'You can turn Wi-Fi and Bluetooth back on'
              : 'Turns off everything below',
          value: state.enabled,
          onChanged: state.busy
              ? null
              : (value) => unawaited(
                  ref.read(airplaneModeProvider.notifier).setEnabled(value),
                ),
        ),
        if (network.wifiDeviceAvailable ||
            bluetooth.available ||
            mobile.modemPath != null)
          const QsPageSection('Connections'),
        if (network.wifiDeviceAvailable)
          QsPageRow(
            icon: Icons.wifi_rounded,
            title: l10n.commonWifi,
            subtitle: network.wirelessEnabled
                ? network.connectedNetwork?.ssid ?? l10n.commonNotConnected
                : l10n.commonOff,
            value: network.wirelessEnabled,
            onTap:
                !wifi.radioChanging &&
                    network.wirelessHardwareEnabled &&
                    network.radioPermission != NetworkPermission.denied
                ? ref.read(networkConnectivityProvider.notifier).toggleWireless
                : null,
          ),
        if (bluetooth.available)
          QsPageRow(
            icon: Icons.bluetooth_rounded,
            title: l10n.commonBluetooth,
            subtitle: _onOff(bluetooth.powered),
            value: bluetooth.powered,
            onTap: !qsBluetoothCanToggle(bluetooth)
                ? null
                : ref.read(bluetoothProvider.notifier).togglePower,
          ),
        if (mobile.modemPath != null)
          QsPageRow(
            icon: Icons.signal_cellular_alt_rounded,
            title: l10n.mobileData,
            subtitle: mobile.registered
                ? mobile.operatorName
                : l10n.mobileDisconnected,
            value: mobile.enabled && mobile.radioPowered,
            onTap:
                mobile.canToggle &&
                    !ref.watch(qsMobileDataSwitchProvider).busy &&
                    !state.enabled
                ? () => unawaited(
                    ref
                        .read(qsMobileDataSwitchProvider.notifier)
                        .set(!mobile.enabled),
                  )
                : null,
          ),
      ],
    );
  }

  Widget _flashlight() {
    final state = ref.watch(flashlightProvider);
    final controller = ref.read(flashlightProvider.notifier);
    final level = state.on ? state.level : 0.0;
    void set(double value) {
      controller.setLevel(value);
      controller.commitLevel(value);
    }

    return _page(
      title: 'Flashlight',
      children: [
        QsPageSwitch(
          title: 'Use flashlight',
          value: state.on,
          onChanged: state.available ? controller.setOn : null,
        ),
        const SizedBox(height: 10),
        QsPageHero(
          value: state.on ? '${(level * 100).round()}%' : 'Off',
          note: 'Strength',
        ),
        QsPageSlider(
          label: 'Flashlight strength',
          icon: Icons.flashlight_on_rounded,
          value: level,
          onChanged: controller.setLevel,
          onChangeEnd: controller.commitLevel,
        ),
        QsPagePick<double>(
          choices: const [
            (0.1, 'Night'),
            (0.4, 'Low'),
            (0.7, 'Medium'),
            (1, 'Full'),
          ],
          value: (level * 100).round() / 100,
          onChanged: state.available ? set : null,
        ),
      ],
    );
  }

  String _onOff(bool on) => on ? context.l10n.commonOn : context.l10n.commonOff;
}

typedef QuietTimer = ({int minutes, DateTime until});

/// Turns Do not disturb off again after a while. It does not outlive the
/// shell: after a restart Do not disturb stays on until turned off by hand.
final quietTimerProvider = NotifierProvider<QuietTimerController, QuietTimer?>(
  QuietTimerController.new,
);

class QuietTimerController extends Notifier<QuietTimer?> {
  Timer? _timer;

  @override
  QuietTimer? build() {
    ref.onDispose(() => _timer?.cancel());
    ref.listen(desktopNotificationsProvider.select((s) => s.doNotDisturb), (
      _,
      on,
    ) {
      if (!on) _clear();
    });
    return null;
  }

  /// Turns Do not disturb on for [minutes], or for good with 0.
  void start(int minutes) {
    _clear();
    final notifications = ref.read(desktopNotificationsProvider.notifier);
    notifications.setDoNotDisturb(true);
    if (minutes <= 0) return;
    final length = Duration(minutes: minutes);
    state = (minutes: minutes, until: DateTime.now().add(length));
    _timer = Timer(length, () => notifications.setDoNotDisturb(false));
  }

  void _clear() {
    _timer?.cancel();
    _timer = null;
    if (state != null) state = null;
  }
}
