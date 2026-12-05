import 'dart:async';

import 'package:denial_flutter_sdk/glass_configuration.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/state.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:denial_flutter_sdk/wallpaper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../preferences.dart';
import '../widgets/motion.dart';
import '../widgets/water_reveal.dart';
import 'qs_math.dart';

/// 3x2 Quick Toggle tile grid matching `desk-qs.png`, wired to live Denial
/// services and Material You preferences, plus an inline `SpringHeight`
/// Appearance picker for switching `ColorStyle` and `ContrastMode` live.
class QsToggleGridSection extends ConsumerStatefulWidget {
  const QsToggleGridSection({
    required this.onOpenSound,
    required this.onPowerProfileChanged,
    super.key,
  });

  final VoidCallback onOpenSound;
  final ValueChanged<String?> onPowerProfileChanged;

  @override
  ConsumerState<QsToggleGridSection> createState() =>
      _QsToggleGridSectionState();
}

class _QsToggleGridSectionState extends ConsumerState<QsToggleGridSection> {
  var _appearanceExpanded = false;

  @override
  Widget build(BuildContext context) {
    final dnd = ref.watch(
      desktopNotificationsProvider.select((s) => s.doNotDisturb),
    );
    final appearance = ref.watch(
      shellSettingsProvider.select((s) => s.appearance),
    );
    // Same rule Denial uses for the shell: glass mode follows the glass
    // appearance, otherwise the colour-scheme preference.
    final glassMode =
        appearance.transparencyMode == ShellTransparencyMode.glass;
    final dark = glassMode
        ? appearance.glass.appearance == ShellGlassAppearance.dark
        : appearance.colorSchemePreference.effectiveBrightness ==
              Brightness.dark;
    final prefs = ref.watch(materialYouPreferencesProvider);
    final touchActive =
        prefs.touchDensity ?? MaterialYouScope.of(context).density.touch;
    final activeAudioCount = ref.watch(
      audioDevicesProvider.select(
        (s) => s.devices.where((d) => d.available).length,
      ),
    );

    final tiles = <Widget>[
      _QsWaterTile(
        icon: dnd
            ? Icons.do_not_disturb_on_rounded
            : Icons.do_not_disturb_off_outlined,
        label: 'Do not disturb',
        on: dnd,
        onTap: () => ref
            .read(desktopNotificationsProvider.notifier)
            .toggleDoNotDisturb(),
      ),
      _QsWaterTile(
        icon: dark ? Icons.dark_mode_rounded : Icons.light_mode_outlined,
        label: 'Dark theme',
        on: dark,
        onTap: () {
          final settings = ref.read(shellSettingsProvider.notifier);
          // Apps follow the colour-scheme preference; the shell follows glass.
          settings.setColorSchemePreference(
            dark
                ? DesktopColorSchemePreference.preferLight
                : DesktopColorSchemePreference.preferDark,
          );
          if (glassMode) {
            settings.setGlassConfiguration(
              appearance.glass.copyWith(
                appearance: dark
                    ? ShellGlassAppearance.light
                    : ShellGlassAppearance.dark,
              ),
            );
          }
        },
      ),
      _QsWaterTile(
        icon: _appearanceExpanded
            ? Icons.palette_rounded
            : Icons.palette_outlined,
        label: 'Appearance',
        on: _appearanceExpanded,
        onTap: () => setState(() => _appearanceExpanded = !_appearanceExpanded),
      ),
      _QsWaterTile(
        icon: touchActive ? Icons.touch_app_rounded : Icons.touch_app_outlined,
        label: 'Touch mode',
        on: touchActive,
        onTap: () => ref
            .read(materialYouPreferencesProvider.notifier)
            .update(prefs.copyWith(touchDensity: !touchActive)),
      ),
      _QsPowerModeTile(onProfileChanged: widget.onPowerProfileChanged),
      _QsWaterTile(
        icon: activeAudioCount > 1
            ? Icons.speaker_group_rounded
            : Icons.speaker_group_outlined,
        label: 'Sound output',
        on: false,
        onTap: widget.onOpenSound,
      ),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var row = 0; row < QsLayoutMetrics.gridRows; row++) ...[
          if (row > 0) const SizedBox(height: QsLayoutMetrics.gap),
          Row(
            children: [
              for (var col = 0; col < QsLayoutMetrics.gridColumns; col++) ...[
                if (col > 0) const SizedBox(width: QsLayoutMetrics.gap),
                Expanded(child: tiles[row * QsLayoutMetrics.gridColumns + col]),
              ],
            ],
          ),
        ],
        SpringHeight(
          spring: LiquidSprings.layout,
          child: _appearanceExpanded
              ? const Padding(
                  padding: EdgeInsets.only(top: QsLayoutMetrics.gap),
                  child: _InlineAppearancePicker(),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _QsPowerModeTile extends ConsumerStatefulWidget {
  const _QsPowerModeTile({required this.onProfileChanged});

  final ValueChanged<String?> onProfileChanged;

  @override
  ConsumerState<_QsPowerModeTile> createState() => _QsPowerModeTileState();
}

class _QsPowerModeTileState extends ConsumerState<_QsPowerModeTile> {
  String? _profile;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final value = await ref.read(powerProfileServiceProvider).read();
    final normalized = PowerProfile.normalize(value);
    if (!mounted) return;
    setState(() => _profile = normalized);
    widget.onProfileChanged(normalized);
  }

  Future<void> _cycle() async {
    final current = _profile;
    if (current == null || _busy) return;
    final next = PowerProfile.next(current);
    setState(() => _busy = true);
    final service = ref.read(powerProfileServiceProvider);
    await service.write(next);
    final now = PowerProfile.normalize(await service.read());
    if (!mounted) return;
    final resolved = now ?? current;
    setState(() {
      _busy = false;
      _profile = resolved;
    });
    widget.onProfileChanged(resolved);
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final (icon, label) = switch (profile) {
      PowerProfile.powerSave => (
        Icons.energy_savings_leaf_rounded,
        'Power saver',
      ),
      PowerProfile.performance => (Icons.speed_rounded, 'Performance'),
      PowerProfile.balanced => (Icons.balance_rounded, 'Balanced'),
      _ => (Icons.battery_saver_rounded, 'Power mode'),
    };
    return _QsWaterTile(
      icon: icon,
      label: label,
      on: profile != null && profile != PowerProfile.balanced,
      busy: _busy,
      onTap: profile == null ? null : () => unawaited(_cycle()),
    );
  }
}

/// Compact 3x2 toggle tile matching `desk-qs.png`: `84 px` tall, `20 px`
/// radius, glowing luminous tinted glass card when active, centered `48x40`
/// `WaterFillSurface` icon badge, and crisp 1-line centered label underneath.
class _QsWaterTile extends StatelessWidget {
  const _QsWaterTile({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String label;
  final bool on;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;
    // As in the mockup the tile itself never changes; the icon does, from a
    // soft circle to a filled squircle.
    final cardBg = scheme.onSurface.withValues(alpha: dark ? 0.07 : 0.06);
    const cardRim = Colors.transparent;

    return Semantics(
      button: true,
      toggled: on,
      enabled: !busy && onTap != null,
      label: label,
      child: Squash(
        enabled: !busy && onTap != null,
        child: SizedBox(
          height: QsLayoutMetrics.gridTileHeight,
          child: Material(
            color: cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                QsLayoutMetrics.gridTileRadius,
              ),
              side: BorderSide(color: cardRim, width: 0.75),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: busy ? null : onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: WaterFillSurface(
                        active: on,
                        offRadius: 20,
                        onRadius: 12,
                        borderColor: Colors.transparent,
                        offColor: scheme.onSurface.withValues(
                          alpha: dark ? 0.12 : 0.10,
                        ),
                        onColor: scheme.primary,
                        child: Center(
                          child: Icon(
                            icon,
                            size: 20,
                            color: on
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      busy ? 'Working…' : label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: text.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
                        color: on ? scheme.onSurface : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline `SpringHeight` style & contrast picker allowing live switching of
/// every Material 3 `ColorStyle` variant and `ContrastMode` right inside QS.
class _InlineAppearancePicker extends ConsumerWidget {
  const _InlineAppearancePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(materialYouPreferencesProvider);
    final controller = ref.read(materialYouPreferencesProvider.notifier);
    final seed = ref.watch(shellAccentProvider).color.toARGB32();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: dark ? 0.08 : 0.06),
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
              Icon(Icons.palette_rounded, size: 16, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                'Wallpaper style',
                style: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              Text(
                qsColorStyleLabel(prefs.colorStyle),
                style: text.labelSmall?.copyWith(color: scheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var row = 0; row < 3; row++) ...[
            if (row > 0) const SizedBox(height: 6),
            Row(
              children: [
                for (var col = 0; col < 3; col++) ...[
                  if (col > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _StyleSwatchChip(
                      style: qsOrderedColorStyles[row * 3 + col],
                      selected:
                          qsOrderedColorStyles[row * 3 + col] ==
                          prefs.colorStyle,
                      seed: seed,
                      dark: dark,
                      contrast: prefs.contrast.level,
                      onTap: () => controller.update(
                        prefs.copyWith(
                          colorStyle: qsOrderedColorStyles[row * 3 + col],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Contrast',
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    for (final mode in ContrastMode.values) ...[
                      if (mode != ContrastMode.values.first)
                        const SizedBox(width: 6),
                      Expanded(
                        child: _ContrastChip(
                          label: mode.label,
                          selected: prefs.contrast == mode,
                          onTap: () =>
                              controller.update(prefs.copyWith(contrast: mode)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StyleSwatchChip extends StatelessWidget {
  const _StyleSwatchChip({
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
    final text = Theme.of(context).textTheme;
    final tones = MaterialYouTones.from(
      seed,
      style: style,
      dark: dark,
      contrast: contrast,
    );

    Widget dot(int argb) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: Color(argb), shape: BoxShape.circle),
    );

    return Squash(
      scaleX: 0.04,
      scaleY: 0.06,
      child: Material(
        color: selected
            ? scheme.secondaryContainer
            : scheme.onSurface.withValues(alpha: dark ? 0.07 : 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected
                ? scheme.primary.withValues(alpha: 0.55)
                : Colors.transparent,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    dot(tones.primary),
                    const SizedBox(width: 3),
                    dot(tones.secondary),
                    const SizedBox(width: 3),
                    dot(tones.tertiary),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  qsColorStyleLabel(style),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    fontSize: 11,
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

class _ContrastChip extends StatelessWidget {
  const _ContrastChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Squash(
      scaleX: 0.04,
      scaleY: 0.06,
      child: Material(
        color: selected
            ? scheme.primary
            : scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 28,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(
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
