import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show
        IconButtonM3E,
        IconButtonM3EShapeVariant,
        IconButtonM3ESize,
        IconButtonM3EVariant,
        IconButtonM3EWidth;

import '../widgets/flyout.dart';
import '../widgets/media_art.dart';
import '../widgets/motion.dart';
import '../widgets/wavy_progress.dart';
import 'bar.dart';
import 'bar_button.dart';

/// Compact airy media pill (`.mpill`): mini rounded album art, track title,
/// inline animated `WavyProgress`, and a sleek compact `IconButtonM3E`
/// play/pause control. Clicking the pill opens the M3E media flyout.
class MediaPill extends ConsumerWidget {
  const MediaPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final playback = ref.watch(services.media).value;
    if (playback == null || !playback.available) return const SizedBox.shrink();
    final bounds = ref.watch(services.monitorBounds(monitorId));
    final strings = services.strings(context);
    final commands = ref.read(services.mediaCommands);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final title = playback.title.isEmpty ? playback.identity : playback.title;
    final art = playback.artUrl.isEmpty ? null : playback.artUrl;
    final artSize = (metrics.pill - 8).clamp(18.0, 28.0);
    final buttonSize = (metrics.pill - 4).clamp(22.0, 32.0);

    return BarFlyout(
      size: const Size(364, 224),
      monitorBounds: bounds,
      debugLabel: 'Material You media',
      contentBuilder: (context, _) => const _MediaPanel(),
      anchorBuilder: (context, open, toggle) => BarButton(
        selected: open,
        label: '${strings.mediaNowPlaying}: $title',
        padding: const EdgeInsets.only(left: 5, right: 3),
        onPressed: toggle,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipOval(
              child: SizedBox.square(
                dimension: artSize,
                child: art == null
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: const Alignment(-0.35, -0.35),
                            radius: 0.95,
                            colors: [
                              scheme.tertiary.withValues(alpha: 0.85),
                              scheme.primaryContainer,
                            ],
                          ),
                        ),
                        child: Icon(
                          Icons.music_note_rounded,
                          size: artSize * 0.62,
                          color: scheme.onPrimaryContainer,
                        ),
                      )
                    : MediaArt(
                        url: art,
                        fallback: ColoredBox(color: scheme.secondaryContainer),
                      ),
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            const SizedBox(
              width: 68,
              child: _LiveProgress(height: 14, amplitude: 1.8, stroke: 2.0),
            ),
            const SizedBox(width: 4),
            Squash(
              scaleX: 0.06,
              scaleY: 0.08,
              child: SizedBox.square(
                dimension: buttonSize,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox.square(
                    dimension: 32,
                    child: OverflowBox(
                      maxWidth: 48,
                      maxHeight: 48,
                      child: IconButtonM3E(
                        variant: IconButtonM3EVariant.standard,
                        size: IconButtonM3ESize.xs,
                        shape: IconButtonM3EShapeVariant.round,
                        isSelected: playback.playing,
                        tooltip: playback.playing
                            ? strings.mediaPause
                            : strings.mediaPlay,
                        onPressed: () => unawaited(commands.playPause()),
                        icon: Icon(
                          Icons.play_arrow_rounded,
                          color: open
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                        ),
                        selectedIcon: Icon(
                          Icons.pause_rounded,
                          color: open
                              ? scheme.onSecondaryContainer
                              : scheme.onSurface,
                        ),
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

/// Ticks the playhead once a second while something plays.
class _LiveProgress extends ConsumerStatefulWidget {
  const _LiveProgress({
    required this.height,
    required this.amplitude,
    required this.stroke,
  });

  final double height;
  final double amplitude;
  final double stroke;

  @override
  ConsumerState<_LiveProgress> createState() => _LiveProgressState();
}

class _LiveProgressState extends ConsumerState<_LiveProgress> {
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final playback = ref.watch(services.media).value;
    final playing = playback?.playing ?? false;
    if (playing && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!playing) {
      _timer?.cancel();
      _timer = null;
    }
    final length = playback?.length ?? Duration.zero;
    final position = playback?.positionAt(DateTime.now()) ?? Duration.zero;
    final value = length <= Duration.zero
        ? 0.0
        : position.inMilliseconds / length.inMilliseconds;
    return WavyProgress(
      value: value,
      moving: playing,
      height: widget.height,
      amplitude: widget.amplitude,
      stroke: widget.stroke,
      wavelength: 13,
    );
  }
}

String _clock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

class _MediaPanel extends ConsumerWidget {
  const _MediaPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final playback = ref.watch(services.media).value;
    final commands = ref.read(services.mediaCommands);
    final strings = services.strings(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (playback == null || !playback.available) return const SizedBox.shrink();
    final art = playback.artUrl.isEmpty ? null : playback.artUrl;
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SpringValue(
                value: playback.playing ? 20 : 12,
                spring: LiquidSprings.stretch,
                builder: (context, r, child) => ClipRRect(
                  borderRadius: BorderRadius.circular(r.clamp(8.0, 28.0)),
                  child: child,
                ),
                child: SizedBox.square(
                  dimension: 68,
                  child: art == null
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(-0.35, -0.35),
                              radius: 1.0,
                              colors: [
                                scheme.tertiary.withValues(alpha: 0.88),
                                scheme.primaryContainer,
                              ],
                            ),
                          ),
                          child: Icon(
                            Icons.music_note_rounded,
                            color: scheme.onPrimaryContainer,
                            size: 28,
                          ),
                        )
                      : MediaArt(
                          url: art,
                          fallback: ColoredBox(
                            color: scheme.secondaryContainer,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      playback.title.isEmpty
                          ? playback.identity
                          : playback.title,
                      style: text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (playback.artistLabel.isNotEmpty)
                      Text(
                        playback.artistLabel,
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _LiveProgress(height: 14, amplitude: 2.8, stroke: 3.2),
          if (playback.length > Duration.zero)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Text(
                    _clock(playback.positionAt(now)),
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _clock(playback.length),
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Squash(
                enabled: playback.canGoPrevious,
                scaleX: 0.06,
                scaleY: 0.08,
                child: IconButtonM3E(
                  tooltip: strings.mediaPrevious,
                  variant: IconButtonM3EVariant.standard,
                  size: IconButtonM3ESize.sm,
                  onPressed: playback.canGoPrevious
                      ? () => unawaited(commands.previous())
                      : null,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
              ),
              const SizedBox(width: 12),
              Squash(
                scaleX: 0.06,
                scaleY: 0.08,
                child: IconButtonM3E(
                  variant: IconButtonM3EVariant.filled,
                  size: IconButtonM3ESize.md,
                  width: IconButtonM3EWidth.wide,
                  shape: playback.playing
                      ? IconButtonM3EShapeVariant.square
                      : IconButtonM3EShapeVariant.round,
                  isSelected: playback.playing,
                  tooltip: playback.playing
                      ? strings.mediaPause
                      : strings.mediaPlay,
                  onPressed: () => unawaited(commands.playPause()),
                  icon: const Icon(Icons.play_arrow_rounded),
                  selectedIcon: const Icon(Icons.pause_rounded),
                ),
              ),
              const SizedBox(width: 12),
              Squash(
                enabled: playback.canGoNext,
                scaleX: 0.06,
                scaleY: 0.08,
                child: IconButtonM3E(
                  tooltip: strings.mediaNext,
                  variant: IconButtonM3EVariant.standard,
                  size: IconButtonM3ESize.sm,
                  onPressed: playback.canGoNext
                      ? () => unawaited(commands.next())
                      : null,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
