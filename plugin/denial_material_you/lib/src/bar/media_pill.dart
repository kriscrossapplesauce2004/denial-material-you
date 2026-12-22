import 'dart:async';

import 'package:denial_flutter_sdk/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show
        IconButtonM3E,
        IconButtonM3EShapeVariant,
        IconButtonM3ESize,
        IconButtonM3EVariant,
        IconButtonM3EWidth;

import '../preferences.dart';
import '../widgets/flyout.dart';
import '../widgets/media_art.dart';
import '../widgets/motion.dart';
import '../widgets/symbols.dart';
import '../widgets/wavy_progress.dart';
import 'bar.dart';
import 'bar_button.dart';

/// Optional daemon/MPRIS seek hook (`fraction` in `0.0..1.0` -> MPRIS Seek/SetPosition).
final mediaSeekHookProvider =
    Provider<FutureOr<void> Function(Duration position)?>((_) => null);

/// Compact airy media pill: rounded album-art squircle, track title,
/// scrubbable `72 × 14 px` `WavyProgress` (amplitude `3.2 px` while playing,
/// settles flat on pause), `24 px` morphing play/pause button, and scroll-wheel
/// volume / track-skip support.
class MediaPill extends ConsumerStatefulWidget {
  const MediaPill({required this.monitorId, super.key});

  final int monitorId;

  @override
  ConsumerState<MediaPill> createState() => _MediaPillState();
}

class _MediaPillState extends ConsumerState<MediaPill> {
  DateTime _lastWheelSkip = DateTime(0);

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final playback = ref.watch(services.media).value;
    if (playback == null || !playback.available) return const SizedBox.shrink();
    final bounds = ref.watch(services.monitorBounds(widget.monitorId));
    final strings = services.strings(context);
    final commands = ref.read(services.mediaCommands);
    final metrics = BarMetrics.of(context);
    final scheme = Theme.of(context).colorScheme;
    final showWave = ref.watch(
      materialYouPreferencesProvider.select((p) => p.showMediaWave),
    );
    final title = playback.title.isEmpty ? playback.identity : playback.title;
    final art = playback.artUrl.isEmpty ? null : playback.artUrl;
    final artSize = (metrics.pill - 8).clamp(18.0, 28.0);
    final buttonSize = (metrics.pill - 4).clamp(24.0, 32.0);

    return Listener(
      onPointerSignal: (event) {
        if (event is! PointerScrollEvent) return;
        final shift = HardwareKeyboard.instance.isShiftPressed;
        if (shift || event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()) {
          final now = DateTime.now();
          if (now.difference(_lastWheelSkip) >
              const Duration(milliseconds: 260)) {
            _lastWheelSkip = now;
            final delta = shift ? event.scrollDelta.dy : event.scrollDelta.dx;
            if (delta > 0 && playback.canGoNext) {
              unawaited(commands.next());
            } else if (delta < 0 && playback.canGoPrevious) {
              unawaited(commands.previous());
            }
          }
        } else {
          final currentVol = ref.read(services.volume);
          final next = (currentVol + (event.scrollDelta.dy > 0 ? -0.05 : 0.05))
              .clamp(0.0, 1.0);
          services.beginVolumeInteraction();
          services.setVolume(next);
          services.commitVolume(next);
        }
      },
      child: BarFlyout(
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
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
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
                            Symbols.musicNote,
                            size: artSize * 0.62,
                            color: scheme.onPrimaryContainer,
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
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showWave) ...[
                const SizedBox(width: 8),
                const SizedBox(
                  width: 72,
                  height: 14,
                  child: _ScrubbableWave(
                    height: 14,
                    amplitude: 3.2,
                    stroke: 2.0,
                  ),
                ),
              ],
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
                            Symbols.playArrowFilled,
                            color: open
                                ? scheme.onSecondaryContainer
                                : scheme.onSurface,
                          ),
                          selectedIcon: Icon(
                            Symbols.pauseFilled,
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
      ),
    );
  }
}

/// Scrubbable `WavyProgress` that ticks once a second while playing, settles
/// flat on pause, and accepts horizontal drag scrubbing directly in the bar
/// or media flyout.
class _ScrubbableWave extends ConsumerStatefulWidget {
  const _ScrubbableWave({
    required this.height,
    required this.amplitude,
    required this.stroke,
  });

  final double height;
  final double amplitude;
  final double stroke;

  @override
  ConsumerState<_ScrubbableWave> createState() => _ScrubbableWaveState();
}

class _ScrubbableWaveState extends ConsumerState<_ScrubbableWave> {
  Timer? _timer;
  double? _scrubValue;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _commitScrub(Duration length, double fraction) {
    final seek = ref.read(mediaSeekHookProvider);
    if (seek != null && length > Duration.zero) {
      final target = Duration(
        milliseconds: (length.inMilliseconds * fraction.clamp(0.0, 1.0))
            .round(),
      );
      seek(target);
    }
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
    final liveValue = length <= Duration.zero
        ? 0.0
        : (position.inMilliseconds / length.inMilliseconds).clamp(0.0, 1.0);
    final displayValue = _scrubValue ?? liveValue;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth <= 0 ? 72.0 : constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) {
            setState(
              () => _scrubValue = (d.localPosition.dx / w).clamp(0.0, 1.0),
            );
          },
          onHorizontalDragUpdate: (d) {
            setState(
              () => _scrubValue = (d.localPosition.dx / w).clamp(0.0, 1.0),
            );
          },
          onHorizontalDragEnd: (_) {
            final v = _scrubValue;
            setState(() => _scrubValue = null);
            if (v != null) _commitScrub(length, v);
          },
          onHorizontalDragCancel: () => setState(() => _scrubValue = null),
          child: WavyProgress(
            value: displayValue,
            moving: playing && _scrubValue == null,
            height: widget.height,
            amplitude: widget.amplitude,
            stroke: widget.stroke,
            wavelength: 13,
          ),
        );
      },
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
                            Symbols.musicNote,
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
          const SizedBox(height: 14),
          const _ScrubbableWave(height: 14, amplitude: 3.2, stroke: 3.5),
          if (playback.length > Duration.zero)
            Padding(
              padding: const EdgeInsets.only(top: 4),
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
                child: IconButtonM3E(
                  variant: IconButtonM3EVariant.standard,
                  size: IconButtonM3ESize.md,
                  tooltip: strings.mediaPrevious,
                  onPressed: playback.canGoPrevious
                      ? () => unawaited(commands.previous())
                      : null,
                  icon: const Icon(Symbols.skipPreviousFilled),
                ),
              ),
              const SizedBox(width: 12),
              Squash(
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
                  icon: const Icon(Symbols.playArrowFilled),
                  selectedIcon: const Icon(Symbols.pauseFilled),
                ),
              ),
              const SizedBox(width: 12),
              Squash(
                child: IconButtonM3E(
                  variant: IconButtonM3EVariant.standard,
                  size: IconButtonM3ESize.md,
                  tooltip: strings.mediaNext,
                  onPressed: playback.canGoNext
                      ? () => unawaited(commands.next())
                      : null,
                  icon: const Icon(Symbols.skipNextFilled),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
