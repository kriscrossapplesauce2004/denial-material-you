import 'dart:async';

import 'package:denial_flutter_sdk/localization.dart';
import 'package:denial_flutter_sdk/system_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/media_art.dart';
import '../widgets/wavy_progress.dart';
import 'qs_math.dart';

/// The media player as a quick settings tile. Two columns wide it has the
/// cover, the song and its controls; two rows high the cover fills it.
/// The grid leaves it out while no player is open.
class QsMediaTile extends ConsumerStatefulWidget {
  const QsMediaTile({required this.size, super.key});

  final QsTileSize size;

  @override
  ConsumerState<QsMediaTile> createState() => _QsMediaTileState();
}

class _QsMediaTileState extends ConsumerState<QsMediaTile> {
  Timer? _tick;

  void _follow(bool playing) {
    if (playing) {
      _tick ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else {
      _tick?.cancel();
      _tick = null;
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(mediaPlaybackProvider).value;
    final song = playback != null && playback.available ? playback : null;
    _follow(song?.playing ?? false);
    final large = widget.size == QsTileSize.large;
    final sys = MaterialYouScope.of(context).sys;
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final service = ref.read(mediaPlayerServiceProvider);
    final hasArt = song != null && song.artUrl.isNotEmpty;
    // White on a cover, which is darkened for it; else the panel's own ink.
    final ink = large && hasArt ? Colors.white : sys.onPanel;
    final playing = song?.playing ?? false;
    final title = song == null
        ? 'Nothing playing'
        : song.title.isEmpty
        ? song.identity
        : song.title;
    final artist = song?.artistLabel ?? '';

    Widget cover() => hasArt
        ? MediaArt(url: song.artUrl, fallback: const _NoCover())
        : const _NoCover();
    final names = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: large ? 16 : 14.5,
            height: 1.2,
            color: ink,
            fontVariations: [
              const FontVariation('wght', 560),
              if (title.length > 10) const FontVariation('wdth', 76),
            ],
          ),
        ),
        if (artist.isNotEmpty)
          Text(
            artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.25,
              color: ink.withValues(alpha: 0.8),
            ),
          ),
      ],
    );
    final canPlay = song != null && (song.canPlay || song.canPause);
    final play = _Control(
      icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
      label: playing ? l10n.mediaPause : l10n.mediaPlay,
      size: 44,
      fill: scheme.primary,
      ink: scheme.onPrimary,
      radius: playing ? 13 : 22,
      onTap: canPlay ? () => unawaited(service.playPause()) : null,
    );
    final next = _Control(
      icon: Icons.skip_next_rounded,
      label: l10n.mediaNext,
      size: large ? 40 : 34,
      ink: ink,
      onTap: song != null && song.canGoNext
          ? () => unawaited(service.next())
          : null,
    );

    final Widget content;
    if (large) {
      final progress = song == null
          ? 0.0
          : normalizeMediaProgress(
              song.positionAt(DateTime.now()),
              song.length,
            );
      content = Stack(
        fit: StackFit.expand,
        children: [
          if (hasArt) ...[
            cover(),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x99000000),
                    Color(0x40000000),
                    Color(0xB3000000),
                  ],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                names,
                const Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Control(
                      icon: Icons.skip_previous_rounded,
                      label: l10n.mediaPrevious,
                      size: 40,
                      ink: ink,
                      onTap: song != null && song.canGoPrevious
                          ? () => unawaited(service.previous())
                          : null,
                    ),
                    play,
                    next,
                  ],
                ),
                const SizedBox(height: 5),
                WavyProgress(
                  value: progress,
                  activeColor: hasArt ? Colors.white : scheme.primary,
                  moving: playing,
                  height: 8,
                  amplitude: 1.6,
                  wavelength: 15,
                  stroke: 2.4,
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      content = Row(
        children: [
          const SizedBox(width: 8),
          // The icon of a tile switches it: here the cover plays and pauses.
          ClipRRect(
            borderRadius: BorderRadius.circular(
              QsLayoutMetrics.iconChipOnRadius,
            ),
            child: SizedBox.square(
              dimension: QsLayoutMetrics.iconChipSize,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasArt) ...[
                    cover(),
                    const ColoredBox(color: Color(0x66000000)),
                  ],
                  _Control(
                    icon: playing
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    label: playing ? l10n.mediaPause : l10n.mediaPlay,
                    size: QsLayoutMetrics.iconChipSize,
                    fill: hasArt ? null : scheme.primary,
                    ink: hasArt ? Colors.white : scheme.onPrimary,
                    radius: 0,
                    onTap: canPlay
                        ? () => unawaited(service.playPause())
                        : null,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: names),
          next,
          const SizedBox(width: 5),
        ],
      );
    }
    return Semantics(
      container: true,
      label: song == null ? title : '$title, $artist',
      child: Material(
        color: sys.control,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            large ? 26 : QsLayoutMetrics.gridTileRadius,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: content,
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({
    required this.icon,
    required this.label,
    required this.size,
    required this.ink,
    required this.onTap,
    this.fill,
    this.radius,
  });

  final IconData icon;
  final String label;
  final double size;
  final Color ink;
  final Color? fill;
  final double? radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = ink.withValues(alpha: onTap == null ? 0.38 : 1);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: (fill ?? Colors.transparent).withValues(
            alpha: fill == null
                ? 0
                : onTap == null
                ? 0.3
                : 1,
          ),
          borderRadius: BorderRadius.circular(radius ?? size / 2),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            hoverColor: ink.withValues(alpha: 0.12),
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, size: size * 0.6, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoCover extends StatelessWidget {
  const _NoCover();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.primaryContainer,
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 22,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
