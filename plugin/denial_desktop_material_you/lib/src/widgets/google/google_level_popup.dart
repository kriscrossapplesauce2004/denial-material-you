import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show IconData, Icons;

import 'package:denial_flutter_sdk/input.dart';
import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart' show DisplayOutput;
import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';

import '../../state/quick_settings.dart';
import '../../state/system_level_hud.dart';
import 'google_look.dart';
import 'google_motion.dart';
import 'google_slider.dart';

/// Android's own numbers for the two popups, which Googlebook OS shares.
abstract final class _Metrics {
  static const double volumeWidth = 60;
  static const double volumeRadius = 30;
  static const double volumePadding = 10;
  static const double volumeSlider = 254;
  static const double volumeSliderWidth = 52;
  static const double volumeButton = 40;
  static const double gap = 8;
  static const double edge = 8;
  static const double brightnessHeight = 48;
  static const double brightnessFrame = 8;
  static const double brightnessMaxWidth = 420;

  /// Both leave three seconds after the last change.
  static const Duration timeout = Duration(seconds: 3);
}

/// What the volume and brightness keys show: the volume panel upright at the
/// right edge, and quick settings' own brightness slider at the top. Both
/// take a finger or the pointer. One replaces the other.
class GoogleLevelPopups extends ConsumerStatefulWidget {
  const GoogleLevelPopups({
    required this.accepts,
    required this.brightnessOutput,
    this.onVolumeSettings,
    this.padding = EdgeInsets.zero,
    super.key,
  });

  /// Whether a change of level shows here, asked when it happens.
  final bool Function(SystemLevelHudState hud) accepts;

  /// The output a brightness change belongs to.
  final DisplayOutput? Function(SystemLevelHudState hud) brightnessOutput;

  /// Opens the Volume page; without it the panel has no button for it.
  final VoidCallback? onVolumeSettings;

  /// Kept clear of bars and cutouts.
  final EdgeInsets padding;

  @override
  ConsumerState<GoogleLevelPopups> createState() => _GoogleLevelPopupsState();
}

class _GoogleLevelPopupsState extends ConsumerState<GoogleLevelPopups>
    with TickerProviderStateMixin {
  late final AnimationController _volume = _controller();
  late final AnimationController _brightness = _controller();

  /// Pushes the panel past its place when a key finds the level at its end.
  late final AnimationController _bump = AnimationController.unbounded(
    vsync: this,
  );
  Timer? _hideTimer;
  int _revision = 0;
  bool _held = false;
  SystemLevelHudState? _audio;
  SystemLevelHudState? _light;
  DisplayOutput? _output;
  double _audioLevel = 0;
  double _lightLevel = 0;
  int? _lastCallStep;

  AnimationController _controller() =>
      AnimationController(vsync: this)..addStatusListener((_) {
        // Mounted only while it shows or leaves.
        if (mounted) setState(() {});
      });

  @override
  void dispose() {
    _hideTimer?.cancel();
    _volume.dispose();
    _brightness.dispose();
    _bump.dispose();
    super.dispose();
  }

  void _show(AnimationController controller, bool shown) {
    final target = shown ? 1.0 : 0.0;
    if (controller.value == target && !controller.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.value = target;
      return;
    }
    controller.animateTo(
      target,
      duration: Motion.scaled(Duration(milliseconds: shown ? 300 : 200)),
      curve: shown
          ? Motion.md3EmphasizedDecelerate
          : Motion.md3EmphasizedAccelerate,
    );
  }

  void _present(SystemLevelHudState hud) {
    if (!hud.visible || hud.revision == _revision) return;
    _revision = hud.revision;
    if (!widget.accepts(hud)) return;
    final audio = hud.kind == SystemLevelHudKind.audio;
    setState(() {
      if (audio) {
        // A call has its own level: a hold on the media level ends with it.
        if (_held && _audio?.callVolumeMax != hud.callVolumeMax) {
          if (_audio?.callVolumeMax == null) {
            ref.read(quickSettingsProvider.notifier).endVolumeInteraction();
          }
          _held = false;
        }
        _audio = hud;
        _lastCallStep = null;
        // The finger owns the level while it is down.
        if (!_held) _audioLevel = hud.level;
      } else {
        _light = hud;
        _output = widget.brightnessOutput(hud);
        if (!_held) _lightLevel = hud.level;
      }
    });
    _show(_volume, audio);
    _show(_brightness, !audio);
    if (hud.limitReached && !MediaQuery.disableAnimationsOf(context)) {
      _bump.animateWith(
        SpringSimulation(
          GoogleSprings.fast,
          _bump.value,
          0,
          hud.level > 0.5 ? 260 : -260,
        ),
      );
    }
    _armHide();
  }

  void _armHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_Metrics.timeout, () {
      if (mounted && !_held) _dismiss();
    });
  }

  void _dismiss() {
    _hideTimer?.cancel();
    _show(_volume, false);
    _show(_brightness, false);
  }

  void _hold() {
    _held = true;
    _hideTimer?.cancel();
  }

  void _release() {
    _held = false;
    _armHide();
  }

  void _tickAtLimit(double from, double to) {
    if (from != to && (to <= 0 || to >= 1)) {
      ref.read(hapticsServiceProvider).tick();
    }
  }

  void _setVolume(double level, {required bool commit}) {
    _tickAtLimit(_audioLevel, level);
    final maximum = _audio?.callVolumeMax;
    if (maximum != null) {
      final step = (level * maximum).round();
      setState(() => _audioLevel = step / maximum);
      if (_lastCallStep != step) {
        _lastCallStep = step;
        ref.read(denialBridgeProvider).setCallVolume(step);
      }
      return;
    }
    setState(() => _audioLevel = level);
    final controller = ref.read(quickSettingsProvider.notifier);
    if (commit) {
      controller.commitDashboardVolume(level);
    } else {
      controller.setDashboardVolume(level);
    }
  }

  void _setBrightness(double level, {required bool commit}) {
    final output = _output;
    if (output == null) return;
    _tickAtLimit(_lightLevel, level);
    setState(() => _lightLevel = level);
    final controller = ref.read(displayBrightnessProvider.notifier);
    if (commit) {
      controller.commitLevel(output, level);
    } else {
      controller.setLevel(output, level);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SystemLevelHudState?>(systemLevelHudProvider, (_, hud) {
      if (hud != null) _present(hud);
    });
    final audio = _volume.isDismissed ? null : _audio;
    final light = _brightness.isDismissed ? null : _light;
    if (audio == null && light == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        fit: StackFit.expand,
        children: [
          if (audio != null) _volumePanel(context, constraints.biggest, audio),
          if (light != null) _brightnessPanel(context, constraints.biggest),
        ],
      ),
    );
  }

  Widget _volumePanel(
    BuildContext context,
    Size area,
    SystemLevelHudState hud,
  ) {
    final scheme = GoogleLook.of(context);
    final l10n = context.l10n;
    final call = hud.callVolumeMax != null;
    final muted = !call && hud.muted;
    final level = muted ? 0.0 : _audioLevel;
    final label = call ? l10n.callVolumeTitle : l10n.outputVolumeSemantics;
    final onSettings = call ? null : widget.onVolumeSettings;
    final buttons = (call ? 0 : 1) + (onSettings == null ? 0 : 1);
    final chrome =
        _Metrics.volumePadding * 2 +
        buttons * (_Metrics.volumeButton + _Metrics.gap);
    final room =
        area.height - widget.padding.vertical - _Metrics.edge * 2 - chrome;
    final slider = math.min(_Metrics.volumeSlider, math.max(80.0, room));
    final IconData icon = call
        ? Icons.call_rounded
        : level <= 0.01
        ? Icons.music_off_rounded
        : Icons.music_note_rounded;
    return Positioned(
      right: widget.padding.right + _Metrics.edge,
      top: widget.padding.top,
      bottom: widget.padding.bottom,
      width: _Metrics.volumeWidth,
      child: Align(
        child: _Entrance(
          motion: _volume,
          bump: _bump,
          bumpAxis: const Offset(0, -1),
          offset: const Offset(_Metrics.volumeWidth + _Metrics.edge, 0),
          child: ShellInputRegion(
            debugLabel: 'Volume',
            active: !_volume.isDismissed,
            child: Semantics(
              container: true,
              liveRegion: true,
              label: label,
              value: l10n.percentCompact((level * 100).round()),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(_Metrics.volumeRadius),
                  boxShadow: _shadow,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: _Metrics.volumePadding,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(width: _Metrics.volumeWidth),
                      if (!call) ...[
                        _PopupButton(
                          label: l10n.settingsShortcutActionVolumeMute,
                          icon: muted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          active: muted,
                          toggled: muted,
                          gapBelow: true,
                          onPressed: () {
                            ref
                                .read(quickSettingsProvider.notifier)
                                .setMuted(!muted);
                            _armHide();
                          },
                        ),
                      ],
                      SizedBox(
                        width: _Metrics.volumeSliderWidth,
                        height: slider,
                        child: GoogleSlider(
                          axis: Axis.vertical,
                          icon: icon,
                          trackInset: 6,
                          value: level,
                          onChangeStart: () {
                            _hold();
                            if (!call) {
                              ref
                                  .read(quickSettingsProvider.notifier)
                                  .beginVolumeInteraction();
                            }
                          },
                          onChanged: (level) =>
                              _setVolume(level, commit: false),
                          onChangeEnd: (level) {
                            _setVolume(level, commit: true);
                            _release();
                          },
                        ),
                      ),
                      if (onSettings != null) ...[
                        _PopupButton(
                          label: l10n.quickSettingsMoreSettings,
                          icon: Icons.more_horiz_rounded,
                          active: true,
                          onPressed: () {
                            _dismiss();
                            onSettings();
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _brightnessPanel(BuildContext context, Size area) {
    final scheme = GoogleLook.of(context);
    const height = _Metrics.brightnessHeight + _Metrics.brightnessFrame * 2;
    final available =
        area.width - widget.padding.horizontal - _Metrics.edge * 2;
    return Positioned(
      top: widget.padding.top + _Metrics.edge,
      left: widget.padding.left,
      right: widget.padding.right,
      height: height,
      child: Center(
        child: SizedBox(
          width: math.min(available, _Metrics.brightnessMaxWidth),
          child: _Entrance(
            motion: _brightness,
            bump: _bump,
            bumpAxis: const Offset(1, 0),
            offset: const Offset(0, -height),
            child: ShellInputRegion(
              debugLabel: 'Brightness',
              active: !_brightness.isDismissed,
              child: Semantics(
                container: true,
                liveRegion: true,
                label: context.l10n.brightnessTitle,
                value: context.l10n.percentCompact((_lightLevel * 100).round()),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(height / 2),
                    boxShadow: _shadow,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: _Metrics.brightnessFrame * 2,
                      vertical: _Metrics.brightnessFrame,
                    ),
                    child: GoogleSlider(
                      icon: Icons.brightness_medium_outlined,
                      iconAtEnd: true,
                      showsLevelWhileHeld: true,
                      value: _lightLevel,
                      onChangeStart: _hold,
                      onChanged: (level) =>
                          _setBrightness(level, commit: false),
                      onChangeEnd: (level) {
                        _setBrightness(level, commit: true);
                        _release();
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const List<BoxShadow> _shadow = [
  BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 3)),
];

/// Slides in from an edge as it fades in, and back out.
class _Entrance extends StatelessWidget {
  const _Entrance({
    required this.motion,
    required this.bump,
    required this.bumpAxis,
    required this.offset,
    required this.child,
  });

  final Animation<double> motion;
  final Animation<double> bump;
  final Offset bumpAxis;
  final Offset offset;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([motion, bump]),
    child: RepaintBoundary(child: child),
    builder: (context, child) => Transform.translate(
      offset: offset * (1 - motion.value) + bumpAxis * bump.value,
      child: Transform.scale(
        scale: 0.88 + 0.12 * motion.value,
        child: Opacity(
          opacity: motion.value.clamp(0.0, 1.0).toDouble(),
          child: child,
        ),
      ),
    ),
  );
}

class _PopupButton extends StatelessWidget {
  const _PopupButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onPressed,
    this.toggled,
    this.gapBelow = false,
  });

  final String label;
  final IconData icon;
  final bool active;
  final bool? toggled;

  /// Which side the slider is on: the gap to it takes taps too, so that a
  /// thumb has the panel's whole width by 48.
  final bool gapBelow;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return Semantics(
      button: true,
      toggled: toggled,
      label: label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: SizedBox(
            width: _Metrics.volumeWidth,
            height: _Metrics.volumeButton + _Metrics.gap,
            child: Align(
              alignment: gapBelow
                  ? Alignment.topCenter
                  : Alignment.bottomCenter,
              child: GoogleSurface(
                width: _Metrics.volumeButton,
                height: _Metrics.volumeButton,
                color: active ? scheme.primary : scheme.surfaceContainerHighest,
                radius: active ? 14 : _Metrics.volumeButton / 2,
                child: Icon(
                  icon,
                  size: 20,
                  color: active ? scheme.onPrimary : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
