import 'dart:async';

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

import '../widgets/flyout.dart';
import '../widgets/motion.dart';
import 'qs_math.dart';

// ---------------------------------------------------------------------------
// Inline SpringHeight Power Bar (expanded from the header Power button).

/// Sleek inline power bar rendered inside `SpringHeight` directly under the
/// Quick Settings header when the Power button is tapped. Destructive actions
/// (`Restart`, `Shut down`) always expand a `ButtonM3E` confirmation strip so
/// an accidental single tap can never shut down the machine.
class QsInlinePowerBar extends ConsumerStatefulWidget {
  const QsInlinePowerBar({
    required this.handle,
    required this.onDismiss,
    super.key,
  });

  final FlyoutHandle handle;
  final VoidCallback onDismiss;

  @override
  ConsumerState<QsInlinePowerBar> createState() => _QsInlinePowerBarState();
}

class _QsInlinePowerBarState extends ConsumerState<QsInlinePowerBar> {
  QsPowerChoice? _confirming;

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

  void _select(QsPowerChoice choice, SessionPowerState state) {
    final action = _sdkAction(choice);
    final controller = ref.read(sessionPowerProvider.notifier);
    if (choice.alwaysConfirm || action.requiresConfirmation) {
      setState(() => _confirming = choice);
      if (state.availabilityFor(action).enabled) {
        unawaited(controller.request(action));
      }
      return;
    }
    if (!state.availabilityFor(action).enabled) return;
    widget.handle.close();
    unawaited(controller.request(action));
  }

  void _cancelConfirmation() {
    ref.read(sessionPowerProvider.notifier).cancelConfirmation();
    setState(() => _confirming = null);
  }

  void _confirm(QsPowerChoice choice, SessionPowerState state) {
    final action = _sdkAction(choice);
    final controller = ref.read(sessionPowerProvider.notifier);
    if (!state.availabilityFor(action).enabled) {
      setState(() => _confirming = null);
      return;
    }
    if (state.confirmationAction == action) {
      unawaited(controller.confirm());
    } else {
      unawaited(controller.request(action));
    }
    widget.handle.close();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sessionPowerProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;
    final confirming = _confirming;

    return Container(
      margin: const EdgeInsets.only(bottom: QsLayoutMetrics.gap),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: dark ? 0.09 : 0.07),
        borderRadius: BorderRadius.circular(QsLayoutMetrics.gridTileRadius),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: dark ? 0.12 : 0.10),
          width: 0.75,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Lock has its own button in the panel's header.
              for (final choice in QsPowerChoice.values.where(
                (c) => c != QsPowerChoice.lock,
              )) ...[
                if (choice != QsPowerChoice.logout) const SizedBox(width: 6),
                Expanded(
                  child: _PowerActionPill(
                    icon: _iconFor(choice),
                    label: choice.label,
                    selected: confirming == choice,
                    destructive: choice == QsPowerChoice.powerOff,
                    enabled:
                        !state.busy &&
                        (choice.alwaysConfirm ||
                            state.availabilityFor(_sdkAction(choice)).enabled),
                    onTap: () => _select(choice, state),
                  ),
                ),
              ],
            ],
          ),
          SpringHeight(
            spring: LiquidSprings.layout,
            child: confirming == null
                ? const SizedBox.shrink()
                : _PowerConfirmStrip(
                    choice: confirming,
                    busy: state.busy,
                    available: state
                        .availabilityFor(_sdkAction(confirming))
                        .enabled,
                    onCancel: _cancelConfirmation,
                    onConfirm: () => _confirm(confirming, state),
                  ),
          ),
          if (state.error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4, right: 4),
              child: Text(
                error,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ),
        ],
      ),
    );
  }
}

class _PowerActionPill extends StatelessWidget {
  const _PowerActionPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.destructive,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool destructive;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bg = selected
        ? (destructive ? scheme.errorContainer : scheme.secondaryContainer)
        : scheme.onSurface.withValues(alpha: 0.08);
    final fg = !enabled
        ? scheme.onSurfaceVariant.withValues(alpha: 0.45)
        : selected
        ? (destructive ? scheme.onErrorContainer : scheme.onSecondaryContainer)
        : scheme.onSurface;

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: label,
      child: Squash(
        enabled: enabled,
        scaleX: 0.04,
        scaleY: 0.06,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: fg),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      fontSize: 11,
                      color: fg,
                      fontWeight: FontWeight.w600,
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

class _PowerConfirmStrip extends StatelessWidget {
  const _PowerConfirmStrip({
    required this.choice,
    required this.busy,
    required this.available,
    required this.onCancel,
    required this.onConfirm,
  });

  final QsPowerChoice choice;
  final bool busy;
  final bool available;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            available
                ? choice.confirmPrompt
                : '${choice.label} is unavailable in this session.',
            style: text.labelLarge?.copyWith(color: scheme.onErrorContainer),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ButtonM3E(
                style: ButtonM3EStyle.text,
                size: ButtonM3ESize.xs,
                onPressed: onCancel,
                label: const Text('Cancel'),
              ),
              if (available) ...[
                const SizedBox(width: 6),
                Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: scheme.copyWith(
                      primary: scheme.error,
                      onPrimary: scheme.onError,
                    ),
                  ),
                  child: ButtonM3E(
                    style: ButtonM3EStyle.filled,
                    size: ButtonM3ESize.xs,
                    enabled: !busy,
                    onPressed: busy ? null : onConfirm,
                    label: Text(choice.label),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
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
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Squash(
                  child: IconButtonM3E(
                    tooltip: 'Back',
                    variant: IconButtonM3EVariant.standard,
                    size: IconButtonM3ESize.xs,
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?action,
                if (toggle case (final value, final onChanged)) ...[
                  const SizedBox(width: 4),
                  Switch(value: value, onChanged: onChanged),
                  const SizedBox(width: 4),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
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
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  selectedTileColor: scheme.secondaryContainer,
  selectedColor: scheme.onSecondaryContainer,
  iconColor: scheme.onSurfaceVariant,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
  minTileHeight: 54,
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
                              controller: _password,
                              autofocus: true,
                              obscureText: _hidden,
                              onSubmitted: (_) => _join(n),
                              decoration: InputDecoration(
                                labelText: 'Password',
                                isDense: true,
                                border: const OutlineInputBorder(),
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
          Card(
            margin: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            color: scheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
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
