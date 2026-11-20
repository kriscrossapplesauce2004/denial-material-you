import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/flyout.dart';
import '../widgets/wavy_progress.dart';
import 'bar.dart';
import 'bar_button.dart';

/// What is playing, with a wavy line for how far along it is. Play and pause
/// sit in the pill; the rest opens below it.
class MediaPill extends ConsumerWidget {
  const MediaPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final playback = ref.watch(services.media).value;
    if (playback == null || !playback.available) return const SizedBox();
    final bounds = ref.watch(services.monitorBounds(monitorId));
    final strings = services.strings(context);
    final commands = ref.read(services.mediaCommands);
    final metrics = BarMetrics.of(context);
    final title = playback.title.isEmpty ? playback.identity : playback.title;

    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: BarFlyout(
        size: const Size(360, 196),
        monitorBounds: bounds,
        debugLabel: 'Material You media',
        contentBuilder: (context, _) => const _MediaPanel(),
        anchorBuilder: (context, open, toggle) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: metrics.pill,
              child: IconButton(
                padding: EdgeInsets.zero,
                iconSize: metrics.icon,
                tooltip: playback.playing
                    ? strings.mediaPause
                    : strings.mediaPlay,
                onPressed: () => unawaited(commands.playPause()),
                icon: Icon(
                  playback.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
              ),
            ),
            BarButton(
              selected: open,
              label: '${strings.mediaNowPlaying}: $title',
              padding: const EdgeInsets.only(left: 4, right: 10),
              onPressed: toggle,
              child: SizedBox(
                width: 132,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.labelMedium),
                    _LiveProgress(height: 6, amplitude: 1.4, stroke: 2),
                  ],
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
      wavelength: 14,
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
    if (playback == null || !playback.available) return const SizedBox();
    final art = playback.artUrl.startsWith('file://')
        ? Uri.parse(playback.artUrl).toFilePath()
        : null;
    final now = DateTime.now();
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 64,
                  child: art == null
                      ? ColoredBox(
                          color: scheme.secondaryContainer,
                          child: Icon(
                            Icons.music_note_rounded,
                            color: scheme.onSecondaryContainer,
                            size: 28,
                          ),
                        )
                      : _ArtImage(path: art),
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
          const SizedBox(height: 12),
          const _LiveProgress(height: 12, amplitude: 2.5, stroke: 4),
          if (playback.length > Duration.zero)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                children: [
                  Text(
                    _clock(playback.positionAt(now)),
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _clock(playback.length),
                    style: text.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: strings.mediaPrevious,
                onPressed: playback.canGoPrevious
                    ? () => unawaited(commands.previous())
                    : null,
                icon: const Icon(Icons.skip_previous_rounded),
              ),
              const SizedBox(width: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(72, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      playback.playing ? 12 : 20,
                    ),
                  ),
                ),
                onPressed: () => unawaited(commands.playPause()),
                child: Icon(
                  playback.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  semanticLabel: playback.playing
                      ? strings.mediaPause
                      : strings.mediaPlay,
                ),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: strings.mediaNext,
                onPressed: playback.canGoNext
                    ? () => unawaited(commands.next())
                    : null,
                icon: const Icon(Icons.skip_next_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArtImage extends ConsumerWidget {
  const _ArtImage({required this.path});
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ShellServicesScope.of(context);
    final bytes = ref.watch(services.imageBytes(path)).value;
    if (bytes == null) {
      return ColoredBox(
        color: Theme.of(context).colorScheme.secondaryContainer,
      );
    }
    return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
  }
}
