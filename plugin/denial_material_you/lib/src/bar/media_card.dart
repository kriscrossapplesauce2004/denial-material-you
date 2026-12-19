import 'dart:async';
import 'dart:math' as math;

import 'package:denial_flutter_sdk/services.dart';
import 'package:denial_flutter_sdk/surfaces.dart';
import 'package:denial_sdk/system.dart' show MprisPlaybackState;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/media_art.dart';
import '../widgets/motion.dart';
import 'bar_math.dart' show barThicknessFor;
import 'media_pill.dart' show mediaSeekHookProvider;

/// Geometry constants for the floating desktop media card anchored in the
/// top-right corner beneath the status bar.
abstract final class MediaCardMetrics {
  static const double width = 252.0;
  static const double height = 96.0;
  static const double topGap = 8.0;
  static const double rightGap = 12.0;
  static const double radius = 18.0;
  static const double artSize = 72.0;
  static const double artRadius = 10.0;
  static const double artPlayingRadius = 12.0;
  static const double progressInset = 12.0;
}

/// Computes the global logical bounds for the floating media card on an output,
/// pinned top-right right below the top bar and safely clamped inside
/// [logicalRect] so bounds remain finite and non-empty on every display size.
Rect computeMediaCardBounds(Rect logicalRect, double topBarThickness) {
  final safeBar = topBarThickness.isFinite && topBarThickness > 0
      ? topBarThickness
      : 0.0;
  final insetWidth = logicalRect.width - MediaCardMetrics.rightGap * 2;
  final width = insetWidth > 0
      ? math.min(MediaCardMetrics.width, insetWidth)
      : logicalRect.width;
  final rightInset = insetWidth > 0 ? MediaCardMetrics.rightGap : 0.0;

  final topOffset = math.min(
    safeBar + MediaCardMetrics.topGap,
    logicalRect.height,
  );
  final insetHeight = logicalRect.height - topOffset;
  final height = insetHeight > 0
      ? math.min(MediaCardMetrics.height, insetHeight)
      : logicalRect.height;

  final left = (logicalRect.right - rightInset - width).clamp(
    logicalRect.left,
    logicalRect.right - width,
  );
  final top = (logicalRect.top + topOffset).clamp(
    logicalRect.top,
    logicalRect.bottom - height,
  );
  return Rect.fromLTWH(left.toDouble(), top.toDouble(), width, height);
}

/// Clamps playback progress into `[0.0, 1.0]`, returning `0.0` for live/unknown
/// durations.
double mediaProgressFraction(Duration position, Duration length) {
  if (length <= Duration.zero || position <= Duration.zero) return 0.0;
  return (position.inMilliseconds / length.inMilliseconds)
      .clamp(0.0, 1.0)
      .toDouble();
}

/// Maps a normalized `[0.0, 1.0]` scrub fraction onto a seek target [Duration].
Duration mediaSeekTarget(Duration length, double fraction) {
  if (length <= Duration.zero) return Duration.zero;
  final clamped = fraction.isFinite ? fraction.clamp(0.0, 1.0).toDouble() : 0.0;
  return Duration(milliseconds: (length.inMilliseconds * clamped).round());
}

/// Stable per-track dismissal key so hiding the card suppresses only the
/// current track and brings it back cleanly when playback advances.
String mediaTrackDismissKey(MprisPlaybackState state) =>
    '${state.serviceName}\u0000${state.title}\u0000${state.artistLabel}\u0000${state.album}';

/// Floating desktop media widget mounted on [ShellSurfaceLayer.desktopControls]
/// so it sits cleanly above the wallpaper/desktop and *below* application
/// windows — never covering maximized window caption buttons.
final class MaterialYouMediaCardSurface implements ShellSurface {
  const MaterialYouMediaCardSurface();

  @override
  String get id => 'denial_material_you.media_card';

  @override
  ShellSurfaceLayer get layer => ShellSurfaceLayer.desktopControls;

  @override
  ShellSurfacePlacement? place(ShellSurfaceEnvironment environment) {
    final layout = environment.settings.layout;
    if (layout.systemBarSide == PanelEdge.hidden ||
        !environment.outputSelected(layout.systemBarOutputNames)) {
      return null;
    }
    final logicalRect = environment.output.logicalRect;
    if (!logicalRect.isFinite || logicalRect.isEmpty) return null;

    return ShellSurfacePlacement(
      bounds: computeMediaCardBounds(
        logicalRect,
        barThicknessFor(layout.systemBarThickness),
      ),
      visible:
          !environment.locked &&
          !environment.wallpaperSelectorVisible &&
          (!environment.fullscreen ||
              environment.overview ||
              environment.desktopVisible),
      occupiesDesktop: false,
    );
  }

  @override
  Widget build(BuildContext context, {required ShellSurfaceContext surface}) =>
      ShellServicesScope(
        services: surface.services,
        child: MaterialYouScope(
          child: MaterialYouMediaCard(
            monitorId: surface.environment.output.monitorId,
          ),
        ),
      );
}

enum _MediaMenuAction { playPause, previous, next, dismiss }

/// Sleek frosted translucent floating media card anchored in the top-right
/// desktop corner: rounded album art, crisp title/artist, live mini equalizer
/// (calm music note when paused) that reveals a subtle dismiss button on hover,
/// tactile `prev / play-pause / next` transport controls, whisper-thin
/// scrubbable bottom progress line, right-click player menu, and scroll-wheel
/// volume / track skip.
class MaterialYouMediaCard extends ConsumerStatefulWidget {
  const MaterialYouMediaCard({this.monitorId, super.key});

  final int? monitorId;

  @override
  ConsumerState<MaterialYouMediaCard> createState() =>
      _MaterialYouMediaCardState();
}

class _MaterialYouMediaCardState extends ConsumerState<MaterialYouMediaCard> {
  Timer? _progressTimer;
  Timer? _volumeBadgeTimer;
  DateTime _lastWheelSkip = DateTime(0);
  double? _scrubFraction;
  double? _recentVolume;
  String? _dismissedKey;
  bool _hovered = false;
  bool _progressHovered = false;

  @override
  void dispose() {
    _progressTimer?.cancel();
    _volumeBadgeTimer?.cancel();
    super.dispose();
  }

  void _syncProgressTimer(bool shouldTick) {
    if (shouldTick && _progressTimer == null) {
      _progressTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!shouldTick && _progressTimer != null) {
      _progressTimer!.cancel();
      _progressTimer = null;
    }
  }

  void _showVolumeFeedback(double value) {
    _volumeBadgeTimer?.cancel();
    setState(() => _recentVolume = value.clamp(0.0, 1.0));
    _volumeBadgeTimer = Timer(const Duration(milliseconds: 950), () {
      if (mounted) setState(() => _recentVolume = null);
    });
  }

  void _commitSeek(Duration length, double fraction) {
    final seek = ref.read(mediaSeekHookProvider);
    if (seek == null || length <= Duration.zero) return;
    seek(mediaSeekTarget(length, fraction));
  }

  void _onPointerSignal(
    PointerScrollEvent event,
    ShellServices services,
    MprisPlaybackState playback,
    MediaCommands commands,
  ) {
    final shift = HardwareKeyboard.instance.isShiftPressed;
    if (shift || event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()) {
      final now = DateTime.now();
      if (now.difference(_lastWheelSkip) > const Duration(milliseconds: 260)) {
        _lastWheelSkip = now;
        final delta = shift ? event.scrollDelta.dy : event.scrollDelta.dx;
        if (delta > 0 && playback.canGoNext) {
          unawaited(commands.next());
        } else if (delta < 0 && playback.canGoPrevious) {
          unawaited(commands.previous());
        }
      }
      return;
    }
    final currentVol = ref.read(services.volume);
    final next = (currentVol + (event.scrollDelta.dy > 0 ? -0.05 : 0.05))
        .clamp(0.0, 1.0)
        .toDouble();
    services.beginVolumeInteraction();
    services.setVolume(next);
    services.commitVolume(next);
    _showVolumeFeedback(next);
  }

  Future<void> _showContextMenu(
    BuildContext context,
    Offset globalPosition,
    MprisPlaybackState playback,
    MediaCommands commands,
    ShellStrings strings,
    String trackKey,
  ) async {
    if (Overlay.maybeOf(context) == null) return;
    final canToggle = playback.canPlay || playback.canPause;
    final identity = playback.identity.trim().isEmpty
        ? 'Media player'
        : playback.identity.trim();
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    final size = overlay?.size ?? const Size(800, 600);
    final chosen = await showMenu<_MediaMenuAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
        Offset.zero & size,
      ),
      items: [
        PopupMenuItem<_MediaMenuAction>(
          enabled: false,
          height: 32,
          child: Row(
            children: [
              const Icon(Icons.music_note_rounded, size: 16),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  identity,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem<_MediaMenuAction>(
          value: _MediaMenuAction.playPause,
          enabled: canToggle,
          height: 36,
          child: Row(
            children: [
              Icon(
                playback.playing
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                size: 18,
              ),
              const SizedBox(width: 10),
              Text(playback.playing ? strings.mediaPause : strings.mediaPlay),
            ],
          ),
        ),
        PopupMenuItem<_MediaMenuAction>(
          value: _MediaMenuAction.previous,
          enabled: playback.canGoPrevious,
          height: 36,
          child: Row(
            children: [
              const Icon(Icons.skip_previous_rounded, size: 18),
              const SizedBox(width: 10),
              Text(strings.mediaPrevious),
            ],
          ),
        ),
        PopupMenuItem<_MediaMenuAction>(
          value: _MediaMenuAction.next,
          enabled: playback.canGoNext,
          height: 36,
          child: Row(
            children: [
              const Icon(Icons.skip_next_rounded, size: 18),
              const SizedBox(width: 10),
              Text(strings.mediaNext),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        const PopupMenuItem<_MediaMenuAction>(
          value: _MediaMenuAction.dismiss,
          height: 36,
          child: Row(
            children: [
              Icon(Icons.visibility_off_outlined, size: 18),
              SizedBox(width: 10),
              Text('Hide for this track'),
            ],
          ),
        ),
      ],
    );
    if (!mounted || chosen == null) return;
    switch (chosen) {
      case _MediaMenuAction.playPause:
        unawaited(commands.playPause());
      case _MediaMenuAction.previous:
        unawaited(commands.previous());
      case _MediaMenuAction.next:
        unawaited(commands.next());
      case _MediaMenuAction.dismiss:
        setState(() {
          _dismissedKey = trackKey;
          _scrubFraction = null;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = ShellServicesScope.of(context);
    final playback = ref.watch(services.media).value;
    final hasMedia = playback != null && playback.available;
    final surfaceVisible = ShellSurfacePresentation.visibleOf(context);

    if (!hasMedia) {
      _dismissedKey = null;
      _scrubFraction = null;
      _syncProgressTimer(false);
      return const SizedBox.shrink();
    }

    final trackKey = mediaTrackDismissKey(playback);
    if (_dismissedKey == trackKey) {
      _syncProgressTimer(false);
      return const SizedBox.shrink();
    }

    final playing = playback.playing;
    final length = playback.length;
    final hasProgress = length > Duration.zero;
    _syncProgressTimer(playing && hasProgress && surfaceVisible);

    final commands = ref.read(services.mediaCommands);
    final strings = services.strings(context);
    final seek = ref.watch(mediaSeekHookProvider);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dark = scheme.brightness == Brightness.dark;

    final title = playback.title.trim().isNotEmpty
        ? playback.title.trim()
        : (playback.identity.trim().isNotEmpty
              ? playback.identity.trim()
              : strings.mediaNowPlaying);
    final artist = playback.artistLabel.trim();
    final artUrl = playback.artUrl.trim().isEmpty
        ? null
        : playback.artUrl.trim();
    final canToggle = playback.canPlay || playback.canPause;

    final liveProgress = mediaProgressFraction(
      playback.positionAt(DateTime.now()),
      length,
    );
    final displayProgress = _scrubFraction ?? liveProgress;

    // Scheme-harmonized rich translucent glass tint: deep slate/accent glass
    // in dark mode and luminous frosted glass in light mode so foreground text
    // stays effortlessly legible over any wallpaper.
    final glassTint = dark
        ? Color.lerp(
            scheme.surfaceContainerLowest,
            scheme.primaryContainer,
            0.34,
          )!
        : Color.lerp(scheme.surfaceBright, scheme.primaryContainer, 0.24)!;
    final primaryInk = scheme.onSurface;
    final secondaryInk = scheme.onSurfaceVariant.withValues(
      alpha: dark ? 0.88 : 0.84,
    );
    final accentColor = Color.lerp(
      scheme.primary,
      scheme.onSurface,
      dark ? 0.35 : 0.12,
    )!;
    final trackColor = scheme.onSurface.withValues(alpha: dark ? 0.18 : 0.15);

    final semanticLabel = artist.isEmpty
        ? '${strings.mediaNowPlaying}: $title'
        : '${strings.mediaNowPlaying}: $title — $artist';

    return Semantics(
      container: true,
      label: semanticLabel,
      child: SpringValue(
        value: 1.0,
        from: 0.94,
        spring: LiquidSprings.slide,
        builder: (context, scale, child) {
          final clampedOpacity = ((scale - 0.94) / 0.06).clamp(0.0, 1.0);
          return Opacity(
            opacity: clampedOpacity,
            child: Transform.scale(scale: scale, child: child),
          );
        },
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() {
            _hovered = false;
            _progressHovered = false;
          }),
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerSignal: (event) {
              if (event is PointerScrollEvent) {
                _onPointerSignal(event, services, playback, commands);
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onSecondaryTapDown: (details) => unawaited(
                _showContextMenu(
                  context,
                  details.globalPosition,
                  playback,
                  commands,
                  strings,
                  trackKey,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 40 || constraints.maxHeight < 40) {
                    return const SizedBox.shrink();
                  }
                  final tight =
                      constraints.maxHeight < MediaCardMetrics.height - 6;
                  final padTop = tight ? 6.0 : 10.0;
                  final padBottom = hasProgress ? (tight ? 10.0 : 14.0) : 10.0;
                  final maxArt = math.max(
                    24.0,
                    math.min(
                      MediaCardMetrics.artSize,
                      constraints.maxHeight - padTop - padBottom,
                    ),
                  );
                  final artDimension = math.min(
                    maxArt,
                    constraints.maxWidth * 0.34,
                  );

                  return GlassBox(
                    tier: GlassTier.panel,
                    radius: MediaCardMetrics.radius,
                    tint: glassTint,
                    shadow: true,
                    specularRim: true,
                    rimTracking: false,
                    rimIntensity: dark ? 0.92 : 1.0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        MediaCardMetrics.radius,
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              10,
                              padTop,
                              10,
                              padBottom,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                _AlbumArtTile(
                                  size: artDimension,
                                  artUrl: artUrl,
                                  playing: playing,
                                  dark: dark,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Flexible(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    title,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.labelLarge
                                                        ?.copyWith(
                                                          color: primaryInk,
                                                          fontSize: 13.0,
                                                          height: 1.2,
                                                          letterSpacing: -0.05,
                                                          fontVariations:
                                                              const [
                                                                FontVariation(
                                                                  'wght',
                                                                  640,
                                                                ),
                                                              ],
                                                        ),
                                                  ),
                                                  if (artist.isNotEmpty) ...[
                                                    const SizedBox(height: 1.5),
                                                    Text(
                                                      artist,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: textTheme
                                                          .labelSmall
                                                          ?.copyWith(
                                                            color: secondaryInk,
                                                            fontSize: 11.0,
                                                            height: 1.18,
                                                            letterSpacing: 0.05,
                                                            fontVariations:
                                                                const [
                                                                  FontVariation(
                                                                    'wght',
                                                                    460,
                                                                  ),
                                                                ],
                                                          ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            _CornerStatusOrDismiss(
                                              hovered: _hovered,
                                              playing: playing,
                                              volumeFeedback: _recentVolume,
                                              ink: primaryInk,
                                              accent: accentColor,
                                              onDismiss: () => setState(() {
                                                _dismissedKey = trackKey;
                                                _scrubFraction = null;
                                              }),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceEvenly,
                                        children: [
                                          Flexible(
                                            child: _MediaTransportButton(
                                              icon: Icons.skip_previous_rounded,
                                              iconSize: 20,
                                              hitSize: 28,
                                              color: primaryInk,
                                              tooltip: strings.mediaPrevious,
                                              onPressed: playback.canGoPrevious
                                                  ? () => unawaited(
                                                      commands.previous(),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                          Flexible(
                                            child: _MediaTransportButton(
                                              icon: playing
                                                  ? Icons.pause_rounded
                                                  : Icons.play_arrow_rounded,
                                              iconSize: 22,
                                              hitSize: 32,
                                              filled: playing,
                                              color: primaryInk,
                                              fillColor: scheme.onSurface
                                                  .withValues(
                                                    alpha: dark ? 0.14 : 0.10,
                                                  ),
                                              tooltip: playing
                                                  ? strings.mediaPause
                                                  : strings.mediaPlay,
                                              onPressed: canToggle
                                                  ? () => unawaited(
                                                      commands.playPause(),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                          Flexible(
                                            child: _MediaTransportButton(
                                              icon: Icons.skip_next_rounded,
                                              iconSize: 20,
                                              hitSize: 28,
                                              color: primaryInk,
                                              tooltip: strings.mediaNext,
                                              onPressed: playback.canGoNext
                                                  ? () => unawaited(
                                                      commands.next(),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (hasProgress)
                            Positioned(
                              left: MediaCardMetrics.progressInset,
                              right: MediaCardMetrics.progressInset,
                              bottom: 3,
                              height: 10,
                              child: _SlimProgressScrubber(
                                progress: displayProgress,
                                activeColor: accentColor,
                                trackColor: trackColor,
                                emphasized:
                                    _progressHovered || _scrubFraction != null,
                                canSeek: seek != null,
                                onHoverChanged: (hovering) =>
                                    setState(() => _progressHovered = hovering),
                                onScrubUpdate: (fraction) =>
                                    setState(() => _scrubFraction = fraction),
                                onScrubCommit: (fraction) {
                                  setState(() => _scrubFraction = null);
                                  _commitSeek(length, fraction);
                                },
                                onScrubEnd: () {
                                  final v = _scrubFraction ?? liveProgress;
                                  setState(() => _scrubFraction = null);
                                  _commitSeek(length, v);
                                },
                                onScrubCancel: () =>
                                    setState(() => _scrubFraction = null),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlbumArtTile extends StatelessWidget {
  const _AlbumArtTile({
    required this.size,
    required this.artUrl,
    required this.playing,
    required this.dark,
  });

  final double size;
  final String? artUrl;
  final bool playing;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fallback = _ArtFallback(size: size);
    return SpringValue(
      value: playing
          ? MediaCardMetrics.artPlayingRadius
          : MediaCardMetrics.artRadius,
      spring: LiquidSprings.stretch,
      builder: (context, radius, child) {
        final r = BorderRadius.circular(radius.clamp(6.0, 18.0));
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.34 : 0.14),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: r,
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                child!,
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: r,
                      border: Border.all(
                        color: dark
                            ? Colors.white.withValues(alpha: 0.14)
                            : Colors.black.withValues(alpha: 0.08),
                        width: 0.75,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
      child: SizedBox.square(
        dimension: size,
        child: artUrl == null
            ? fallback
            : MediaArt(url: artUrl!, fallback: fallback),
      ),
    );
  }
}

class _ArtFallback extends StatelessWidget {
  const _ArtFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(-0.38, -0.42),
          radius: 1.08,
          colors: [
            scheme.tertiary.withValues(alpha: 0.90),
            scheme.primaryContainer,
            scheme.secondaryContainer,
          ],
          stops: const [0.0, 0.56, 1.0],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: (size * 0.42).clamp(14.0, 30.0),
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class _CornerStatusOrDismiss extends StatelessWidget {
  const _CornerStatusOrDismiss({
    required this.hovered,
    required this.playing,
    required this.volumeFeedback,
    required this.ink,
    required this.accent,
    required this.onDismiss,
  });

  final bool hovered;
  final bool playing;
  final double? volumeFeedback;
  final Color ink;
  final Color accent;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (volumeFeedback != null) {
      final pct = (volumeFeedback! * 100).round();
      child = Container(
        key: const ValueKey('volume'),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: ink.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '$pct%',
          style: TextStyle(
            fontSize: 9.5,
            height: 1.1,
            fontWeight: FontWeight.w600,
            color: ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    } else if (hovered) {
      child = _DismissIconButton(
        key: const ValueKey('dismiss'),
        ink: ink,
        onDismiss: onDismiss,
      );
    } else if (playing) {
      child = SizedBox.square(
        key: const ValueKey('eq'),
        dimension: 20,
        child: Center(child: _MiniEqualizer(color: accent)),
      );
    } else {
      child = SizedBox.square(
        key: const ValueKey('note'),
        dimension: 20,
        child: Center(
          child: Icon(
            Icons.music_note_rounded,
            size: 16,
            color: ink.withValues(alpha: 0.86),
          ),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 140),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: child,
    );
  }
}

class _DismissIconButton extends StatefulWidget {
  const _DismissIconButton({
    required this.ink,
    required this.onDismiss,
    super.key,
  });

  final Color ink;
  final VoidCallback onDismiss;

  @override
  State<_DismissIconButton> createState() => _DismissIconButtonState();
}

class _DismissIconButtonState extends State<_DismissIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Hide for this track',
    child: Tooltip(
      message: 'Hide for this track',
      child: Squash(
        scaleX: 0.08,
        scaleY: 0.1,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onDismiss,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: _hovered
                    ? widget.ink.withValues(alpha: 0.14)
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: widget.ink.withValues(alpha: _hovered ? 1.0 : 0.84),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Subtle 3-bar playing indicator that pauses cleanly when playback pauses or
/// reduced motion is enabled.
class _MiniEqualizer extends StatefulWidget {
  const _MiniEqualizer({required this.color});

  final Color color;

  @override
  State<_MiniEqualizer> createState() => _MiniEqualizerState();
}

class _MiniEqualizerState extends State<_MiniEqualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  void _syncTicker() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller.stop();
      _controller.value = 0.25;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final phase = _controller.value * math.pi * 2;
          return SizedBox(
            width: 12,
            height: 12,
            child: CustomPaint(
              painter: _EqualizerPainter(phase: phase, color: widget.color),
            ),
          );
        },
      ),
    );
  }
}

class _EqualizerPainter extends CustomPainter {
  const _EqualizerPainter({required this.phase, required this.color});

  final double phase;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    const barWidth = 2.1;
    final spacing = (size.width - barWidth * 3) / 2;
    const offsets = [0.0, 1.9, 3.6];
    const minFrac = 0.30;
    for (var i = 0; i < 3; i++) {
      final wave = 0.5 + 0.5 * math.sin(phase + offsets[i]);
      final h = size.height * (minFrac + (1.0 - minFrac) * wave);
      final x = i * (barWidth + spacing);
      final top = size.height - h;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, barWidth, h),
          const Radius.circular(barWidth / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_EqualizerPainter old) =>
      old.phase != phase || old.color != color;
}

class _MediaTransportButton extends StatefulWidget {
  const _MediaTransportButton({
    required this.icon,
    required this.iconSize,
    required this.hitSize,
    required this.color,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
    this.fillColor,
  });

  final IconData icon;
  final double iconSize;
  final double hitSize;
  final Color color;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final Color? fillColor;

  @override
  State<_MediaTransportButton> createState() => _MediaTransportButtonState();
}

class _MediaTransportButtonState extends State<_MediaTransportButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final fg = widget.color.withValues(alpha: enabled ? 0.96 : 0.34);
    final bg = !enabled
        ? Colors.transparent
        : _hovered
        ? widget.color.withValues(alpha: widget.filled ? 0.22 : 0.14)
        : widget.filled
        ? (widget.fillColor ?? widget.color.withValues(alpha: 0.12))
        : Colors.transparent;

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.tooltip,
      child: Tooltip(
        message: widget.tooltip,
        child: Squash(
          enabled: enabled,
          scaleX: 0.08,
          scaleY: 0.10,
          child: MouseRegion(
            cursor: enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onPressed,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: widget.hitSize,
                height: widget.hitSize,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Center(
                  child: Icon(widget.icon, size: widget.iconSize, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlimProgressScrubber extends StatelessWidget {
  const _SlimProgressScrubber({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    required this.emphasized,
    required this.canSeek,
    required this.onHoverChanged,
    required this.onScrubUpdate,
    required this.onScrubCommit,
    required this.onScrubEnd,
    required this.onScrubCancel,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;
  final bool emphasized;
  final bool canSeek;
  final ValueChanged<bool> onHoverChanged;
  final ValueChanged<double> onScrubUpdate;
  final ValueChanged<double> onScrubCommit;
  final VoidCallback onScrubEnd;
  final VoidCallback onScrubCancel;

  double _fractionFor(double dx, double width) {
    if (width <= 0) return 0.0;
    return (dx / width).clamp(0.0, 1.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final pct = (progress.clamp(0.0, 1.0) * 100).round();
    return Semantics(
      slider: canSeek,
      label: 'Playback position',
      value: '$pct%',
      onIncrease: canSeek
          ? () => onScrubCommit((progress + 0.05).clamp(0.0, 1.0))
          : null,
      onDecrease: canSeek
          ? () => onScrubCommit((progress - 0.05).clamp(0.0, 1.0))
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          Widget bar = CustomPaint(
            painter: _SlimProgressPainter(
              progress: progress.clamp(0.0, 1.0),
              activeColor: activeColor,
              trackColor: trackColor,
              emphasized: emphasized,
            ),
          );
          if (!canSeek) return bar;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => onHoverChanged(true),
            onExit: (_) => onHoverChanged(false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) =>
                  onScrubCommit(_fractionFor(d.localPosition.dx, width)),
              onHorizontalDragStart: (d) =>
                  onScrubUpdate(_fractionFor(d.localPosition.dx, width)),
              onHorizontalDragUpdate: (d) =>
                  onScrubUpdate(_fractionFor(d.localPosition.dx, width)),
              onHorizontalDragEnd: (_) => onScrubEnd(),
              onHorizontalDragCancel: onScrubCancel,
              child: bar,
            ),
          );
        },
      ),
    );
  }
}

class _SlimProgressPainter extends CustomPainter {
  const _SlimProgressPainter({
    required this.progress,
    required this.activeColor,
    required this.trackColor,
    required this.emphasized,
  });

  final double progress;
  final Color activeColor;
  final Color trackColor;
  final bool emphasized;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 2 || size.height <= 0) return;
    final trackHeight = emphasized ? 4.0 : 2.5;
    final midY = size.height / 2;
    final trackRect = Rect.fromLTWH(
      0,
      midY - trackHeight / 2,
      size.width,
      trackHeight,
    );
    final radius = Radius.circular(trackHeight / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(trackRect, radius),
      Paint()..color = trackColor,
    );

    final fillWidth = (size.width * progress).clamp(0.0, size.width);
    if (fillWidth > 0.5) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, midY - trackHeight / 2, fillWidth, trackHeight),
          radius,
        ),
        Paint()
          ..color = emphasized
              ? activeColor
              : activeColor.withValues(alpha: 0.88),
      );
    }

    if (emphasized) {
      final thumbX = fillWidth.clamp(3.5, size.width - 3.5);
      canvas.drawCircle(
        Offset(thumbX, midY),
        3.5,
        Paint()..color = activeColor,
      );
    }
  }

  @override
  bool shouldRepaint(_SlimProgressPainter old) =>
      old.progress != progress ||
      old.activeColor != activeColor ||
      old.trackColor != trackColor ||
      old.emphasized != emphasized;
}
