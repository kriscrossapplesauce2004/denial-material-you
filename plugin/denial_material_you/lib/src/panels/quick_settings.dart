import 'dart:async';

import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bar/status_pill.dart' show batteryIcon, volumeIcon;
import '../color/scheme.dart';
import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/flyout.dart';
import '../widgets/motion.dart';

enum _Page { main, wifi, bluetooth, sound, colours, power }

/// Quick settings: two level bars, a grid of tiles, and pages for the
/// details behind a tile (networks, devices, sound output, colours, power).
/// The panel is as tall as the page showing and grows or shrinks on a
/// spring when the page changes.
class QuickSettingsPanel extends StatefulWidget {
  const QuickSettingsPanel({
    required this.monitorId,
    required this.handle,
    super.key,
  });

  final int monitorId;
  final FlyoutHandle handle;

  @override
  State<QuickSettingsPanel> createState() => _QuickSettingsPanelState();
}

class _QuickSettingsPanelState extends State<QuickSettingsPanel> {
  static final _resize = SpringCurve(LiquidSprings.slide, seconds: 0.45);
  var _page = _Page.main;

  void _go(_Page page) => setState(() => _page = page);

  @override
  Widget build(BuildContext context) {
    void back() => _go(_Page.main);
    final page = switch (_page) {
      _Page.main => _MainPage(
        monitorId: widget.monitorId,
        handle: widget.handle,
        open: _go,
      ),
      _Page.wifi => _WifiPage(onBack: back),
      _Page.bluetooth => _BluetoothPage(onBack: back),
      _Page.sound => _SoundPage(onBack: back),
      _Page.colours => _ColoursPage(onBack: back),
      _Page.power => _PowerPage(onBack: back, handle: widget.handle),
    };
    return CallbackShortcuts(
      bindings: {
        // Backspace steps back out of a page, like the arrow at its top.
        if (_page != _Page.main)
          const SingleActivator(LogicalKeyboardKey.backspace): back,
      },
      child: AnimatedSize(
        duration: _resize.duration,
        curve: _resize,
        alignment: Alignment.topCenter,
        child: KeyedSubtree(key: ValueKey(_page), child: page),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The main page.

class _MainPage extends ConsumerWidget {
  const _MainPage({
    required this.monitorId,
    required this.handle,
    required this.open,
  });

  final int monitorId;
  final FlyoutHandle handle;
  final ValueChanged<_Page> open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final battery = ref.watch(services.battery);
    final strings = services.strings(context);
    final low =
        battery.capacity != null && battery.capacity! < 15 && !battery.charging;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Battery on the left; the session and settings on the right.
          SizedBox(
            height: 40,
            child: Row(
              children: [
                if (battery.capacity != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    batteryIcon(battery.capacity, battery.charging),
                    size: 20,
                    color: low ? scheme.error : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    battery.charging
                        ? '${battery.capacity}${strings.percentSign} · charging'
                        : '${battery.capacity}${strings.percentSign}',
                    style: text.labelLarge?.copyWith(
                      color: low ? scheme.error : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const Spacer(),
                IconButton(
                  tooltip: 'Lock',
                  onPressed: () {
                    handle.close();
                    ref
                        .read(sessionPowerProvider.notifier)
                        .request(SessionPowerAction.lock);
                  },
                  icon: const Icon(Icons.lock_outline_rounded),
                ),
                IconButton(
                  tooltip: 'More controls',
                  onPressed: () {
                    handle.close();
                    services.openDashboard();
                  },
                  icon: const Icon(Icons.settings_outlined),
                ),
                IconButton(
                  tooltip: 'Power',
                  onPressed: () => open(_Page.power),
                  icon: const Icon(Icons.power_settings_new_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _BrightnessBar(monitorId: monitorId),
          _VolumeBar(onDevices: () => open(_Page.sound)),
          const SizedBox(height: 12),
          _Tiles(open: open),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Level bars: a tall pill you drag or tap anywhere along. The fill pours to
// a new value on a spring; under the finger it follows exactly.

class LevelBar extends StatefulWidget {
  const LevelBar({
    required this.value,
    required this.icon,
    required this.label,
    required this.onChanged,
    required this.onChangeEnd,
    this.onChangeStart,
    this.trailing,
    super.key,
  });

  final double value;
  final IconData icon;
  final String label;
  final VoidCallback? onChangeStart;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  /// A button at the end of the bar, outside the drag area.
  final Widget? trailing;

  @override
  State<LevelBar> createState() => _LevelBarState();
}

class _LevelBarState extends State<LevelBar> {
  static const _height = 48.0;
  double? _drag;

  double _at(Offset local, double width) => (local.dx / width).clamp(0.0, 1.0);

  void _start(Offset local, double width) {
    widget.onChangeStart?.call();
    setState(() => _drag = _at(local, width));
    widget.onChanged(_drag!);
  }

  void _move(Offset local, double width) {
    setState(() => _drag = _at(local, width));
    widget.onChanged(_drag!);
  }

  void _end() {
    final v = _drag;
    if (v == null) return;
    setState(() => _drag = null);
    widget.onChangeEnd(v);
  }

  void _step(double by) {
    final v = (widget.value + by).clamp(0.0, 1.0);
    widget.onChangeStart?.call();
    widget.onChanged(v);
    widget.onChangeEnd(v);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = ((_drag ?? widget.value) * 100).round();
    final bar = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          slider: true,
          label: widget.label,
          value: '$percent%',
          increasedValue: '${(percent + 5).clamp(0, 100)}%',
          decreasedValue: '${(percent - 5).clamp(0, 100)}%',
          onIncrease: () => _step(0.05),
          onDecrease: () => _step(-0.05),
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Listener(
              onPointerSignal: (event) {
                if (event is PointerScrollEvent) {
                  _step(event.scrollDelta.dy > 0 ? -0.05 : 0.05);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (d) => _start(d.localPosition, width),
                onHorizontalDragUpdate: (d) => _move(d.localPosition, width),
                onHorizontalDragEnd: (_) => _end(),
                onHorizontalDragCancel: _end,
                onTapDown: (d) => _start(d.localPosition, width),
                onTapUp: (_) => _end(),
                onTapCancel: _end,
                child: Tooltip(
                  message: '${widget.label} $percent%',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(_height / 2),
                    child: SizedBox(
                      height: _height,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: scheme.surfaceContainerHighest,
                            ),
                          ),
                          _Fill(
                            value: _drag ?? widget.value,
                            following: _drag != null,
                            width: width,
                            color: scheme.primary,
                          ),
                          // The icon sits inside the fill's start, so it is
                          // always on the coloured part, never on the edge.
                          Positioned(
                            left: 14,
                            top: 0,
                            bottom: 0,
                            child: Icon(
                              widget.icon,
                              size: 20,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: bar),
          if (widget.trailing case final trailing?) ...[
            const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    );
  }
}

class _Fill extends StatelessWidget {
  const _Fill({
    required this.value,
    required this.following,
    required this.width,
    required this.color,
  });

  final double value;
  final bool following;
  final double width;
  final Color color;

  // The fill never shrinks past the icon, so the bar always reads.
  static const _min = 48.0;

  double _px(double v) => _min + (width - _min) * v.clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    if (following) {
      return Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: _px(value),
        child: ColoredBox(color: color),
      );
    }
    return SpringValue(
      value: value,
      spring: LiquidSprings.level,
      builder: (context, v, _) => Positioned(
        left: 0,
        top: 0,
        bottom: 0,
        width: _px(v),
        child: ColoredBox(color: color),
      ),
    );
  }
}

class _VolumeBar extends ConsumerStatefulWidget {
  const _VolumeBar({required this.onDevices});

  final VoidCallback onDevices;

  @override
  ConsumerState<_VolumeBar> createState() => _VolumeBarState();
}

class _VolumeBarState extends ConsumerState<_VolumeBar> {
  ShellAudioServices? _audio;
  double? _pending;

  @override
  void dispose() {
    // Never leave the host mid-interaction if the panel closes under a drag.
    if (_pending case final value?) _audio?.commitVolume(value);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = _audio = ShellServicesScope.of(context);
    if (!ref.watch(services.volumeAvailable)) return const SizedBox.shrink();
    final volume = ref.watch(services.volume);
    return LevelBar(
      value: volume,
      icon: volumeIcon(volume),
      label: services.strings(context).volumeTitle,
      onChangeStart: () {
        _pending = volume;
        services.beginVolumeInteraction();
      },
      onChanged: (v) {
        _pending = v;
        services.setVolume(v);
      },
      onChangeEnd: (v) {
        _pending = null;
        services.commitVolume(v);
      },
      trailing: IconButton.filledTonal(
        tooltip: 'Sound output',
        onPressed: widget.onDevices,
        icon: const Icon(Icons.speaker_group_outlined),
      ),
    );
  }
}

class _BrightnessBar extends ConsumerWidget {
  const _BrightnessBar({required this.monitorId});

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
    // Screens without a backlight control simply have no bar.
    if (output == null || level == null) return const SizedBox.shrink();
    final controller = ref.read(displayBrightnessProvider.notifier);
    return LevelBar(
      value: level,
      icon: Icons.light_mode_outlined,
      label: 'Brightness',
      onChanged: (v) => controller.setLevel(output!, v),
      onChangeEnd: (v) => controller.commitLevel(output!, v),
      // Lines the bar's end up with the volume bar's.
      trailing: const SizedBox(width: 40),
    );
  }
}

// ---------------------------------------------------------------------------
// Tiles.

class _Tiles extends ConsumerWidget {
  const _Tiles({required this.open});

  final ValueChanged<_Page> open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final network = ref.watch(networkConnectivityProvider);
    final bluetooth = ref.watch(bluetoothProvider);
    final dnd = ref.watch(
      desktopNotificationsProvider.select((s) => s.doNotDisturb),
    );
    final recording = ref.watch(screenRecordingProvider);
    final style = ref.watch(
      materialYouPreferencesProvider.select((p) => p.colorStyle),
    );
    final services = ShellServicesScope.of(context);
    final wifi = ref.watch(services.connectedWifi);
    final snapshot = network.snapshot;
    final connected = [
      for (final d in bluetooth.devices)
        if (d.connected) d.name,
    ];

    final tiles = <Widget>[
      if (snapshot.wifiDeviceAvailable)
        QsTile(
          icon: !snapshot.wirelessEnabled
              ? Icons.wifi_off_rounded
              : Icons.wifi_rounded,
          title: 'Wi-Fi',
          subtitle: !snapshot.wirelessEnabled
              ? 'Off'
              : wifi?.ssid ?? 'Not connected',
          on: snapshot.wirelessEnabled,
          busy: network.radioChanging,
          onToggle: () => unawaited(
            ref.read(networkConnectivityProvider.notifier).toggleWireless(),
          ),
          onOpen: () => open(_Page.wifi),
        ),
      if (bluetooth.available)
        QsTile(
          icon: bluetooth.powered
              ? Icons.bluetooth_rounded
              : Icons.bluetooth_disabled_rounded,
          title: 'Bluetooth',
          subtitle: !bluetooth.powered
              ? 'Off'
              : connected.isEmpty
              ? 'On'
              : connected.join(', '),
          on: bluetooth.powered,
          busy: bluetooth.powerChanging,
          onToggle: () =>
              unawaited(ref.read(bluetoothProvider.notifier).togglePower()),
          onOpen: () => open(_Page.bluetooth),
        ),
      QsTile(
        icon: dnd
            ? Icons.do_not_disturb_on_rounded
            : Icons.do_not_disturb_off_outlined,
        title: 'Do not disturb',
        subtitle: dnd ? 'On' : 'Off',
        on: dnd,
        onToggle: () => ref
            .read(desktopNotificationsProvider.notifier)
            .toggleDoNotDisturb(),
      ),
      const _PowerModeTile(),
      if (recording.available)
        QsTile(
          icon: recording.recording
              ? Icons.stop_circle_outlined
              : Icons.radio_button_checked_rounded,
          title: 'Record screen',
          subtitle: recording.recording ? 'Recording' : 'Off',
          on: recording.recording,
          busy: recording.busy,
          onToggle: () => ref.read(screenRecordingProvider.notifier).toggle(),
        ),
      QsTile(
        icon: Icons.palette_outlined,
        title: 'Colours',
        subtitle: style.label,
        on: false,
        onToggle: () => open(_Page.colours),
        onOpen: () => open(_Page.colours),
      ),
    ];

    // Two even columns; a lone last tile keeps its column width.
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 8));
      rows.add(
        Row(
          children: [
            Expanded(child: tiles[i]),
            const SizedBox(width: 8),
            Expanded(
              child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox(),
            ),
          ],
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

class _PowerModeTile extends ConsumerStatefulWidget {
  const _PowerModeTile();

  @override
  ConsumerState<_PowerModeTile> createState() => _PowerModeTileState();
}

class _PowerModeTileState extends ConsumerState<_PowerModeTile> {
  String? _profile;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final value = await ref.read(powerProfileServiceProvider).read();
    if (mounted) setState(() => _profile = PowerProfile.normalize(value));
  }

  Future<void> _cycle() async {
    final current = _profile;
    if (current == null || _busy) return;
    final next = PowerProfile.next(current);
    setState(() => _busy = true);
    final service = ref.read(powerProfileServiceProvider);
    await service.write(next);
    // Read back what the system actually took.
    final now = PowerProfile.normalize(await service.read());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _profile = now ?? current;
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final (icon, label) = switch (profile) {
      PowerProfile.powerSave => (Icons.energy_savings_leaf_outlined, 'Saver'),
      PowerProfile.performance => (Icons.speed_rounded, 'Performance'),
      PowerProfile.balanced => (Icons.balance_rounded, 'Balanced'),
      _ => (Icons.balance_rounded, 'Unavailable'),
    };
    return QsTile(
      icon: icon,
      title: 'Power mode',
      subtitle: label,
      // Balanced is the resting state; only a changed mode is lit.
      on: profile != null && profile != PowerProfile.balanced,
      busy: _busy,
      onToggle: profile == null ? null : () => unawaited(_cycle()),
    );
  }
}

/// A quick settings tile. The round icon at the start toggles; the rest of
/// the tile opens the details page when there is one, and toggles when
/// there is not. On, the tile fills with the primary colour and its corners
/// tighten on a spring.
class QsTile extends StatelessWidget {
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

  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final bg = on ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = on ? scheme.onPrimary : scheme.onSurface;
    final sub = on
        ? scheme.onPrimary.withValues(alpha: 0.8)
        : scheme.onSurfaceVariant;
    final toggle = busy ? null : onToggle;
    final body = onOpen ?? toggle;

    final iconButton = Semantics(
      button: true,
      toggled: on,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Squash(
        enabled: toggle != null,
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: toggle,
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on
                        ? scheme.onPrimary.withValues(alpha: 0.16)
                        : scheme.surfaceContainerLow,
                  ),
                  child: Icon(icon, size: 20, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return SpringValue(
      value: on ? 20 : 32,
      spring: LiquidSprings.stretch,
      builder: (context, radius, child) {
        final shape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.clamp(10.0, 32.0)),
        );
        return Material(
          color: bg,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: child,
        );
      },
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            const SizedBox(width: 8),
            iconButton,
            Expanded(
              child: Semantics(
                button: body != null,
                label: onOpen != null ? '$title details' : null,
                child: InkWell(
                  onTap: body,
                  child: SizedBox.expand(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8, right: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.labelLarge?.copyWith(color: fg),
                                ),
                                Text(
                                  busy ? 'Working…' : subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.bodySmall?.copyWith(color: sub),
                                ),
                              ],
                            ),
                          ),
                          if (onOpen != null)
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: sub,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Detail pages.

/// The shared frame of a details page: a back arrow and title, an optional
/// switch, the content, and a message line for errors.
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
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 4),
                Expanded(child: Text(title, style: text.titleMedium)),
                ?action,
                if (toggle case (final value, final onChanged)) ...[
                  const SizedBox(width: 4),
                  Switch(value: value, onChanged: onChanged),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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

/// A line of quiet text inside a page, for empty or off states.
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

ListTileThemeData _rows(ColorScheme scheme) => ListTileThemeData(
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  selectedTileColor: scheme.secondaryContainer,
  selectedColor: scheme.onSecondaryContainer,
  iconColor: scheme.onSurfaceVariant,
  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
  minTileHeight: 56,
);

IconData _wifiIcon(int strength) => switch (strength) {
  >= 75 => Icons.signal_wifi_4_bar_rounded,
  >= 50 => Icons.network_wifi_3_bar_rounded,
  >= 25 => Icons.network_wifi_2_bar_rounded,
  _ => Icons.network_wifi_1_bar_rounded,
};

class _WifiPage extends ConsumerStatefulWidget {
  const _WifiPage({required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<_WifiPage> createState() => _WifiPageState();
}

class _WifiPageState extends ConsumerState<_WifiPage> {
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
    // One row per name: the strongest wins, the connected one always.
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
      toggle: (
        snap.wirelessEnabled,
        state.radioChanging ? null : (v) => unawaited(c.setWirelessEnabled(v)),
      ),
      action: snap.wirelessEnabled
          ? IconButton(
              tooltip: 'Look again',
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
        if (!snap.wirelessEnabled)
          const _Note('Wi-Fi is off')
        else if (networks.isEmpty)
          _Note(state.scanning ? 'Looking for networks…' : 'No networks found')
        else
          ListTileTheme(
            data: _rows(scheme),
            child: Column(
              children: [
                for (final n in networks) ...[
                  ListTile(
                    selected: n.connected,
                    leading: Icon(_wifiIcon(n.strength)),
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
                        ? TextButton(
                            onPressed: () => unawaited(c.disconnect(n)),
                            child: const Text('Disconnect'),
                          )
                        : n.security == WifiSecurity.open
                        ? null
                        : const Icon(Icons.lock_outline_rounded, size: 18),
                    onTap: n.connectable || n.connected ? () => _tap(n) : null,
                  ),
                  if (_asking == n.identity)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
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
                                suffixIcon: IconButton(
                                  tooltip: _hidden ? 'Show' : 'Hide',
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
                          FilledButton(
                            onPressed: () => _join(n),
                            child: const Text('Join'),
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

class _BluetoothPage extends ConsumerStatefulWidget {
  const _BluetoothPage({required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<_BluetoothPage> createState() => _BluetoothPageState();
}

class _BluetoothPageState extends ConsumerState<_BluetoothPage> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(bluetoothProvider.notifier).refresh());
  }

  IconData _icon(String kind) => switch (kind) {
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
        leading: Icon(_icon(d.icon)),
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

    Widget label(String s) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(s, style: text.labelLarge?.copyWith(color: scheme.primary)),
    );

    return _DetailPage(
      title: 'Bluetooth',
      onBack: widget.onBack,
      error: state.error,
      toggle: (
        state.powered,
        state.powerChanging ? null : (_) => unawaited(c.togglePower()),
      ),
      action: state.powered
          ? IconButton(
              tooltip: 'Find devices',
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
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            color: scheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pair this device?', style: text.titleSmall),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => c.respondToPairing(accepted: false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton.tonal(
                        onPressed: () => c.respondToPairing(accepted: true),
                        child: const Text('Pair'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (!state.powered)
          const _Note('Bluetooth is off')
        else
          ListTileTheme(
            data: _rows(scheme),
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
                  label('Your devices'),
                  for (final d in paired) row(d),
                ],
                if (found.isNotEmpty) ...[
                  label('Nearby'),
                  for (final d in found) row(d),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _SoundPage extends ConsumerStatefulWidget {
  const _SoundPage({required this.onBack});
  final VoidCallback onBack;

  @override
  ConsumerState<_SoundPage> createState() => _SoundPageState();
}

class _SoundPageState extends ConsumerState<_SoundPage> {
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
      children: [
        if (devices.isEmpty)
          _Note(state.loading ? 'Looking…' : 'No sound outputs')
        else
          ListTileTheme(
            data: _rows(scheme),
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

class _ColoursPage extends ConsumerWidget {
  const _ColoursPage({required this.onBack});
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(materialYouPreferencesProvider);
    final controller = ref.read(materialYouPreferencesProvider.notifier);
    final seed = ref.watch(shellAccentProvider).color.toARGB32();
    final dark =
        MaterialYouScope.of(context).scheme.brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return _DetailPage(
      title: 'Wallpaper colours',
      onBack: onBack,
      children: [
        ListTileTheme(
          data: _rows(scheme),
          child: Column(
            children: [
              for (final style in ColorStyle.values)
                Builder(
                  builder: (context) {
                    final t = MaterialYouTones.from(
                      seed,
                      style: style,
                      dark: dark,
                    );
                    Widget dot(int c) => Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                      ),
                    );
                    return ListTile(
                      selected: style == prefs.colorStyle,
                      leading: SizedBox(
                        width: 56,
                        child: Row(
                          children: [
                            dot(t.primary),
                            dot(t.secondary),
                            dot(t.tertiary),
                          ],
                        ),
                      ),
                      title: Text(style.label),
                      trailing: style == prefs.colorStyle
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () =>
                          controller.update(prefs.copyWith(colorStyle: style)),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PowerPage extends ConsumerWidget {
  const _PowerPage({required this.onBack, required this.handle});
  final VoidCallback onBack;
  final FlyoutHandle handle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionPowerProvider);
    final c = ref.read(sessionPowerProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final confirming = state.confirmationAction;
    const actions = [
      (SessionPowerAction.lock, Icons.lock_outline_rounded, 'Lock'),
      (SessionPowerAction.suspend, Icons.bedtime_outlined, 'Sleep'),
      (SessionPowerAction.logout, Icons.logout_rounded, 'Log out'),
      (SessionPowerAction.reboot, Icons.restart_alt_rounded, 'Restart'),
      (
        SessionPowerAction.powerOff,
        Icons.power_settings_new_rounded,
        'Shut down',
      ),
    ];
    String name(SessionPowerAction a) =>
        actions.firstWhere((e) => e.$1 == a, orElse: () => actions.last).$3;

    return _DetailPage(
      title: 'Power',
      onBack: () {
        if (confirming != null) c.cancelConfirmation();
        onBack();
      },
      error: state.error,
      children: [
        if (confirming != null)
          Card(
            margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            color: scheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${name(confirming)} now? Open apps will close.',
                    style: text.titleSmall?.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: c.cancelConfirmation,
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.error,
                          foregroundColor: scheme.onError,
                        ),
                        onPressed: state.busy
                            ? null
                            : () => unawaited(c.confirm()),
                        child: Text(name(confirming)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ListTileTheme(
          data: _rows(scheme),
          child: Column(
            children: [
              for (final (action, icon, label) in actions)
                if (state.availabilityFor(action).enabled)
                  ListTile(
                    leading: Icon(icon),
                    title: Text(label),
                    enabled: !state.busy,
                    onTap: () {
                      if (!action.requiresConfirmation) handle.close();
                      unawaited(c.request(action));
                    },
                  ),
            ],
          ),
        ),
      ],
    );
  }
}
