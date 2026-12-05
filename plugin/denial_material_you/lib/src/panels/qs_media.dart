import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show IconButtonM3E, IconButtonM3ESize, IconButtonM3EVariant;

import '../widgets/media_art.dart';
import '../widgets/motion.dart';
import '../widgets/wavy_progress.dart';
import 'qs_math.dart';

/// Bottom embedded media card matching `desk-qs.png`:
/// - `20 px` corner-radius translucent inner card
/// - `48 px` rounded-squircle blurred album art on the left
/// - Bold title, subtle artist subtitle, and real M3E wavy progress in center
/// - Previous `IconButtonM3E`, expressive morphing lavender squircle<->circle
///   Play/Pause button, and Next `IconButtonM3E` on the right.
class QsMediaCard extends ConsumerStatefulWidget {
  const QsMediaCard({super.key});

  @override
  ConsumerState<QsMediaCard> createState() => _QsMediaCardState();
}

class _QsMediaCardState extends ConsumerState<QsMediaCard> {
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
    final hasMedia = playback != null && playback.available;
    final playing = hasMedia && playback.playing;

    if (playing && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!playing) {
      _timer?.cancel();
      _timer = null;
    }

    final commands = ref.read(services.mediaCommands);
    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;

    final artUrl = hasMedia && playback.artUrl.isNotEmpty
        ? playback.artUrl
        : null;
    final progress = hasMedia
        ? normalizeMediaProgress(
            playback.positionAt(DateTime.now()),
            playback.length,
          )
        : 0.0;

    final title = !hasMedia
        ? 'No media playing'
        : playback.title.isEmpty
        ? playback.identity
        : playback.title;
    final subtitle = !hasMedia
        ? 'Start playback to control here'
        : playback.artistLabel;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.08),
        borderRadius: BorderRadius.circular(QsLayoutMetrics.mediaCardRadius),
        border: Border.all(
          color: scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.08),
          width: 0.75,
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(QsLayoutMetrics.mediaArtRadius),
            child: SizedBox.square(
              dimension: QsLayoutMetrics.mediaArtSize,
              child: artUrl == null
                  ? _TintedArtSquircle(active: hasMedia)
                  : MediaArt(
                      url: artUrl,
                      fallback: const _TintedArtSquircle(active: true),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: hasMedia
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 6),
                WavyProgress(
                  value: progress,
                  moving: playing,
                  height: 12,
                  amplitude: 2.2,
                  wavelength: 16,
                  stroke: 2.8,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Squash(
            enabled: hasMedia && playback.canGoPrevious,
            child: IconButtonM3E(
              tooltip: strings.mediaPrevious,
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              onPressed: hasMedia && playback.canGoPrevious
                  ? () => unawaited(commands.previous())
                  : null,
              icon: const Icon(Icons.skip_previous_rounded),
            ),
          ),
          _ExpressiveMediaPlayButton(
            playing: playing,
            enabled: hasMedia && (playback.canPlay || playback.canPause),
            tooltip: playing ? strings.mediaPause : strings.mediaPlay,
            onPressed: hasMedia && (playback.canPlay || playback.canPause)
                ? () => unawaited(commands.playPause())
                : null,
          ),
          Squash(
            enabled: hasMedia && playback.canGoNext,
            child: IconButtonM3E(
              tooltip: strings.mediaNext,
              variant: IconButtonM3EVariant.standard,
              size: IconButtonM3ESize.xs,
              onPressed: hasMedia && playback.canGoNext
                  ? () => unawaited(commands.next())
                  : null,
              icon: const Icon(Icons.skip_next_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

/// Giant expressive lavender M3E Play/Pause button matching `desk-qs.png`,
/// morphing smoothly between a `14 px` rounded squircle while playing and a
/// `22 px` circle when paused on [LiquidSprings.stretch].
class _ExpressiveMediaPlayButton extends StatelessWidget {
  const _ExpressiveMediaPlayButton({
    required this.playing,
    required this.enabled,
    required this.tooltip,
    required this.onPressed,
  });

  final bool playing;
  final bool enabled;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = enabled
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.12);
    final fg = enabled
        ? scheme.onPrimary
        : scheme.onSurfaceVariant.withValues(alpha: 0.55);

    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: Squash(
          enabled: enabled,
          child: SpringValue(
            value: playing ? 14.0 : 22.0,
            spring: LiquidSprings.stretch,
            builder: (context, radius, child) => Material(
              color: bg,
              borderRadius: BorderRadius.circular(radius.clamp(12.0, 22.0)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox.square(dimension: 44, child: child),
              ),
            ),
            child: Center(
              child: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 24,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Wallpaper-harmonized radial-gradient album-art placeholder matching
/// `converge/app.js` (`--art`) when the active player has no file artwork.
class _TintedArtSquircle extends StatelessWidget {
  const _TintedArtSquircle({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.45, -0.55),
          radius: 1.15,
          colors: [
            scheme.tertiary.withValues(alpha: active ? 0.85 : 0.40),
            scheme.primaryContainer.withValues(alpha: active ? 0.92 : 0.45),
            scheme.secondaryContainer.withValues(alpha: active ? 0.96 : 0.55),
          ],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 22,
          color: active
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
