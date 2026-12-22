import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' show IconData, Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/models.dart';
import 'package:denial_flutter_sdk/popups.dart';
import 'package:denial_flutter_sdk/settings.dart';
import 'package:denial_flutter_sdk/surfaces.dart' show ShellScaleViewport;

import '../state/system_level_hud.dart';

import 'package:denial_flutter_sdk/motion.dart';
import 'package:denial_flutter_sdk/tokens.dart';

import '../state/phone_desk.dart';
import 'google/google_level_popup.dart';
import 'google/google_look.dart';
import 'google/google_slider.dart';
import 'shade/volume_detail_surface.dart';

final _hudPartProvider = Provider<ShellPart>((ref) {
  ref.watch(systemLevelHudProvider.select((hud) => hud != null));
  return ref.read(activeShellPartProvider);
});

class SystemLevelHudLayer extends ConsumerWidget {
  const SystemLevelHudLayer({super.key});

  static const double _height = 74;
  static const double _barClearance = 40;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hud = ref.watch(systemLevelHudProvider);
    final layout = ref.watch(deskDisplayLayoutProvider);
    final output = _outputFor(layout, hud);
    final placement = ref.watch(
      shellSettingsProvider.select((settings) => settings.overlays.systemHud),
    );
    // Unless the user placed the popup themselves, volume and brightness
    // show where Android has them.
    if (placement == const ShellOverlaySettings().systemHud) {
      return _popups(context, ref, layout);
    }
    if (hud == null || output == null || !_mine(context, ref)) {
      return const SizedBox.shrink();
    }

    // Laid out in the shell's own units, drawn that many times as large.
    final shellScale = layout?.shellScaleOf(output.monitorId) ?? 1.0;
    final origin = output.logicalRect.topLeft;
    final rect = ShellScale.toScreen(
      placement.resolve(
        ShellScale.toShell(output.logicalRect, origin, shellScale),
        fixedHeight: _height,
      ),
      origin,
      shellScale,
    );
    if (rect.isEmpty) {
      return const SizedBox.shrink();
    }
    final isBrightness = hud.kind == SystemLevelHudKind.brightness;
    final l10n = context.l10n;
    final call = hud.callVolumeMax != null;

    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: ShellScaleViewport(
          scale: shellScale,
          child: _SystemLevelHudCard(
            level: hud.level,
            limitReached: hud.limitReached,
            revision: hud.revision,
            visible: hud.visible,
            onDismissed: () => ref
                .read(systemLevelHudProvider.notifier)
                .completeDismissal(hud.revision),
            icon: isBrightness
                ? Icons.brightness_6_rounded
                : call
                ? Icons.call_rounded
                : _volumeIcon(hud.level, hud.muted),
            // The icon says what the level is; words only tell screens or a
            // call apart.
            detail: call
                ? l10n.callVolumeTitle
                : isBrightness && (layout?.outputs.length ?? 0) > 1
                ? output.name
                : null,
            semanticLabel: isBrightness
                ? l10n.outputBrightnessSemantics(output.name)
                : call
                ? l10n.callVolumeTitle
                : l10n.outputVolumeSemantics,
          ),
        ),
      ),
    );
  }

  /// Beside a desk, the popup stays with the screen in use when it came up.
  bool _mine(BuildContext context, WidgetRef ref) {
    final part = ShellPart.of(context);
    return part == ShellPart.whole || ref.watch(_hudPartProvider) == part;
  }

  Widget _popups(BuildContext context, WidgetRef ref, DisplayLayout? layout) {
    final shown =
        _outputFor(layout, ref.watch(systemLevelHudProvider)) ??
        layout?.mainOutput;
    if (shown == null) return const SizedBox.shrink();
    final part = ShellPart.of(context);
    return Positioned.fromRect(
      rect: shown.logicalRect,
      child: ShellScaleViewport(
        scale: layout?.shellScaleOf(shown.monitorId) ?? 1.0,
        child: ClipRect(
          child: GoogleLevelPopups(
            // Clear of a bar along the top.
            padding: const EdgeInsets.only(top: _barClearance),
            accepts: (hud) =>
                (part == ShellPart.whole ||
                    ref.read(activeShellPartProvider) == part) &&
                _outputFor(ref.read(deskDisplayLayoutProvider), hud) != null,
            brightnessOutput: (hud) =>
                _outputFor(ref.read(deskDisplayLayoutProvider), hud),
            onVolumeSettings: () => ref
                .read(shellPopupControllerProvider.notifier)
                .show(
                  keyName: 'volume-details',
                  debugLabel: 'Volume details',
                  builder: (_, handle) =>
                      VolumeDetailSurface(onClose: handle.close),
                ),
          ),
        ),
      ),
    );
  }

  DisplayOutput? _outputFor(DisplayLayout? layout, SystemLevelHudState? hud) {
    if (layout == null || hud == null) {
      return null;
    }
    if (hud.kind == SystemLevelHudKind.audio) {
      return layout.mainOutput;
    }
    for (final output in layout.outputs) {
      if (output.monitorId == hud.monitorId) {
        return output;
      }
    }
    return null;
  }

  IconData _volumeIcon(double level, bool muted) {
    if (muted || level <= 0.01) {
      return Icons.volume_off_rounded;
    }
    if (level < 0.5) {
      return Icons.volume_down_rounded;
    }
    return Icons.volume_up_rounded;
  }
}

class _SystemLevelHudCard extends StatelessWidget {
  const _SystemLevelHudCard({
    required this.level,
    required this.limitReached,
    required this.revision,
    required this.visible,
    required this.onDismissed,
    required this.icon,
    required this.semanticLabel,
    this.detail,
  });

  final double level;
  final bool limitReached;
  final int revision;
  final bool visible;
  final VoidCallback onDismissed;
  final IconData icon;
  final String? detail;
  final String semanticLabel;

  static const double _radius = 28;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : Motion.systemLevelHud;
    final percent = (level * 100).round();
    final scheme = GoogleLook.of(context);

    return ClipRect(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: visible ? 1 : 0),
        duration: duration,
        curve: visible
            ? Motion.md3EmphasizedDecelerate
            : Motion.md3EmphasizedAccelerate,
        onEnd: visible ? null : onDismissed,
        builder: (context, progress, child) => FractionalTranslation(
          translation: Offset(0, 1 - progress),
          child: child,
        ),
        child: Semantics(
          container: true,
          role: .status,
          hidden: !visible,
          label: semanticLabel,
          value: context.l10n.percentValue(percent),
          child: RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(_radius),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontFamily: GoogleLook.fontOf(context),
                  color: scheme.onSurface,
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 20, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (detail case final detail?) ...[
                              Text(
                                detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ShellText.base.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: 4),
                            ],
                            _LimitPulse(
                              revision: revision,
                              active: limitReached,
                              child: _LevelProgress(
                                level: level,
                                icon: icon,
                                height: detail == null ? 42 : 36,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 34,
                        child: Text(
                          '$percent',
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          softWrap: false,
                          style: ShellText.base.copyWith(
                            color: scheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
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
  }
}

class _LimitPulse extends StatelessWidget {
  const _LimitPulse({
    required this.revision,
    required this.active,
    required this.child,
  });

  final int revision;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.systemLevelHudLimit;
    return TweenAnimationBuilder<double>(
      key: ValueKey<int?>(active ? revision : null),
      tween: Tween<double>(begin: 0, end: active ? 1 : 0),
      duration: duration,
      curve: Curves.easeInOut,
      builder: (context, progress, child) {
        final pulse = math.sin(progress * math.pi);
        return Transform.scale(scale: 1 + pulse * 0.03, child: child);
      },
      child: child,
    );
  }
}

class _LevelProgress extends StatelessWidget {
  const _LevelProgress({
    required this.level,
    required this.icon,
    required this.height,
  });

  final double level;
  final IconData icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.systemLevelHudValue;
    final colors = GoogleSliderColors.of(context);
    final direction = Directionality.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: level),
      duration: duration,
      // Re-targeting this implicit tween starts from its current rendered
      // value, so rapid hardware-key presses form one continuous glide.
      curve: Motion.md3EmphasizedDecelerate,
      builder: (context, value, _) => SizedBox(
        height: height,
        child: CustomPaint(
          painter: GoogleSliderPainter(
            level: () => value,
            colors: colors,
            axis: Axis.horizontal,
            textDirection: direction,
            icon: icon,
            reversed: direction == TextDirection.rtl,
          ),
        ),
      ),
    );
  }
}
