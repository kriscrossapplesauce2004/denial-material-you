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

import '../widgets/menu.dart';
import 'qs_hero.dart' show QsRoundButton, QsVolumeBar;
import 'qs_catalog.dart';
import 'qs_math.dart';
import 'qs_page.dart';

// ---------------------------------------------------------------------------
// Pushed Detail Pages (Wi-Fi, Bluetooth, Sound output).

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
    if (qsWifiNeedsPassword(n)) {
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
    final networks = qsWifiNetworks(snap);

    return QsPage(
      title: 'Wi-Fi',
      onBack: widget.onBack,
      error: state.error,
      children: [
        if (snap.wifiDeviceAvailable)
          QsPageSwitch(
            title: 'Use Wi-Fi',
            value: snap.wirelessEnabled,
            onChanged: state.radioChanging
                ? null
                : (v) => unawaited(c.setWirelessEnabled(v)),
          ),
        if (snap.wifiDeviceAvailable && snap.wirelessEnabled)
          QsPageSection(
            'Networks',
            action: IconButtonM3E(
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
            ),
          ),
        if (!snap.wifiDeviceAvailable)
          const QsPageNote('No Wi-Fi adapter available')
        else if (!snap.wirelessEnabled)
          const QsPageNote('Wi-Fi is off')
        else if (networks.isEmpty)
          QsPageNote(
            state.scanning ? 'Looking for networks…' : 'No networks found',
          )
        else
          Column(
            children: [
              for (final n in networks) ...[
                ListTile(
                  selected: n.connected,
                  leading: Icon(qsWifiSignalIcon(n.strength)),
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
        leading: Icon(qsBluetoothDeviceIcon(d.icon)),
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

    final scan = IconButtonM3E(
      tooltip: 'Find devices',
      variant: IconButtonM3EVariant.standard,
      size: IconButtonM3ESize.xs,
      onPressed: state.scanning ? null : () => unawaited(c.scan()),
      icon: state.scanning
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh_rounded),
    );

    return QsPage(
      title: 'Bluetooth',
      onBack: widget.onBack,
      error: state.error,
      children: [
        if (state.available)
          QsPageSwitch(
            title: 'Use Bluetooth',
            value: state.powered,
            onChanged: state.powerChanging
                ? null
                : (_) => unawaited(c.togglePower()),
          ),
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
          const QsPageNote('No Bluetooth adapter available')
        else if (!state.powered)
          const QsPageNote('Bluetooth is off')
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (paired.isEmpty && found.isEmpty) ...[
                QsPageSection('Devices', action: scan),
                QsPageNote(
                  state.scanning
                      ? 'Looking for devices…'
                      : 'No devices yet. Search to find one.',
                ),
              ],
              if (paired.isNotEmpty) ...[
                QsPageSection('Your devices', action: scan),
                for (final d in paired) row(d),
              ],
              if (found.isNotEmpty) ...[
                QsPageSection('Nearby', action: paired.isEmpty ? scan : null),
                for (final d in found) row(d),
              ],
            ],
          ),
      ],
    );
  }
}

/// The Volume page: where sound plays and how loud, the microphone, and the
/// level of each app that plays now.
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
    ref.read(appAudioProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioDevicesProvider);
    final input = ref.watch(microphonesProvider);
    final microphones = ref.read(microphonesProvider.notifier);
    final streams = ref.watch(appAudioProvider.select((s) => s.streams));
    final apps = ref.read(appAudioProvider.notifier);
    final devices = [
      for (final d in state.devices)
        if (d.available) d,
    ];
    return QsPage(
      title: 'Volume',
      onBack: widget.onBack,
      error: state.error,
      children: [
        const QsPageSection('Output'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SizedBox(
            height: QsLayoutMetrics.sliderHeight,
            child: QsVolumeBar(),
          ),
        ),
        if (devices.isEmpty)
          QsPageNote(state.loading ? 'Looking…' : 'No sound outputs'),
        for (final d in devices)
          QsPageRow(
            icon: _outputIcon(d.name),
            title: d.description.isEmpty ? d.name : d.description,
            selected: d.active,
            onTap: state.changing || d.active
                ? null
                : () => ref.read(audioDevicesProvider.notifier).select(d.name),
          ),
        if (input != null && input.devices.isNotEmpty) ...[
          const QsPageSection('Input'),
          QsPageSlider(
            label: 'Microphone',
            icon: input.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
            value: input.muted ? 0 : input.level,
            onChanged: (level) {
              if (input.muted) microphones.setMuted(false);
              microphones.setLevel(level);
            },
            onChangeEnd: microphones.setLevel,
            trailing: QsRoundButton(
              icon: input.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
              tooltip: input.muted
                  ? 'Turn on the microphone'
                  : 'Mute the microphone',
              onPressed: () => microphones.setMuted(!input.muted),
            ),
          ),
          for (final d in input.devices)
            QsPageRow(
              icon: Icons.mic_none_rounded,
              title: d.description.isEmpty ? d.name : d.description,
              selected: d.active,
              onTap: d.active || !d.available
                  ? null
                  : () => microphones.select(d),
            ),
        ],
        if (streams.isNotEmpty) const QsPageSection('Apps'),
        for (final stream in streams) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Text(
              stream.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          QsPageSlider(
            label: stream.name,
            icon: stream.muted
                ? Icons.music_off_rounded
                : Icons.music_note_rounded,
            value: stream.muted ? 0 : stream.level,
            onChanged: (level) => apps.setVolume(stream.id, level),
            onChangeEnd: (level) => apps.commitVolume(stream.id, level),
            trailing: QsRoundButton(
              icon: stream.muted
                  ? Icons.volume_off_rounded
                  : Icons.volume_up_rounded,
              tooltip: stream.muted
                  ? 'Unmute ${stream.name}'
                  : 'Mute ${stream.name}',
              onPressed: () => apps.setMuted(stream.id, !stream.muted),
            ),
          ),
        ],
      ],
    );
  }
}

IconData _outputIcon(String name) {
  final id = name.toLowerCase();
  if (id.contains('bluez')) return Icons.headphones_rounded;
  if (id.contains('hdmi')) return Icons.tv_rounded;
  return Icons.speaker_rounded;
}
