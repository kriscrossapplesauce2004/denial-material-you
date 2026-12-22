import 'dart:async';

import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/dashboard.dart'
    show ShellDashboardCard, ShellQuickTile;
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/popups.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';

import '../../desktop/settings_application.dart';
import '../../state/desk_session.dart';
import '../../state/quick_settings.dart';
import '../../state/reference_shell_controller.dart';
import '../../state/reference_shell_presentation.dart';
import '../../state/reference_shell_profile.dart';
import '../connectivity/mobile_connection_dialog.dart';
import '../desk/monitor_page.dart';
import '../google/google_slider.dart';
import 'plugin_card_tile.dart';
import 'quick_settings_tiles.dart';
import 'shade_page.dart';
import 'shade_reference_geometry.dart';

/// The settings behind a tile's name. As on a Googlebook, the tile's icon
/// switches it and its name opens this.
enum QuickTileDetail {
  mobileData,
  power,
  doNotDisturb,
  autoRotate,
  recording,
  desktopMode,
  airplane,
  flashlight;

  void show(WidgetRef ref) => ref
      .read(shellPopupControllerProvider.notifier)
      .show(
        keyName: 'quick-tile-$name',
        debugLabel: 'Quick settings $name',
        barrierColor: shadePageBarrier,
        builder: (_, handle) =>
            QuickTileDetailSurface(detail: this, onClose: handle.close),
      );
}

class QuickTileDetailSurface extends ConsumerStatefulWidget {
  const QuickTileDetailSurface({
    required this.detail,
    required this.onClose,
    super.key,
  });

  final QuickTileDetail detail;
  final VoidCallback onClose;

  @override
  ConsumerState<QuickTileDetailSurface> createState() =>
      _QuickTileDetailSurfaceState();
}

class _QuickTileDetailSurfaceState
    extends ConsumerState<QuickTileDetailSurface> {
  bool _switchingData = false;
  bool _dataFailed = false;

  /// The monitor this page is about.
  DeskMonitor? _desk;
  bool _deskGone = false;

  Future<void> _setMobileData(bool enabled) async {
    setState(() {
      _switchingData = true;
      _dataFailed = false;
    });
    var failed = false;
    try {
      await ref.read(mobileNetworkServiceProvider).setEnabled(enabled);
    } on Object {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _switchingData = false;
        _dataFailed = failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) => switch (widget.detail) {
    QuickTileDetail.mobileData => _mobileData(),
    QuickTileDetail.power => _power(),
    QuickTileDetail.doNotDisturb => _doNotDisturb(),
    QuickTileDetail.autoRotate => _autoRotate(),
    QuickTileDetail.recording => _recording(),
    QuickTileDetail.desktopMode => _desktopMode(),
    QuickTileDetail.airplane => _airplane(),
    QuickTileDetail.flashlight => _flashlight(),
  };

  Widget _page({
    required String title,
    required List<Widget> children,
    String? settings,
  }) => _Page(
    title: title,
    onBack: widget.onClose,
    onSettings: settings == null ? null : () => _openSettings(settings),
    children: children,
  );

  Widget _mobileData() {
    final l10n = context.l10n;
    final state =
        ref.watch(mobileNetworkProvider).value ?? const MobileNetworkSnapshot();
    final airplane = ref.watch(airplaneModeProvider);
    return _page(
      title: l10n.mobileData,
      settings: 'mobile',
      children: [
        ShadePageSwitch(
          title: 'Use mobile data',
          note: _dataFailed ? l10n.mobileChangeFailed : null,
          value: state.enabled && state.radioPowered,
          onChanged: state.canToggle && !_switchingData
              ? (value) => unawaited(_setMobileData(value))
              : null,
        ),
        if (state.registered) ...[
          const SizedBox(height: 10),
          ShadePageHero(
            value: state.operatorName.isEmpty
                ? l10n.mobileConnected
                : state.operatorName,
            note: state.connected ? 'Connected' : 'Data is not in use',
            trailing: ShadePageSignal(strength: state.strength),
          ),
          ShadePageFacts([
            ('Signal', '${state.strength}%'),
            if (state.technology.isNotEmpty) ('Network', state.technology),
          ]),
        ] else
          ShadePageRow(
            icon: Icons.signal_cellular_off_rounded,
            title: state.modemPath == null
                ? l10n.mobileUnavailable
                : state.locked
                ? l10n.simLocked
                : l10n.mobileDisconnected,
          ),
        const ShadePageSection('More'),
        ShadePageRow(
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
    final (profile, profiles) = ref.watch(
      quickSettingsProvider.select((state) => (state.profile, state.profiles)),
    );
    final controller = ref.read(quickSettingsProvider.notifier);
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
      settings: 'power',
      children: [
        if (battery != null && charge != null) ...[
          ShadePageHero(
            value: '${charge.round()}%',
            note: quickBatteryNote(battery),
          ),
          ShadePageLevel(
            level: charge / 100,
            mark: battery.chargeThresholdEnabled && limit != null
                ? limit / 100
                : null,
          ),
          if (facts.isNotEmpty) ShadePageFacts(facts),
        ],
        const ShadePageSection('Power mode'),
        for (final choice in profiles)
          ShadePageRow(
            icon: quickSettingsProfileIcon(choice),
            title: quickSettingsProfileLabel(choice, context.l10n),
            subtitle: switch (choice) {
              PowerProfile.powerSave => 'Slower, lasts longer',
              PowerProfile.performance => 'Faster, uses more battery',
              _ => 'For everyday use',
            },
            selected: choice == profile,
            onTap: () => controller.selectProfile(choice),
          ),
        if (battery != null && battery.chargeThresholdSupported) ...[
          const ShadePageSection('Battery care'),
          ShadePageRow(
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
      ShadePageSection(
        const [30, 60, 120, 300, 600].contains(seconds) ||
                !power.idleDpmsEnabled
            ? 'Turn the screen off after'
            : 'Turn the screen off after ${seconds < 60 ? '$seconds s' : '${(seconds / 60).round()} min'}',
      ),
      ShadePagePick<int>(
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
      title: 'Do Not Disturb',
      settings: 'notifications',
      children: [
        ShadePageSwitch(
          title: 'Use Do Not Disturb',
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
        const ShadePageSection('For how long'),
        ShadePagePick<int>(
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
        const ShadePageSection('Notifications'),
        ShadePageRow(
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
        ShadePageRow(
          icon: Icons.light_mode_outlined,
          title: 'Wake the screen',
          subtitle: 'When a notification comes in',
          value: notifications.wakeScreen,
          onTap: ready
              ? () => settings.setWakeScreen(!notifications.wakeScreen)
              : null,
        ),
        const ShadePageSection('Vibration'),
        ShadePageRow(
          icon: Icons.vibration_rounded,
          title: 'Vibrate',
          value: sound.vibration,
          onTap: ready ? () => settings.setVibration(!sound.vibration) : null,
        ),
        if (sound.vibration)
          _slider(
            label: 'Vibration strength',
            icon: Icons.graphic_eq_rounded,
            value: _vibration ?? sound.vibrationStrength,
            onChanged: ready
                ? (value) => setState(() => _vibration = value)
                : null,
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

  Widget _slider({
    required String label,
    required IconData icon,
    required double? value,
    required ValueChanged<double>? onChanged,
    required ValueChanged<double> onChangeEnd,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
    child: SizedBox(
      height: 48,
      child: Semantics(
        label: label,
        child: IgnorePointer(
          ignoring: onChanged == null,
          child: GoogleSlider(
            icon: icon,
            iconAtEnd: true,
            iconSize: 20 * ShadeReferenceGeometry.inverseScaleOf(context),
            value: value,
            onChanged: onChanged ?? (_) {},
            onChangeEnd: onChangeEnd,
          ),
        ),
      ),
    ),
  );

  Widget _autoRotate() {
    final state = ref.watch(rotationLockProvider);
    final toggle = state.supported && !state.busy
        ? () => unawaited(ref.read(rotationLockProvider.notifier).toggle())
        : null;
    return _page(
      title: context.l10n.quickSettingsAutoRotate,
      settings: 'display',
      children: [
        if (state.error != null) ShadePageSection(context.l10n.commonError),
        ShadePageRow(
          icon: Icons.screen_rotation_rounded,
          title: 'Turn with the device',
          subtitle: 'The screen follows how you hold it',
          selected: !state.locked,
          onTap: state.locked ? toggle : () {},
        ),
        ShadePageRow(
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
        ShadePageSwitch(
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
        const ShadePageSection('While recording'),
        ShadePageRow(
          icon: Icons.do_not_disturb_on_rounded,
          title: 'Keep notifications out',
          subtitle: 'Turns on Do Not Disturb',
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

  Widget _desktopMode() {
    final desktop =
        ref.watch(referenceShellPresentationProvider) ==
        ReferenceShellProfile.desktop;
    void change() {
      widget.onClose();
      ref.read(referenceShellProvider.notifier).closeQuickSettings();
      ref.read(referenceShellPresentationProvider.notifier).toggle();
    }

    final present = ref.watch(
      deskSessionProvider.select((session) => session.monitor ?? session.off),
    );
    // Its page goes with the monitor, as it was: it must not turn into
    // another page on the way out.
    if (present == null && _desk != null && !_deskGone) {
      _deskGone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onClose();
      });
    }
    final desk = _desk = _deskGone ? _desk : present;
    if (desk != null) {
      return _page(
        title: desk.name ?? 'Monitor',
        settings: 'display',
        children: [
          MonitorPageBody(
            onClose: () {
              widget.onClose();
              ref.read(referenceShellProvider.notifier).closeQuickSettings();
            },
          ),
        ],
      );
    }

    return _page(
      title: context.l10n.shellPresentationDesktop,
      settings: 'display',
      children: [
        ShadePageRow(
          icon: Icons.smartphone_rounded,
          title: 'Phone',
          subtitle: 'One app at a time, with gestures',
          selected: !desktop,
          onTap: desktop ? change : () {},
        ),
        ShadePageRow(
          icon: Icons.desktop_windows_rounded,
          title: 'Desktop',
          subtitle: 'Windows, a taskbar and a pointer',
          selected: desktop,
          onTap: desktop ? () {} : change,
        ),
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
      settings: 'wifi',
      children: [
        ShadePageSwitch(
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
          const ShadePageSection('Connections'),
        if (network.wifiDeviceAvailable)
          ShadePageRow(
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
          ShadePageRow(
            icon: Icons.bluetooth_rounded,
            title: l10n.commonBluetooth,
            subtitle: _onOff(bluetooth.powered),
            value: bluetooth.powered,
            onTap: bluetooth.powerChanging
                ? null
                : ref.read(bluetoothProvider.notifier).togglePower,
          ),
        if (mobile.modemPath != null)
          ShadePageRow(
            icon: Icons.signal_cellular_alt_rounded,
            title: l10n.mobileData,
            subtitle: mobile.registered
                ? mobile.operatorName
                : l10n.mobileDisconnected,
            value: mobile.enabled && mobile.radioPowered,
            onTap: mobile.canToggle && !_switchingData && !state.enabled
                ? () => unawaited(_setMobileData(!mobile.enabled))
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
        ShadePageSwitch(
          title: 'Use flashlight',
          value: state.on,
          onChanged: state.available ? controller.setOn : null,
        ),
        const SizedBox(height: 10),
        ShadePageHero(
          value: state.on ? '${(level * 100).round()}%' : 'Off',
          note: 'Strength',
        ),
        _slider(
          label: 'Flashlight strength',
          icon: Icons.flashlight_on_rounded,
          value: state.available ? level : null,
          onChanged: state.available ? controller.setLevel : null,
          onChangeEnd: controller.commitLevel,
        ),
        ShadePagePick<double>(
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

  void _openSettings(String page) {
    widget.onClose();
    openDenialSettingsPage(ref, page);
  }
}

/// What the battery is doing and for how long still.
String quickBatteryNote(UPowerBattery battery) {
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

/// The page behind a plugin's tile. A plugin gives its tile no settings, so
/// this is a big switch with all the tile says about itself.
class PluginTilePage extends ConsumerWidget {
  const PluginTilePage({required this.tile, required this.onClose, super.key});

  static void show(WidgetRef ref, ShellQuickTile tile) => ref
      .read(shellPopupControllerProvider.notifier)
      .show(
        keyName: 'quick-tile-plugin',
        debugLabel: 'Quick settings ${tile.id}',
        barrierColor: shadePageBarrier,
        builder: (_, handle) =>
            PluginTilePage(tile: tile, onClose: handle.close),
      );

  final ShellQuickTile tile;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = tile.watch(context, ref);
    return _Page(
      title: state?.title ?? '',
      onBack: onClose,
      onSettings: null,
      children: [
        if (state == null)
          const ShadePageSection('This is not available any more')
        else
          ShadePageSwitch(
            title: 'Use ${state.title}',
            note: state.subtitle,
            value: state.active,
            onChanged: state.enabled && !state.busy
                ? (_) => tile.activate(ref)
                : null,
          ),
      ],
    );
  }
}

/// A plugin's dashboard card in full size.
class PluginCardPage extends StatelessWidget {
  const PluginCardPage({required this.card, required this.onClose, super.key});

  static void show(WidgetRef ref, ShellDashboardCard card) => ref
      .read(shellPopupControllerProvider.notifier)
      .show(
        keyName: 'quick-tile-plugin-card',
        debugLabel: 'Dashboard card ${card.id}',
        barrierColor: shadePageBarrier,
        builder: (_, handle) =>
            PluginCardPage(card: card, onClose: handle.close),
      );

  final ShellDashboardCard card;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => _Page(
    title: pluginCardLabel(card.id),
    onBack: onClose,
    onSettings: null,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: PluginCardContent(card: card),
      ),
    ],
  );
}

class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.onBack,
    required this.onSettings,
    required this.children,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback? onSettings;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ShadeDialogFrame(
    height: null,
    builder: (context, constraints) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShadePageHeader(title: title, onBack: onBack, onSettings: onSettings),
        Flexible(
          child: SingleChildScrollView(
            primary: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ],
    ),
  );
}

typedef QuietTimer = ({int minutes, DateTime until});

/// Turns Do Not Disturb off again after a while. It does not outlive the
/// shell: after a restart Do Not Disturb stays on until turned off by hand.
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

  /// Turns Do Not Disturb on for [minutes], or for good with 0.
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
