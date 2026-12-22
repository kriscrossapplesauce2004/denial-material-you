import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show IconButtonM3E, IconButtonM3ESize, IconButtonM3EVariant;

import '../widgets/media_art.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import '../widgets/wavy_progress.dart';
import 'qs_math.dart';

/// Playback appears below the controls only when a media session exists.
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

    if (!hasMedia) return const SizedBox.shrink();

    final commands = ref.read(services.mediaCommands);
    final strings = services.strings(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final dark = scheme.brightness == Brightness.dark;
    final artUrl = playback.artUrl.isEmpty ? null : playback.artUrl;
    final progress = normalizeMediaProgress(
      playback.positionAt(DateTime.now()),
      playback.length,
    );
    final title = playback.title.isEmpty ? playback.identity : playback.title;
    final subtitle = playback.artistLabel;

    return Container(
      margin: const EdgeInsets.only(top: QsLayoutMetrics.sectionGap),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(
              scheme.onSurface.withValues(alpha: dark ? 0.10 : 0.06),
              scheme.tertiaryContainer.withValues(alpha: dark ? 0.34 : 0.38),
              0.68,
            )!,
            Color.lerp(
              scheme.onSurface.withValues(alpha: dark ? 0.07 : 0.05),
              scheme.primaryContainer.withValues(alpha: dark ? 0.22 : 0.24),
              0.55,
            )!,
          ],
        ),
        borderRadius: BorderRadius.circular(QsLayoutMetrics.mediaCardRadius),
        border: Border.all(
          color: scheme.tertiary.withValues(alpha: dark ? 0.22 : 0.18),
          width: 0.75,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  QsLayoutMetrics.mediaArtRadius,
                ),
                child: SizedBox.square(
                  dimension: QsLayoutMetrics.mediaArtSize,
                  child: artUrl == null
                      ? const _TintedArtSquircle(active: true)
                      : MediaArt(
                          url: artUrl,
                          fallback: const _TintedArtSquircle(active: true),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                        fontSize: 13.5,
                        height: 1.25,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          fontSize: 11.5,
                          height: 1.25,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Squash(
                enabled: playback.canGoPrevious,
                child: IconButtonM3E(
                  tooltip: strings.mediaPrevious,
                  variant: IconButtonM3EVariant.standard,
                  size: IconButtonM3ESize.xs,
                  onPressed: playback.canGoPrevious
                      ? () => unawaited(commands.previous())
                      : null,
                  icon: const Icon(Symbols.skipPreviousFilled, size: 19),
                ),
              ),
              _ExpressiveMediaPlayButton(
                playing: playing,
                enabled: (playback.canPlay || playback.canPause),
                tooltip: playing ? strings.mediaPause : strings.mediaPlay,
                onPressed: (playback.canPlay || playback.canPause)
                    ? () => unawaited(commands.playPause())
                    : null,
              ),
              Squash(
                enabled: playback.canGoNext,
                child: IconButtonM3E(
                  tooltip: strings.mediaNext,
                  variant: IconButtonM3EVariant.standard,
                  size: IconButtonM3ESize.xs,
                  onPressed: playback.canGoNext
                      ? () => unawaited(commands.next())
                      : null,
                  icon: const Icon(Symbols.skipNextFilled, size: 19),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          WavyProgress(
            value: progress,
            activeColor: scheme.tertiary,
            moving: playing,
            height: 10,
            amplitude: 1.9,
            wavelength: 15,
            stroke: 2.4,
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
        ? scheme.tertiary
        : scheme.onSurface.withValues(alpha: 0.12);
    final fg = enabled
        ? scheme.onTertiary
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
            value: playing ? 12.0 : 19.0,
            spring: LiquidSprings.stretch,
            builder: (context, radius, child) => Material(
              color: bg,
              borderRadius: BorderRadius.circular(radius.clamp(10.0, 19.0)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox.square(dimension: 38, child: child),
              ),
            ),
            child: Center(
              child: Icon(
                playing ? Symbols.pauseFilled : Symbols.playArrowFilled,
                size: 21,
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
          Symbols.musicNote,
          size: 22,
          color: active
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
