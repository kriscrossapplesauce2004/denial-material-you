import 'package:denial_flutter_sdk/glass_configuration.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show IconButtonM3E, IconButtonM3ESize;

import '../color/scheme.dart';
import '../preferences.dart';
import '../widgets/liquid_slider.dart';
import '../widgets/menu.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import 'qs_ddc.dart';
import 'qs_math.dart';

/// Inline Quick Settings subpage for **Appearance, Glass & System Sync**
/// (replacing any standalone Material You Studio window):
/// - 8 M3 `ColorStyle` swatches + `Contrast` (`Standard / Medium / High`)
/// - Dark / Light toggle + optional custom HEX seed input
/// - Glass tuning sliders (`Tint`, `Refraction`) + `Living Rim Light` toggle
/// - Whole-system Chameleon Sync master switch + target checklist (`GTK`,
///   `Qt`, `Terminals`, `Editors`, `Portal`, `Themed Icons`, `Accent Cursor`).
class QsAppearancePage extends ConsumerStatefulWidget {
  const QsAppearancePage({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  ConsumerState<QsAppearancePage> createState() => _QsAppearancePageState();
}

class _QsAppearancePageState extends ConsumerState<QsAppearancePage> {
  late final TextEditingController _seedController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _seedController.text = ref
        .read(materialYouPreferencesProvider)
        .seedOverride;
  }

  @override
  void dispose() {
    _seedController.dispose();
    super.dispose();
  }

  void _applySeed(String raw) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      ref
          .read(materialYouPreferencesProvider.notifier)
          .update(prefs.copyWith(seedOverride: ''));
      return;
    }
    final hex = trimmed.startsWith('#') ? trimmed.substring(1) : trimmed;
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) {
      ref
          .read(materialYouPreferencesProvider.notifier)
          .update(prefs.copyWith(seedOverride: '#${hex.toUpperCase()}'));
    }
  }

  void _toggleSyncGroup(List<String> groupKeys, bool enable) {
    final prefs = ref.read(materialYouPreferencesProvider);
    final current = Set<String>.of(prefs.syncTargets);
    if (enable) {
      current.addAll(groupKeys);
    } else {
      current.removeAll(groupKeys);
    }
    ref
        .read(materialYouPreferencesProvider.notifier)
        .update(prefs.copyWith(syncTargets: current.toList(growable: false)));
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(materialYouPreferencesProvider);
    final controller = ref.read(materialYouPreferencesProvider.notifier);
    final appearance = ref.watch(
      shellSettingsProvider.select((s) => s.appearance),
    );
    final glassMode =
        appearance.transparencyMode == ShellTransparencyMode.glass;
    final dark = glassMode
        ? appearance.glass.appearance == ShellGlassAppearance.dark
        : appearance.colorSchemePreference.effectiveBrightness ==
              Brightness.dark;
    final seed = ref.watch(shellAccentProvider).color.toARGB32();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    const syncGroups = <(String label, List<String> keys)>[
      ('GTK', ['gtk3', 'gtk4']),
      ('Qt', ['qt']),
      ('Terminals', ['kitty', 'foot', 'ghostty', 'alacritty']),
      ('Editors', ['vscode', 'neovim']),
      ('Portal', ['portal']),
    ];

    return _SubpageFrame(
      title: 'Appearance & Sync',
      onBack: widget.onBack,
      trailing: Switch(
        value: dark,
        onChanged: (nextDark) {
          final settings = ref.read(shellSettingsProvider.notifier);
          settings.setColorSchemePreference(
            nextDark
                ? DesktopColorSchemePreference.preferDark
                : DesktopColorSchemePreference.preferLight,
          );
          if (glassMode) {
            settings.setGlassConfiguration(
              appearance.glass.copyWith(
                appearance: nextDark
                    ? ShellGlassAppearance.dark
                    : ShellGlassAppearance.light,
              ),
            );
          }
        },
      ),
      children: [
        _SubpageCard(
          title: 'Palette style',
          trailing: Text(
            qsColorStyleLabel(prefs.colorStyle),
            style: text.labelSmall?.copyWith(color: scheme.primary),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final style in qsOrderedColorStyles.take(8))
                    _StyleMiniChip(
                      style: style,
                      selected: prefs.colorStyle == style,
                      seed: seed,
                      dark: dark,
                      contrast: prefs.contrast.level,
                      onTap: () =>
                          controller.update(prefs.copyWith(colorStyle: style)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final mode in ContrastMode.values) ...[
                    if (mode != ContrastMode.values.first)
                      const SizedBox(width: 6),
                    Expanded(
                      child: _PillChoice(
                        label: mode.label,
                        selected: prefs.contrast == mode,
                        onTap: () =>
                            controller.update(prefs.copyWith(contrast: mode)),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      contextMenuBuilder: shellTextMenu,
                      controller: _seedController,
                      onSubmitted: _applySeed,
                      style: text.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Custom HEX seed (#D0BCFF) or empty',
                        filled: true,
                        fillColor: scheme.onSurface.withValues(alpha: 0.08),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _PillChoice(
                    label: 'Apply',
                    selected: true,
                    onTap: () => _applySeed(_seedController.text),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _SubpageCard(
          title: 'Optical glass',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 40,
                child: LiquidSlider(
                  value: (prefs.tintStrength / 0.25).clamp(0.0, 1.0),
                  icon: Symbols.opacity,
                  label: 'Tint ${(prefs.tintStrength * 100).round()}%',
                  axis: Axis.horizontal,
                  radius: 16,
                  onChanged: (v) => controller.update(
                    prefs.copyWith(tintStrength: (v * 0.25).clamp(0.0, 0.25)),
                  ),
                  onChangeEnd: (v) => controller.update(
                    prefs.copyWith(tintStrength: (v * 0.25).clamp(0.0, 0.25)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 40,
                child: LiquidSlider(
                  value: (prefs.refractionScale / 1.5).clamp(0.0, 1.0),
                  icon: Symbols.blurOn,
                  label: 'Refraction ${(prefs.refractionScale * 100).round()}%',
                  axis: Axis.horizontal,
                  radius: 16,
                  onChanged: (v) => controller.update(
                    prefs.copyWith(refractionScale: (v * 1.5).clamp(0.0, 1.5)),
                  ),
                  onChangeEnd: (v) => controller.update(
                    prefs.copyWith(refractionScale: (v * 1.5).clamp(0.0, 1.5)),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _ToggleLine(
                label: 'Living rim light',
                value: prefs.rimTracking,
                onChanged: (v) =>
                    controller.update(prefs.copyWith(rimTracking: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _SubpageCard(
          title: 'System sync',
          trailing: Switch(
            value: prefs.syncEnabled,
            onChanged: (v) => controller.update(prefs.copyWith(syncEnabled: v)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (label, keys) in syncGroups)
                    _PillChoice(
                      label: label,
                      selected:
                          prefs.syncEnabled &&
                          keys.any((k) => prefs.syncTargets.contains(k)),
                      onTap: prefs.syncEnabled
                          ? () {
                              final active = keys.any(
                                (k) => prefs.syncTargets.contains(k),
                              );
                              _toggleSyncGroup(keys, !active);
                            }
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              _ToggleLine(
                label: 'Themed monochrome icons',
                value: prefs.themedIcons,
                onChanged: (v) =>
                    controller.update(prefs.copyWith(themedIcons: v)),
              ),
              _ToggleLine(
                label: 'Accent cursor',
                value: prefs.accentCursor,
                onChanged: (v) =>
                    controller.update(prefs.copyWith(accentCursor: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Inline Quick Settings subpage for **Night Light / Eye Comfort**
/// (`2700K – 6500K` warm colour temperature slider + Sunset-to-Sunrise schedule).
class QsNightLightPage extends ConsumerWidget {
  const QsNightLightPage({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(materialYouPreferencesProvider);
    final controller = ref.read(materialYouPreferencesProvider.notifier);
    final hook = ref.read(nightLightHookProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    void setTemp(int tempK) {
      final clamped = tempK.clamp(2700, 6500);
      controller.update(prefs.copyWith(nightLightTempK: clamped));
      hook?.call(enabled: prefs.nightLightEnabled, tempK: clamped);
    }

    final normalized = ((prefs.nightLightTempK - 2700) / (6500 - 2700)).clamp(
      0.0,
      1.0,
    );

    return _SubpageFrame(
      title: 'Night light',
      onBack: onBack,
      trailing: Switch(
        value: prefs.nightLightEnabled,
        onChanged: (v) {
          controller.update(prefs.copyWith(nightLightEnabled: v));
          hook?.call(enabled: v, tempK: prefs.nightLightTempK);
        },
      ),
      children: [
        _SubpageCard(
          title: 'Color temperature',
          trailing: Text(
            '${prefs.nightLightTempK} K',
            style: text.labelMedium?.copyWith(
              color: scheme.primary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 44,
                child: LiquidSlider(
                  value: normalized,
                  icon: Symbols.wbTwilight,
                  label: 'Temperature ${prefs.nightLightTempK} K',
                  axis: Axis.horizontal,
                  radius: 18,
                  onChanged: (v) => setTemp((2700 + v * (6500 - 2700)).round()),
                  onChangeEnd: (v) =>
                      setTemp((2700 + v * (6500 - 2700)).round()),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Warm 2700 K',
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    'Neutral 6500 K',
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _SubpageCard(
          title: 'Schedule',
          child: _ToggleLine(
            label: 'Sunset to sunrise',
            value: prefs.nightLightSchedule,
            onChanged: (v) =>
                controller.update(prefs.copyWith(nightLightSchedule: v)),
          ),
        ),
      ],
    );
  }
}

/// Embedded Per-App PipeWire Mixer section appended inside `QsSoundPage`.
class QsPipeWireMixerSection extends ConsumerWidget {
  const QsPipeWireMixerSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streams = ref.watch(pipeWireStreamsProvider);
    final controller = ref.read(pipeWireStreamsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _SubpageCard(
        title: 'App volume',
        child: streams.isEmpty
            ? Text(
                'No active app audio streams',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < streams.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            streams[i].appName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelMedium,
                          ),
                        ),
                        Text(
                          streams[i].muted
                              ? 'Muted'
                              : '${(streams[i].volume * 100).round()}%',
                          style: text.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 36,
                      child: LiquidSlider(
                        value: streams[i].volume.clamp(0.0, 1.0),
                        icon: streams[i].muted
                            ? Symbols.volumeOffFilled
                            : Symbols.volumeUpFilled,
                        label: streams[i].appName,
                        axis: Axis.horizontal,
                        radius: 14,
                        muted: streams[i].muted,
                        onChanged: (v) =>
                            controller.setVolume(streams[i].id, v),
                        onChangeEnd: (v) =>
                            controller.setVolume(streams[i].id, v),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _SubpageFrame extends StatelessWidget {
  const _SubpageFrame({
    required this.title,
    required this.onBack,
    required this.children,
    this.trailing,
  });

  final String title;
  final VoidCallback onBack;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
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
                    size: IconButtonM3ESize.sm,
                    onPressed: onBack,
                    icon: const Icon(Symbols.arrowBack),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
  }
}

class _SubpageCard extends StatelessWidget {
  const _SubpageCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: dark ? 0.09 : 0.07),
        borderRadius: BorderRadius.circular(20),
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
              Expanded(
                child: Text(
                  title,
                  style: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _StyleMiniChip extends StatelessWidget {
  const _StyleMiniChip({
    required this.style,
    required this.selected,
    required this.seed,
    required this.dark,
    required this.contrast,
    required this.onTap,
  });

  final ColorStyle style;
  final bool selected;
  final int seed;
  final bool dark;
  final double contrast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tones = MaterialYouTones.from(
      seed,
      style: style,
      dark: dark,
      contrast: contrast,
    );
    return Squash(
      child: Material(
        color: selected
            ? scheme.secondaryContainer
            : scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Color(tones.primary),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  qsColorStyleLabel(style),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selected
                        ? scheme.onSecondaryContainer
                        : scheme.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillChoice extends StatelessWidget {
  const _PillChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Squash(
      enabled: onTap != null,
      child: Material(
        color: selected
            ? scheme.primary
            : scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToggleLine extends StatelessWidget {
  const _ToggleLine({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
