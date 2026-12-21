import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show
        ButtonM3E,
        ButtonM3ESize,
        ButtonM3EStyle,
        IconButtonM3E,
        IconButtonM3ESize,
        IconButtonM3EVariant;

import '../color/theme.dart';
import '../widgets/flyout.dart';
import '../widgets/liquid_slider.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../preferences_model.dart';
import 'qs_catalog.dart';
import 'qs_hero.dart' show qsSliderColors;
import 'qs_math.dart';

// ---------------------------------------------------------------------------
// Inline SpringHeight Power Bar (expanded from the header Power button).

/// The power button in the Quick Settings header and its menu: Lock, Sleep,
/// Sign out, Restart, Shut down. Actions that end the session take a second
/// click on the same row, which turns red and says so; the menu stays open
/// for it.
class QsPowerMenuButton extends ConsumerStatefulWidget {
  const QsPowerMenuButton({required this.handle, super.key});

  final FlyoutHandle handle;

  @override
  ConsumerState<QsPowerMenuButton> createState() => _QsPowerMenuButtonState();
}

class _QsPowerMenuButtonState extends ConsumerState<QsPowerMenuButton> {
  final _menu = MenuController();
  QsPowerChoice? _armed;

  static SessionPowerAction _sdkAction(QsPowerChoice choice) =>
      switch (choice) {
        QsPowerChoice.lock => SessionPowerAction.lock,
        QsPowerChoice.logout => SessionPowerAction.logout,
        QsPowerChoice.suspend => SessionPowerAction.suspend,
        QsPowerChoice.reboot => SessionPowerAction.reboot,
        QsPowerChoice.powerOff => SessionPowerAction.powerOff,
      };

  static IconData _iconFor(QsPowerChoice choice) => switch (choice) {
    QsPowerChoice.lock => Icons.lock_outline_rounded,
    QsPowerChoice.logout => Icons.logout_rounded,
    QsPowerChoice.suspend => Icons.bedtime_outlined,
    QsPowerChoice.reboot => Icons.restart_alt_rounded,
    QsPowerChoice.powerOff => Icons.power_settings_new_rounded,
  };

  bool _needsConfirm(QsPowerChoice choice) =>
      choice.alwaysConfirm || _sdkAction(choice).requiresConfirmation;

  void _run(QsPowerChoice choice, SessionPowerState state) {
    final action = _sdkAction(choice);
    if (!state.availabilityFor(action).enabled) return;
    final controller = ref.read(sessionPowerProvider.notifier);
    if (_needsConfirm(choice) && _armed != choice) {
      setState(() => _armed = choice);
      return;
    }
    _menu.close();
    widget.handle.close();
    unawaited(() async {
      await controller.request(action);
      if (ref.read(sessionPowerProvider).confirmationAction == action) {
        await controller.confirm();
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionPowerProvider);
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;

    return ShellMenuAnchor(
      controller: _menu,
      debugLabel: 'Power menu',
      alignmentOffset: const Offset(0, 6),
      onClose: () {
        if (_armed != null) setState(() => _armed = null);
      },
      menuChildren: [
        for (final choice in QsPowerChoice.values) ...[
          if (choice == QsPowerChoice.logout) const Divider(),
          Builder(
            builder: (context) {
              final armed = _armed == choice;
              final enabled =
                  !state.busy &&
                  state.availabilityFor(_sdkAction(choice)).enabled;
              return MenuItemButton(
                closeOnActivate: false,
                leadingIcon: Icon(_iconFor(choice)),
                style: armed
                    ? MenuItemButton.styleFrom(
                        backgroundColor: scheme.errorContainer,
                        foregroundColor: scheme.onErrorContainer,
                        iconColor: scheme.onErrorContainer,
                      )
                    : null,
                onPressed: enabled ? () => _run(choice, state) : null,
                child: Text(
                  armed ? '${choice.label}: click again' : choice.label,
                ),
              );
            },
          ),
        ],
        if (state.error case final error?)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Text(
                error,
                style: TextStyle(color: scheme.error, fontSize: 13),
              ),
            ),
          ),
      ],
      builder: (context, menu, _) {
        final open = menu.isOpen;
        return Semantics(
          button: true,
          expanded: open,
          label: 'Power menu',
          child: Tooltip(
            message: 'Power',
            child: Material(
              color: open ? sys.controlOn : Colors.transparent,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => open ? menu.close() : menu.open(),
                hoverColor: sys.onPanel.withValues(alpha: 0.08),
                child: SizedBox(
                  height: QsLayoutMetrics.headerHeight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.power_settings_new_rounded,
                          size: 22,
                          color: open ? sys.onControlOn : sys.onPanel,
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          open
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: open ? sys.onControlOn : sys.onPanel,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Pushed Detail Pages (Wi-Fi, Bluetooth, Sound output).

class _DetailPage extends StatelessWidget {
  const _DetailPage({
    required this.title,
    required this.onBack,
    required this.children,
    this.toggle,
    this.action,
    this.error,
  });

  final String title;
  final VoidCallback onBack;
  final List<Widget> children;
  final (bool, ValueChanged<bool>?)? toggle;
  final Widget? action;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 38,
            child: Row(
              children: [
                Squash(
                  child: IconButtonM3E(
                    tooltip: 'Back',
                    variant: IconButtonM3EVariant.standard,
                    size: IconButtonM3ESize.xs,
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back_rounded, size: 19),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
                ?action,
                if (toggle case (final value, final onChanged)) ...[
                  const SizedBox(width: 4),
                  Switch(value: value, onChanged: onChanged),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Divider(height: 1, color: scheme.onSurface.withValues(alpha: 0.08)),
          const SizedBox(height: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 380),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: children,
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
              child: Text(
                error!,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

ListTileThemeData _detailRowTheme(ColorScheme scheme) => ListTileThemeData(
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  selectedTileColor: scheme.primary.withValues(
    alpha: scheme.brightness == Brightness.dark ? 0.18 : 0.13,
  ),
  selectedColor: scheme.onSurface,
  iconColor: scheme.onSurfaceVariant,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
  minTileHeight: 48,
);

IconData _wifiSignalIcon(int strength) => switch (strength) {
  >= 75 => Icons.signal_wifi_4_bar_rounded,
  >= 50 => Icons.network_wifi_3_bar_rounded,
  >= 25 => Icons.network_wifi_2_bar_rounded,
  _ => Icons.network_wifi_1_bar_rounded,
};

/// Pushed Wi-Fi detail page with radio switch, refresh, signal list, and
/// inline password entry.
class QsWifiPage extends ConsumerStatefulWidget {
  const QsWifiPage({required this.onBack, super.key});
  final VoidCallback onBack;

  @override
  ConsumerState<QsWifiPage> createState() => _QsWifiPageState();
}

class _QsWifiPageState extends ConsumerState<QsWifiPage> {
  String? _asking;
  final _password = TextEditingController();
  var _hidden = true;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(networkConnectivityProvider.notifier).scan());
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _tap(WifiNetwork n) {
    final c = ref.read(networkConnectivityProvider.notifier);
    if (n.connected) return;
    final needsPassword =
        !n.saved &&
        n.security != WifiSecurity.open &&
        n.security != WifiSecurity.owe;
    if (needsPassword) {
      setState(() {
        _asking = _asking == n.identity ? null : n.identity;
        _password.clear();
      });
      return;
    }
    unawaited(c.connect(n));
  }

  void _join(WifiNetwork n) {
    final pw = _password.text;
    if (pw.isEmpty) return;
    unawaited(
      ref.read(networkConnectivityProvider.notifier).connect(n, password: pw),
    );
    setState(() => _asking = null);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(networkConnectivityProvider);
    final c = ref.read(networkConnectivityProvider.notifier);
    final snap = state.snapshot;
    final scheme = Theme.of(context).colorScheme;
    final best = <String, WifiNetwork>{};
    for (final n in snap.networks) {
      if (n.ssid.trim().isEmpty || !n.supported) continue;
      final old = best[n.ssid];
      if (old == null ||
          n.connected ||
          (!old.connected && n.strength > old.strength)) {
        best[n.ssid] = n;
      }
    }
    final networks = best.values.toList()
      ..sort((a, b) {
        if (a.connected != b.connected) return a.connected ? -1 : 1;
        if (a.saved != b.saved) return a.saved ? -1 : 1;
        return b.strength.compareTo(a.strength);
      });

    return _DetailPage(
      title: 'Wi-Fi',
      onBack: widget.onBack,
      error: state.error,
      toggle: snap.wifiDeviceAvailable
          ? (
              snap.wirelessEnabled,
              state.radioChanging
                  ? null
                  : (v) => unawaited(c.setWirelessEnabled(v)),
            )
          : null,
      action: snap.wifiDeviceAvailable && snap.wirelessEnabled
          ? IconButtonM3E(
              tooltip: 'Scan networks',
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              onPressed: state.scanning ? null : () => unawaited(c.scan()),
              icon: state.scanning
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded),
            )
          : null,
      children: [
        if (!snap.wifiDeviceAvailable)
          const _Note('No Wi-Fi adapter available')
        else if (!snap.wirelessEnabled)
          const _Note('Wi-Fi is off')
        else if (networks.isEmpty)
          _Note(state.scanning ? 'Looking for networks…' : 'No networks found')
        else
          ListTileTheme(
            data: _detailRowTheme(scheme),
            child: Column(
              children: [
                for (final n in networks) ...[
                  ListTile(
                    selected: n.connected,
                    leading: Icon(_wifiSignalIcon(n.strength)),
                    title: Text(
                      n.ssid,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      state.busyNetworks.contains(n.identity)
                          ? 'Connecting…'
                          : n.connected
                          ? 'Connected'
                          : n.saved
                          ? 'Saved'
                          : n.security == WifiSecurity.open
                          ? 'Open'
                          : 'Secured',
                    ),
                    trailing: n.connected
                        ? ButtonM3E(
                            style: ButtonM3EStyle.text,
                            size: ButtonM3ESize.xs,
                            onPressed: () => unawaited(c.disconnect(n)),
                            label: const Text('Disconnect'),
                          )
                        : n.security == WifiSecurity.open
                        ? null
                        : const Icon(Icons.lock_outline_rounded, size: 18),
                    onTap: n.connectable || n.connected ? () => _tap(n) : null,
                  ),
                  if (_asking == n.identity)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 8, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              contextMenuBuilder: shellTextMenu,
                              controller: _password,
                              autofocus: true,
                              obscureText: _hidden,
                              onSubmitted: (_) => _join(n),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                suffixIcon: IconButtonM3E(
                                  tooltip: _hidden ? 'Show' : 'Hide',
                                  variant: IconButtonM3EVariant.standard,
                                  size: IconButtonM3ESize.xs,
                                  onPressed: () =>
                                      setState(() => _hidden = !_hidden),
                                  icon: Icon(
                                    _hidden
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ButtonM3E(
                            style: ButtonM3EStyle.filled,
                            size: ButtonM3ESize.sm,
                            onPressed: () => _join(n),
                            label: const Text('Join'),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Pushed Bluetooth detail page with power switch, discovery, pairing card,
/// and paired/nearby device rows.
class QsBluetoothPage extends ConsumerStatefulWidget {
  const QsBluetoothPage({required this.onBack, super.key});
  final VoidCallback onBack;

  @override
  ConsumerState<QsBluetoothPage> createState() => _QsBluetoothPageState();
}

class _QsBluetoothPageState extends ConsumerState<QsBluetoothPage> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(bluetoothProvider.notifier).refresh());
  }

  IconData _deviceIcon(String kind) => switch (kind) {
    final k when k.contains('audio') || k.contains('headset') =>
      Icons.headphones_rounded,
    final k when k.contains('phone') => Icons.smartphone_rounded,
    final k when k.contains('keyboard') => Icons.keyboard_rounded,
    final k when k.contains('mouse') => Icons.mouse_rounded,
    final k when k.contains('computer') => Icons.computer_rounded,
    final k when k.contains('game') => Icons.sports_esports_rounded,
    _ => Icons.bluetooth_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bluetoothProvider);
    final c = ref.read(bluetoothProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final paired = [
      for (final d in state.devices)
        if (d.paired) d,
    ]..sort((a, b) => a.connected == b.connected ? 0 : (a.connected ? -1 : 1));
    final found = [
      for (final d in state.devices)
        if (!d.paired && d.name.trim().isNotEmpty) d,
    ];
    final pairing = state.pairingRequest;

    Widget row(BluetoothDeviceInfo d) {
      final busy = state.busyDevices.contains(d.objectPath);
      return ListTile(
        selected: d.connected,
        leading: Icon(_deviceIcon(d.icon)),
        title: Text(
          d.name.isEmpty ? d.address : d.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          busy
              ? 'Working…'
              : d.connected
              ? 'Connected'
              : d.paired
              ? 'Not connected'
              : 'Tap to pair',
        ),
        onTap: busy
            ? null
            : () => unawaited(d.paired ? c.toggleConnection(d) : c.pair(d)),
      );
    }

    Widget sectionLabel(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Text(s, style: text.labelLarge?.copyWith(color: scheme.primary)),
    );

    return _DetailPage(
      title: 'Bluetooth',
      onBack: widget.onBack,
      error: state.error,
      toggle: state.available
          ? (
              state.powered,
              state.powerChanging ? null : (_) => unawaited(c.togglePower()),
            )
          : null,
      action: state.available && state.powered
          ? IconButtonM3E(
              tooltip: 'Find devices',
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              onPressed: state.scanning ? null : () => unawaited(c.scan()),
              icon: state.scanning
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_rounded),
            )
          : null,
      children: [
        if (pairing != null)
          Container(
            margin: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
            decoration: BoxDecoration(
              color: scheme.secondaryContainer.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.24),
                width: 0.75,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pair this device?', style: text.titleSmall),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ButtonM3E(
                      style: ButtonM3EStyle.text,
                      size: ButtonM3ESize.xs,
                      onPressed: () => c.respondToPairing(accepted: false),
                      label: const Text('Cancel'),
                    ),
                    const SizedBox(width: 6),
                    ButtonM3E(
                      style: ButtonM3EStyle.tonal,
                      size: ButtonM3ESize.sm,
                      onPressed: () => c.respondToPairing(accepted: true),
                      label: const Text('Pair'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        if (!state.available)
          const _Note('No Bluetooth adapter available')
        else if (!state.powered)
          const _Note('Bluetooth is off')
        else
          ListTileTheme(
            data: _detailRowTheme(scheme),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (paired.isEmpty && found.isEmpty)
                  _Note(
                    state.scanning
                        ? 'Looking for devices…'
                        : 'No devices yet. Press + to find one.',
                  ),
                if (paired.isNotEmpty) ...[
                  sectionLabel('Your devices'),
                  for (final d in paired) row(d),
                ],
                if (found.isNotEmpty) ...[
                  sectionLabel('Nearby'),
                  for (final d in found) row(d),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Pushed Sound Output detail page listing available PipeWire/PulseAudio sinks.
class QsSoundPage extends ConsumerStatefulWidget {
  const QsSoundPage({required this.onBack, super.key});
  final VoidCallback onBack;

  @override
  ConsumerState<QsSoundPage> createState() => _QsSoundPageState();
}

class _QsSoundPageState extends ConsumerState<QsSoundPage> {
  @override
  void initState() {
    super.initState();
    ref.read(audioDevicesProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioDevicesProvider);
    final scheme = Theme.of(context).colorScheme;
    final devices = [
      for (final d in state.devices)
        if (d.available) d,
    ];
    return _DetailPage(
      title: 'Sound output',
      onBack: widget.onBack,
      error: state.error,
      action: IconButtonM3E(
        tooltip: 'Refresh outputs',
        variant: IconButtonM3EVariant.standard,
        size: IconButtonM3ESize.xs,
        onPressed: state.loading
            ? null
            : () => ref.read(audioDevicesProvider.notifier).refresh(),
        icon: state.loading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.refresh_rounded),
      ),
      children: [
        if (devices.isEmpty)
          _Note(state.loading ? 'Looking…' : 'No sound outputs')
        else
          ListTileTheme(
            data: _detailRowTheme(scheme),
            child: Column(
              children: [
                for (final d in devices)
                  ListTile(
                    selected: d.active,
                    leading: Icon(
                      d.active
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                    ),
                    title: Text(
                      d.description.isEmpty ? d.name : d.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: state.changing || d.active
                        ? null
                        : () => ref
                              .read(audioDevicesProvider.notifier)
                              .select(d.name),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The settings behind a tile's name.
class QsTilePage extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final page = switch (id) {
      DenialQuickTiles.mobileData => _mobileData(ref, l10n),
      DenialQuickTiles.powerProfile => _power(ref, l10n),
      DenialQuickTiles.dnd => _doNotDisturb(ref),
      DenialQuickTiles.autoRotate => _autoRotate(ref, l10n),
      DenialQuickTiles.screenRecording => _recording(ref, l10n),
      DenialQuickTiles.airplaneMode => _airplane(ref, l10n),
      DenialQuickTiles.flashlight => _flashlight(context, ref),
      _ => _DetailPage(title: '', onBack: onBack, children: const []),
    };
    return ListTileTheme(
      data: _detailRowTheme(Theme.of(context).colorScheme),
      child: page,
    );
  }

  Widget _switch(
    IconData icon,
    String title,
    bool value,
    VoidCallback? toggle, {
    String? subtitle,
  }) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing: Switch(
      value: value,
      onChanged: toggle == null ? null : (_) => toggle(),
    ),
    onTap: toggle,
  );

  Widget _mobileData(WidgetRef ref, AppLocalizations l10n) {
    final state =
        ref.watch(mobileNetworkProvider).value ?? const MobileNetworkSnapshot();
    final change = ref.watch(qsMobileDataSwitchProvider);
    return _DetailPage(
      title: l10n.mobileData,
      onBack: onBack,
      toggle: (
        state.enabled && state.radioPowered,
        state.canToggle && !change.busy
            ? (value) => unawaited(
                ref.read(qsMobileDataSwitchProvider.notifier).set(value),
              )
            : null,
      ),
      error: change.failed ? l10n.mobileChangeFailed : null,
      children: [
        if (state.locked)
          _Note(l10n.simLocked)
        else if (!state.registered)
          _Note(l10n.mobileDisconnected)
        else
          ListTile(
            leading: const Icon(Icons.signal_cellular_alt_rounded),
            title: Text(
              state.operatorName.isEmpty
                  ? l10n.mobileConnected
                  : state.operatorName,
            ),
            subtitle: Text(
              [
                if (state.technology.isNotEmpty) state.technology,
                '${state.strength}% signal',
              ].join(' · '),
            ),
          ),
      ],
    );
  }

  Widget _power(WidgetRef ref, AppLocalizations l10n) {
    final power = ref.watch(qsPowerProfileProvider);
    final hasBattery = ref.watch(
      batteryProvider.select((battery) => battery.capacity != null),
    );
    return _DetailPage(
      title: 'Power mode',
      onBack: onBack,
      children: [
        for (final profile in power?.available ?? const <String>[])
          ListTile(
            selected: profile == power!.active,
            leading: Icon(qsPowerIcon(profile, hasBattery: hasBattery)),
            title: Text(qsPowerLabel(profile, l10n, hasBattery: hasBattery)),
            subtitle: Text(switch (profile) {
              PowerProfile.powerSave =>
                hasBattery ? 'Slower, lasts longer' : 'Slower, uses less power',
              PowerProfile.performance => 'Faster, uses more power',
              _ => 'For everyday use',
            }),
            trailing: profile == power.active
                ? const Icon(Icons.check_rounded)
                : null,
            onTap: () => unawaited(
              ref.read(qsPowerProfileProvider.notifier).select(profile),
            ),
          ),
      ],
    );
  }

  Widget _doNotDisturb(WidgetRef ref) {
    final on = ref.watch(
      desktopNotificationsProvider.select((s) => s.doNotDisturb),
    );
    final ready = ref.watch(
      shellSettingsSyncStatusProvider.select(
        (s) => s.phase == ShellSettingsSyncPhase.ready,
      ),
    );
    final options = ref.watch(
      shellSettingsProvider.select((s) => s.notifications),
    );
    final settings = ref.read(shellSettingsProvider.notifier);
    final previews = options.lockPreview == NotificationPreviewMode.full;
    return _DetailPage(
      title: 'Do not disturb',
      onBack: onBack,
      toggle: (
        on,
        ready
            ? ref.read(desktopNotificationsProvider.notifier).setDoNotDisturb
            : null,
      ),
      children: [
        const _Note('Only urgent notifications pop up while this is on.'),
        _switch(
          Icons.lock_outline_rounded,
          'Previews on lock screen',
          previews,
          ready
              ? () => settings.setLockPreview(
                  previews
                      ? NotificationPreviewMode.hidden
                      : NotificationPreviewMode.full,
                )
              : null,
        ),
        _switch(
          Icons.light_mode_outlined,
          'Wake the screen',
          options.wakeScreen,
          ready ? () => settings.setWakeScreen(!options.wakeScreen) : null,
          subtitle: 'When a notification comes in',
        ),
      ],
    );
  }

  Widget _autoRotate(WidgetRef ref, AppLocalizations l10n) {
    final state = ref.watch(rotationLockProvider);
    return _DetailPage(
      title: l10n.quickSettingsAutoRotate,
      onBack: onBack,
      toggle: (
        !state.locked,
        state.supported && !state.busy
            ? (_) => unawaited(ref.read(rotationLockProvider.notifier).toggle())
            : null,
      ),
      error: state.error == null ? null : l10n.commonError,
      children: [
        _Note(
          state.locked
              ? 'The screen stays the way it is now.'
              : 'The screen turns when you turn your device.',
        ),
      ],
    );
  }

  Widget _recording(WidgetRef ref, AppLocalizations l10n) {
    final state = ref.watch(screenRecordingProvider);
    return _DetailPage(
      title: l10n.quickSettingsScreenRecording,
      onBack: onBack,
      toggle: (
        state.recording,
        state.available && !state.busy
            ? (_) {
                ref.read(screenRecordingProvider.notifier).toggle();
                // The panel would be the first thing in the video.
                if (!state.recording) onClose();
              }
            : null,
      ),
      children: [
        _Note(
          state.recording
              ? 'Recording your screen now.'
              : 'Everything on your screen is recorded until you turn this '
                    'off.',
        ),
      ],
    );
  }

  Widget _airplane(WidgetRef ref, AppLocalizations l10n) {
    final state = ref.watch(airplaneModeProvider);
    final network = ref.watch(networkConnectivityProvider);
    final bluetooth = ref.watch(bluetoothProvider);
    return _DetailPage(
      title: 'Airplane mode',
      onBack: onBack,
      toggle: (
        state.enabled,
        state.busy
            ? null
            : (value) => unawaited(
                ref.read(airplaneModeProvider.notifier).setEnabled(value),
              ),
      ),
      children: [
        _Note(
          state.enabled
              ? 'You can turn Wi-Fi and Bluetooth back on.'
              : 'Turns off mobile data, Wi-Fi and Bluetooth.',
        ),
        if (network.snapshot.wifiDeviceAvailable)
          _switch(
            Icons.wifi_rounded,
            l10n.commonWifi,
            network.snapshot.wirelessEnabled,
            qsWifiCanToggle(network)
                ? () => unawaited(
                    ref
                        .read(networkConnectivityProvider.notifier)
                        .toggleWireless(),
                  )
                : null,
          ),
        if (bluetooth.available)
          _switch(
            Icons.bluetooth_rounded,
            l10n.commonBluetooth,
            bluetooth.powered,
            qsBluetoothCanToggle(bluetooth)
                ? () => unawaited(
                    ref.read(bluetoothProvider.notifier).togglePower(),
                  )
                : null,
          ),
      ],
    );
  }

  Widget _flashlight(BuildContext context, WidgetRef ref) {
    final state = ref.watch(flashlightProvider);
    final controller = ref.read(flashlightProvider.notifier);
    return _DetailPage(
      title: 'Flashlight',
      onBack: onBack,
      toggle: (state.on, state.available ? controller.setOn : null),
      children: [
        Padding(
          padding: const EdgeInsets.all(4),
          child: SizedBox(
            height: 48,
            child: LiquidSlider(
              value: state.on ? state.level : 0,
              icon: Icons.flashlight_on_rounded,
              label: 'Strength',
              colors: qsSliderColors(context),
              axis: Axis.horizontal,
              radius: 18,
              onChanged: controller.setLevel,
              onChangeEnd: controller.commitLevel,
            ),
          ),
        ),
      ],
    );
  }
}
