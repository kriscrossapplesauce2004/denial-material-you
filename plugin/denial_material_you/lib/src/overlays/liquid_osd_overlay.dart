import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../color/scheme.dart' show GlassTier;
import '../color/theme.dart';
import '../widgets/glass.dart';
import '../widgets/motion.dart';
import 'osd_math.dart';

export 'osd_math.dart' show LiquidOsdPhysics, OsdKind, OsdMetrics;

/// Immutable snapshot of the active Liquid Bead OSD.
@immutable
final class LiquidOsdEvent {
  const LiquidOsdEvent({
    required this.kind,
    required this.level,
    required this.sequence,
    this.muted = false,
    this.lockedOn = false,
    this.subtitle = '',
    this.hitBoundary = false,
  });

  final OsdKind kind;
  final double level;
  final int sequence;
  final bool muted;
  final bool lockedOn;
  final String subtitle;
  final bool hitBoundary;
}

/// Controller accepting Volume, Mic, Brightness (backlight + DDC/CI),
/// Keyboard Backlight, and Caps/Num Lock OSD updates.
class LiquidOsdController extends Notifier<LiquidOsdEvent?> {
  int _seq = 0;

  @override
  LiquidOsdEvent? build() => null;

  void show({
    required OsdKind kind,
    required double level,
    bool muted = false,
    bool lockedOn = false,
    String subtitle = '',
    bool hitBoundary = false,
  }) {
    final clamped = level.clamp(0.0, 1.0).toDouble();
    final boundary = hitBoundary || clamped <= 0.005 || clamped >= 0.995;
    state = LiquidOsdEvent(
      kind: kind,
      level: clamped,
      sequence: ++_seq,
      muted: muted,
      lockedOn: lockedOn,
      subtitle: subtitle,
      hitBoundary: boundary,
    );
  }

  void dismiss() => state = null;
}

final liquidOsdProvider =
    NotifierProvider<LiquidOsdController, LiquidOsdEvent?>(
      LiquidOsdController.new,
    );

/// Desktop Liquid Bead OSD overlay (`ShellSurfaceLayer.aboveWindows`):
/// - Enters below top bar as a round `44 px` bead (`slideIn`) -> stretches
///   (`growIn`) into a `220 × 44 px` glass capsule.
/// - Rapid key steps preserve `level` velocity (`k=300, ζ=0.80`), kick
///   `stretch` (`240` / `520 px/s` at ends), and slosh `surface` (`k=340, ζ=0.20`).
/// - Double-painted ink (`onSurface` on track + clipped `onPrimary` over fill).
/// - Ray swing thresholds at `0.01 / 0.34 / 0.67`.
/// - Auto-retracts into its bead `1.5 s` after last input.
class LiquidOsdOverlay extends ConsumerStatefulWidget {
  const LiquidOsdOverlay({required this.barThickness, super.key});

  final double barThickness;

  @override
  ConsumerState<LiquidOsdOverlay> createState() => _LiquidOsdOverlayState();
}

class _LiquidOsdOverlayState extends ConsumerState<LiquidOsdOverlay>
    with SingleTickerProviderStateMixin {
  late final _OsdMotion _motion = _OsdMotion(this);
  Timer? _retractTimer;
  LiquidOsdEvent? _lastEvent;
  int _lastSeq = -1;

  @override
  void dispose() {
    _retractTimer?.cancel();
    _motion.dispose();
    super.dispose();
  }

  void _onEvent(LiquidOsdEvent event, bool reduceMotion) {
    _lastEvent = event;
    _lastSeq = event.sequence;
    _motion.physics.showValue(
      event.kind.isLockIndicator ? (event.lockedOn ? 1.0 : 0.0) : event.level,
      hitBoundary: event.hitBoundary,
    );
    _motion.kick(reduceMotion: reduceMotion);
    _retractTimer?.cancel();
    _retractTimer = Timer(OsdMetrics.autoRetractDelay, () {
      if (!mounted) return;
      _motion.physics.retract();
      _motion.kick(
        reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final event = ref.watch(liquidOsdProvider);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (event != null && event.sequence != _lastSeq) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onEvent(event, reduceMotion);
      });
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Positioned(
      top: widget.barThickness + 10,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: AnimatedBuilder(
            animation: _motion,
            builder: (context, _) {
              final shown = _lastEvent;
              final p = _motion.physics;
              if (shown == null ||
                  (p.grow.value < 0.01 && p.slide.value < 0.01)) {
                return const SizedBox.shrink();
              }

              final w = OsdMetrics.capsuleWidthFor(p.grow.value);
              final h = OsdMetrics.capsuleHeight;
              final stretchX = (1.0 + p.stretch.value * 0.08).clamp(0.88, 1.14);
              final stretchY = (1.0 - p.stretch.value * 0.06).clamp(0.88, 1.12);
              final slideY = (1.0 - p.slide.value.clamp(0.0, 1.0)) * -28.0;
              final pct = (p.level.value.clamp(0.0, 1.0) * 100).round();
              final label = shown.kind.isLockIndicator
                  ? '${shown.kind.label} ${shown.lockedOn ? 'On' : 'Off'}'
                  : shown.muted
                  ? 'Muted'
                  : '$pct%';

              return Transform.translate(
                offset: Offset(0, slideY),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(stretchX, stretchY, 1),
                  child: SizedBox(
                    width: w,
                    height: h,
                    child: GlassBox(
                      tier: GlassTier.panel,
                      solidFill: MaterialYouScope.of(context).sys.panel,
                      radius: h / 2,
                      shadow: true,
                      child: CustomPaint(
                        painter: _LiquidOsdPainter(
                          level: shown.muted
                              ? 0.0
                              : p.level.value.clamp(0.0, 1.0),
                          slosh: p.surface.value,
                          fillColor: scheme.primary,
                          trackColor: scheme.onSurface.withValues(alpha: 0.08),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Base pass: `onSurface` ink across the full track.
                            _OsdForeground(
                              event: shown,
                              level: p.level.value.clamp(0.0, 1.0),
                              label: label,
                              color: scheme.onSurface,
                              textStyle: text.labelLarge,
                            ),
                            // Second pass: `onPrimary` ink clipped to the live
                            // sloshing liquid fill path (zero opacity fades!).
                            if (!shown.muted && p.level.value > 0.01)
                              ClipPath(
                                clipper: _OsdFillClipper(
                                  level: p.level.value.clamp(0.0, 1.0),
                                  slosh: p.surface.value,
                                ),
                                child: _OsdForeground(
                                  event: shown,
                                  level: p.level.value.clamp(0.0, 1.0),
                                  label: label,
                                  color: scheme.onPrimary,
                                  textStyle: text.labelLarge,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OsdMotion extends LiquidMotionController {
  _OsdMotion(super.vsync);

  final LiquidOsdPhysics physics = LiquidOsdPhysics();

  @override
  List<LiquidSpring> get springs => physics.all;

  @override
  bool advance(double dt) => physics.step(dt);
}

Path _buildLiquidFillPath(Size size, double level, double slosh) {
  final fillW = size.width * level.clamp(0.0, 1.0);
  if (fillW <= 0.5) return Path();
  final wave = slosh.clamp(-8.0, 8.0) * 1.4;
  return Path()
    ..moveTo(0, 0)
    ..lineTo(fillW, 0)
    ..quadraticBezierTo(
      (fillW + wave).clamp(0.0, size.width),
      size.height * 0.5,
      fillW,
      size.height,
    )
    ..lineTo(0, size.height)
    ..close();
}

class _LiquidOsdPainter extends CustomPainter {
  const _LiquidOsdPainter({
    required this.level,
    required this.slosh,
    required this.fillColor,
    required this.trackColor,
  });

  final double level;
  final double slosh;
  final Color fillColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(rect, Paint()..color = trackColor);
    if (level > 0.005) {
      final path = _buildLiquidFillPath(size, level, slosh);
      canvas.drawPath(path, Paint()..color = fillColor);
      // Specular glint along the leading liquid edge.
      final edgeX = (size.width * level).clamp(2.0, size.width - 2.0);
      canvas.drawLine(
        Offset(edgeX - 1.5, 4),
        Offset(edgeX - 1.5, size.height - 4),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..strokeWidth = 1.5,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LiquidOsdPainter old) =>
      old.level != level ||
      old.slosh != slosh ||
      old.fillColor != fillColor ||
      old.trackColor != trackColor;
}

class _OsdFillClipper extends CustomClipper<Path> {
  const _OsdFillClipper({required this.level, required this.slosh});

  final double level;
  final double slosh;

  @override
  Path getClip(Size size) => _buildLiquidFillPath(size, level, slosh);

  @override
  bool shouldReclip(_OsdFillClipper old) =>
      old.level != level || old.slosh != slosh;
}

class _OsdForeground extends StatelessWidget {
  const _OsdForeground({
    required this.event,
    required this.level,
    required this.label,
    required this.color,
    required this.textStyle,
  });

  final LiquidOsdEvent event;
  final double level;
  final String label;
  final Color color;
  final TextStyle? textStyle;

  IconData _iconFor() {
    final rays = OsdMetrics.rayCountForLevel(level, muted: event.muted);
    return switch (event.kind) {
      OsdKind.volume => switch (rays) {
        0 => Icons.volume_off_rounded,
        1 => Icons.volume_mute_rounded,
        2 => Icons.volume_down_rounded,
        _ => Icons.volume_up_rounded,
      },
      OsdKind.mic => event.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
      OsdKind.brightness => switch (rays) {
        0 => Icons.brightness_low_rounded,
        1 => Icons.brightness_low_rounded,
        2 => Icons.brightness_medium_rounded,
        _ => Icons.brightness_high_rounded,
      },
      OsdKind.keyboardBacklight =>
        rays == 0 ? Icons.keyboard_outlined : Icons.keyboard_rounded,
      OsdKind.capsLock => Icons.keyboard_capslock_rounded,
      OsdKind.numLock => Icons.dialpad_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final rays = OsdMetrics.rayCountForLevel(level, muted: event.muted);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Transform.rotate(
            angle: event.kind == OsdKind.brightness ? rays * math.pi / 12 : 0,
            child: Icon(_iconFor(), size: 20, color: color),
          ),
          const Spacer(),
          Text(
            label,
            maxLines: 1,
            style: textStyle?.copyWith(
              color: color,
              fontVariations: const [FontVariation('wght', 650)],
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
