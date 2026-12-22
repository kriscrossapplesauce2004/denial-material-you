import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../live/live_activity.dart';
import 'motion.dart';

IconData liveIcon(LiveActivity activity) => switch (activity.kind) {
  LiveKind.download => Icons.arrow_downward_rounded,
  LiveKind.job => Icons.file_copy_rounded,
  LiveKind.timer => Icons.timer_rounded,
  LiveKind.drive => Icons.usb_rounded,
  LiveKind.microphone =>
    activity.state == LiveState.paused
        ? Icons.mic_off_rounded
        : Icons.mic_rounded,
  LiveKind.memory => Icons.memory_rounded,
};

/// A ring that fills as an activity gets on. It turns while nobody knows how
/// long it takes, and closes into a disc with a tick at the end.
class LiveRing extends StatefulWidget {
  const LiveRing({
    required this.activity,
    required this.size,
    required this.color,
    required this.track,
    required this.ink,
    required this.onColor,
    required this.error,
    this.stroke = 2.2,
    this.wavy = false,
    super.key,
  });

  final LiveActivity activity;
  final double size;
  final double stroke;

  /// The arc, and the disc at the end.
  final Color color;
  final Color track;

  /// The icon inside the ring, and the one on the disc.
  final Color ink;
  final Color onColor;
  final Color error;

  /// Google's wavy arc; for rings large enough to see it.
  final bool wavy;

  @override
  State<LiveRing> createState() => _LiveRingState();
}

class _LiveRingState extends State<LiveRing>
    with SingleTickerProviderStateMixin {
  late final _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  bool get _turns =>
      widget.activity.hasRing &&
      widget.activity.progress == null &&
      widget.activity.state == LiveState.running;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LiveRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_turns && !still) {
      if (!_turn.isAnimating) _turn.repeat();
    } else {
      _turn.stop();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final ended =
        activity.state == LiveState.done || activity.state == LiveState.failed;
    final color = activity.state == LiveState.failed
        ? widget.error
        : widget.color;
    final ring = activity.hasRing;
    final icon = switch (activity.state) {
      LiveState.done when activity.kind == LiveKind.timer =>
        Icons.notifications_active_rounded,
      LiveState.done => Icons.check_rounded,
      LiveState.failed => Icons.priority_high_rounded,
      LiveState.paused when activity.kind != LiveKind.microphone =>
        Icons.pause_rounded,
      _ => liveIcon(activity),
    };
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: SpringValue(
          value: ended ? 1 : 0,
          spring: LiquidSprings.bouncy,
          builder: (context, disc, _) => SpringValue(
            value: activity.progress ?? 0,
            from: 0,
            spring: LiquidSprings.layout,
            builder: (context, value, _) => AnimatedBuilder(
              animation: _turn,
              builder: (context, child) => CustomPaint(
                painter: _RingPainter(
                  value: activity.progress == null && ring
                      ? 0.28
                      : value.clamp(0.0, 1.0),
                  turn: _turns ? _turn.value : 0,
                  disc: disc.clamp(0.0, 1.15),
                  color: activity.state == LiveState.paused
                      ? color.withValues(alpha: 0.6)
                      : color,
                  track: ring ? widget.track : Colors.transparent,
                  stroke: ring ? widget.stroke : 0,
                  wavy: widget.wavy && activity.state != LiveState.paused,
                ),
                child: child,
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: widget.size * (ring && !ended ? 0.52 : 0.7),
                  color: ended ? widget.onColor : widget.ink,
                  shadows: const [],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.turn,
    required this.disc,
    required this.color,
    required this.track,
    required this.stroke,
    required this.wavy,
  });

  final double value;
  final double turn;
  final double disc;
  final Color color;
  final Color track;
  final double stroke;
  final bool wavy;

  static const _waves = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2;
    if (disc > 0.01) {
      canvas.drawCircle(center, outer * disc, Paint()..color = color);
      if (disc >= 0.99) return;
    }
    if (stroke <= 0) return;
    final amplitude = wavy ? stroke * 0.42 : 0.0;
    final radius = outer - stroke / 2 - amplitude;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    final start = -math.pi / 2 + turn * 2 * math.pi;
    final sweep = value * 2 * math.pi;
    final bounds = Rect.fromCircle(center: center, radius: radius);

    // The gap Material leaves between the arc and what is still to come.
    final gap = value <= 0 ? 0.0 : (stroke * 1.9) / radius;
    final rest = 2 * math.pi - sweep - 2 * gap;
    if (rest > 0.02) {
      canvas.drawArc(
        bounds,
        start + sweep + gap,
        rest,
        false,
        paint..color = track,
      );
    }
    if (value <= 0) return;
    paint.color = color;
    if (!wavy) {
      canvas.drawArc(bounds, start, sweep, false, paint);
      return;
    }
    final path = Path();
    final steps = math.max(2, (sweep * 24).ceil());
    // The wave settles into a plain circle at the end.
    final height = amplitude * (1 - ((value - 0.9) / 0.1).clamp(0.0, 1.0));
    for (var i = 0; i <= steps; i++) {
      final angle = sweep * i / steps;
      final r = radius + height * math.sin(angle * _waves);
      final point = center + Offset.fromDirection(start + angle, r);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.turn != turn ||
      old.disc != disc ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke ||
      old.wavy != wavy;
}
