import 'package:material_ui/material_ui.dart' show ColorScheme, IconData, Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/state.dart';

import '../../desktop/settings_application.dart';
import '../../state/quick_settings.dart';
import '../../state/reference_shell_controller.dart';
import '../connectivity/mobile_connection_dialog.dart';
import '../google/google_look.dart';
import '../google/google_slider.dart';
import '../notification_open.dart';
import 'quick_settings_tiles.dart';
import 'shade_page.dart';
import 'shade_reference_geometry.dart';

/// Googlebook's Volume page: where sound plays and how loud, the microphone,
/// and the level of each app that plays now.
class VolumeDetailSurface extends ConsumerStatefulWidget {
  const VolumeDetailSurface({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  ConsumerState<VolumeDetailSurface> createState() =>
      _VolumeDetailSurfaceState();
}

class _VolumeDetailSurfaceState extends ConsumerState<VolumeDetailSurface> {
  bool _choosingOutput = false;
  bool _choosingInput = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(audioDevicesProvider.notifier).refresh();
      ref.read(appAudioProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) => ShadeDialogFrame(
    height: null,
    builder: (context, constraints) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ShadePageHeader(
          title: context.l10n.volumeTitle,
          onBack: widget.onClose,
          onSettings: () {
            if (ref.read(referenceShellProvider).lockLayerVisible) return;
            widget.onClose();
            ref.read(referenceShellProvider.notifier).closeQuickSettings();
            openApplication(ref, denialSettingsApplication);
          },
        ),
        Flexible(
          child: SingleChildScrollView(
            primary: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_output(), _input(), _apps()],
            ),
          ),
        ),
      ],
    ),
  );

  Widget _output() {
    final devices = ref.watch(audioDevicesProvider);
    final (volume, muted) = ref.watch(
      quickSettingsProvider.select((state) => (state.volume, state.muted)),
    );
    final controller = ref.read(quickSettingsProvider.notifier);
    return _Card(
      heading: 'Output',
      title: 'Audio will play on',
      icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
      muted: muted,
      device:
          devices.activeDevice?.description ??
          (devices.loading
              ? context.l10n.commonLoading
              : context.l10n.desktopNoAudioOutputDevices),
      expanded: _choosingOutput,
      onExpand: devices.devices.length < 2
          ? null
          : () => setState(() => _choosingOutput = !_choosingOutput),
      choices: _choosingOutput ? devices.devices : const [],
      onChoose: (device) {
        setState(() => _choosingOutput = false);
        ref.read(audioDevicesProvider.notifier).select(device.name);
      },
      slider: _Level(
        label: context.l10n.volumeTitle,
        icon: muted ? Icons.music_off_rounded : Icons.music_note_rounded,
        value: volume == null
            ? null
            : muted
            ? 0
            : volume,
        muted: muted,
        onMute: volume == null ? null : () => controller.setMuted(!muted),
        onChangeStart: controller.beginVolumeInteraction,
        onChanged: controller.setDashboardVolume,
        onChangeEnd: controller.commitDashboardVolume,
      ),
    );
  }

  Widget _input() {
    final input = ref.watch(microphonesProvider);
    if (input == null || input.devices.isEmpty) return const SizedBox.shrink();
    final controller = ref.read(microphonesProvider.notifier);
    final active = input.devices.where((device) => device.active).firstOrNull;
    return _Card(
      heading: 'Input',
      title: 'Current mic is',
      icon: input.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
      muted: input.muted,
      device: active?.description ?? context.l10n.commonUnavailable,
      expanded: _choosingInput,
      onExpand: input.devices.length < 2
          ? null
          : () => setState(() => _choosingInput = !_choosingInput),
      choices: _choosingInput ? input.devices : const [],
      onChoose: (device) {
        setState(() => _choosingInput = false);
        controller.select(device);
      },
      slider: _Level(
        label: 'Microphone',
        mutedIcon: Icons.mic_off_rounded,
        icon: input.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
        value: input.muted ? 0 : input.level,
        muted: input.muted,
        onMute: () => controller.setMuted(!input.muted),
        onChanged: (level) {
          if (input.muted) controller.setMuted(false);
          controller.setLevel(level);
        },
        onChangeEnd: controller.setLevel,
      ),
    );
  }

  Widget _apps() {
    final streams = ref.watch(
      appAudioProvider.select((state) => state.streams),
    );
    if (streams.isEmpty) return const SizedBox.shrink();
    final controller = ref.read(appAudioProvider.notifier);
    final scheme = GoogleLook.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 6, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: _Heading('Apps'),
          ),
          for (final stream in streams) ...[
            Text(
              stream.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _titleStyle(scheme),
            ),
            _Level(
              label: stream.name,
              icon: stream.muted
                  ? Icons.music_off_rounded
                  : Icons.music_note_rounded,
              value: stream.muted ? 0 : stream.level,
              muted: stream.muted,
              onMute: () => controller.setMuted(stream.id, !stream.muted),
              onChanged: (level) => controller.setVolume(stream.id, level),
              onChangeEnd: (level) => controller.commitVolume(stream.id, level),
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: const Offset(-12, 0),
    child: ShadePageSection(title),
  );
}

TextStyle _titleStyle(ColorScheme scheme) => TextStyle(
  color: scheme.onSurface,
  fontSize: 15,
  height: 1.25,
  fontWeight: FontWeight.w500,
  decoration: TextDecoration.none,
);

/// A device in use, the others to choose from, and its level.
class _Card extends StatelessWidget {
  const _Card({
    required this.heading,
    required this.title,
    required this.icon,
    required this.muted,
    required this.device,
    required this.expanded,
    required this.onExpand,
    required this.choices,
    required this.onChoose,
    required this.slider,
  });

  final String heading;
  final String title;
  final IconData icon;
  final bool muted;
  final String device;
  final bool expanded;
  final VoidCallback? onExpand;
  final List<AudioDevice> choices;
  final ValueChanged<AudioDevice> onChoose;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    final scale = ShadeReferenceGeometry.inverseScaleOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 6, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Heading(heading),
            Semantics(
              button: onExpand != null,
              expanded: onExpand == null ? null : expanded,
              label: '$title $device',
              onTap: onExpand,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onExpand,
                child: ExcludeSemantics(
                  child: Row(
                    children: [
                      SizedBox(
                        height: 48,
                        child: Icon(
                          icon,
                          size: 24 * scale,
                          color: muted
                              ? scheme.onSurfaceVariant
                              : scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 13,
                                height: 1.25,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            Text(
                              device,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _titleStyle(scheme),
                            ),
                          ],
                        ),
                      ),
                      if (onExpand != null)
                        Icon(
                          expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 22 * scale,
                          color: scheme.onSurface,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            for (final choice in choices)
              if (!choice.active)
                Semantics(
                  button: true,
                  enabled: choice.available,
                  label: choice.description,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: choice.available ? () => onChoose(choice) : null,
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: 48,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Padding(
                            padding: const EdgeInsetsDirectional.only(
                              start: 56,
                            ),
                            child: Text(
                              choice.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _titleStyle(scheme).copyWith(
                                fontWeight: FontWeight.w400,
                                color: scheme.onSurface.withValues(
                                  alpha: choice.available ? 1 : 0.4,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            const SizedBox(height: 6),
            slider,
          ],
        ),
      ),
    );
  }
}

/// A level with its mute button beside it.
class _Level extends StatelessWidget {
  const _Level({
    required this.label,
    required this.icon,
    required this.value,
    required this.muted,
    required this.onMute,
    required this.onChanged,
    this.mutedIcon = Icons.volume_off_rounded,
    required this.onChangeEnd,
    this.onChangeStart,
  });

  final String label;
  final IconData icon;
  final double? value;
  final bool muted;
  final VoidCallback? onMute;

  /// Marks the mute button.
  final IconData mutedIcon;
  final VoidCallback? onChangeStart;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final scheme = GoogleLook.of(context);
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: label,
              child: GoogleSlider(
                icon: icon,
                iconAtEnd: true,
                iconSize: 20 * ShadeReferenceGeometry.inverseScaleOf(context),
                value: value,
                onChangeStart: onChangeStart,
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ),
          const SizedBox(width: 8),
          QuickSettingsIconButton(
            label: '${context.l10n.settingsShortcutActionVolumeMute}: $label',
            icon: mutedIcon,
            toggled: muted,
            extent: 40,
            iconSize: 20,
            fill: muted ? scheme.primary : scheme.surfaceContainerHighest,
            color: muted ? scheme.onPrimary : scheme.onSurface,
            onPressed: onMute ?? () {},
          ),
        ],
      ),
    );
  }
}
