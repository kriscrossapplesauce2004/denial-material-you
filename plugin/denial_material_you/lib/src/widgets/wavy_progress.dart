import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:m3e_collection/m3e_collection.dart'
    show LinearProgressIndicatorM3E, LinearProgressM3ESize, ProgressM3EShape;

import 'liquid_physics.dart';

/// Expressive wavy progress indicator: a flowing wave up to the playhead, a
/// clean gap (plus optional vertical M3E capsule playhead), then a flat track.
///
/// Uses `m3e_collection`'s real [LinearProgressIndicatorM3E] at standard panel
/// heights (`>= 10` px) and a crisp pixel-aligned micro-wave for compact
/// sub-10 px bar pills. Value changes pour on [LiquidTuning.level] unless the
/// user is actively scrubbing via [onSeek].
class WavyProgress extends StatefulWidget {
  const WavyProgress({
    required this.value,
    this.moving = true,
    this.height = 10,
    this.amplitude = 2.5,
    this.wavelength = 20,
    this.stroke = 3,
    this.activeColor,
    this.trackColor,
    this.showPlayhead,
    this.label,
    this.onSeek,
    super.key,
  });

  /// Progress fraction from `0` to `1`.
  final double value;
  final bool moving;
  final double height;
  final double amplitude;
  final double wavelength;
  final double stroke;
  final Color? activeColor;
  final Color? trackColor;

  /// Paints the crisp vertical M3E capsule playhead at the wave tip (as seen in
  /// `desk-apps.png` and `desk-qs.png`). Defaults to `onSeek != null`.
  final bool? showPlayhead;
  final String? label;

  /// Optional seek callback; when non-null, tapping or dragging scrubs the
  /// playhead directly under the finger/pointer.
  final ValueChanged<double>? onSeek;

  @override
  State<WavyProgress> createState() => _WavyProgressState();
}

class _WavyProgressState extends State<WavyProgress>
    with SingleTickerProviderStateMixin {
  late final _WavyMotion _motion = _WavyMotion(
    this,
    value: widget.value.clamp(0.0, 1.0),
    moving: widget.moving,
  );
  double? _scrubValue;

  bool get _reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.sync(
      value: _scrubValue ?? widget.value.clamp(0.0, 1.0),
      moving: widget.moving,
      direct: _scrubValue != null,
      reduceMotion: _reduceMotion,
    );
  }

  @override
  void didUpdateWidget(WavyProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.sync(
      value: _scrubValue ?? widget.value.clamp(0.0, 1.0),
      moving: widget.moving,
      direct: _scrubValue != null,
      reduceMotion: _reduceMotion,
    );
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _seekTo(Offset local, double width) {
    if (widget.onSeek == null || width <= 0) return;
    final next = (local.dx / width).clamp(0.0, 1.0).toDouble();
    _scrubValue = next;
    _motion.sync(
      value: next,
      moving: widget.moving,
      direct: true,
      reduceMotion: _reduceMotion,
    );
    widget.onSeek!(next);
  }

  void _endSeek() {
    _scrubValue = null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final active = widget.activeColor ?? scheme.primary;
    final track =
        widget.trackColor ??
        scheme.onSurface.withValues(alpha: dark ? 0.22 : 0.20);
    final clamped = (_scrubValue ?? widget.value).clamp(0.0, 1.0);
    final pct = (clamped * 100).round();
    final playhead = widget.showPlayhead ?? (widget.onSeek != null);

    // Standard panel heights (>= 10 px) render via real M3E
    // LinearProgressIndicatorM3E; ultra-compact bar pills (< 10 px) use the
    // crisp micro-wave painter so 2 px strokes stay razor-sharp inside 28 px.
    Widget painted;
    if (widget.height >= 10) {
      final size = widget.height >= 14
          ? LinearProgressM3ESize.m
          : LinearProgressM3ESize.s;
      painted = AnimatedBuilder(
        animation: _motion,
        builder: (context, _) {
          final indicator = LinearProgressIndicatorM3E(
            value: _motion.value,
            size: size,
            shape: widget.moving
                ? ProgressM3EShape.wavy
                : ProgressM3EShape.flat,
            phase: _motion.phase * 2 * math.pi,
            activeColor: active,
            trackColor: track,
            inset: 0,
          );
          if (!playhead) return indicator;
          return CustomPaint(
            foregroundPainter: _PlayheadPainter(
              value: _motion.value,
              color: active,
            ),
            child: indicator,
          );
        },
      );
    } else {
      painted = RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _MicroWavyPainter(
            motion: _motion,
            active: active,
            track: track,
            amplitude: widget.amplitude,
            wavelength: widget.wavelength,
            stroke: widget.stroke,
            showPlayhead: playhead,
          ),
        ),
      );
    }

    if (widget.onSeek != null) {
      painted = LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _seekTo(d.localPosition, width),
              onTapUp: (_) => _endSeek(),
              onHorizontalDragStart: (d) => _seekTo(d.localPosition, width),
              onHorizontalDragUpdate: (d) => _seekTo(d.localPosition, width),
              onHorizontalDragEnd: (_) => _endSeek(),
              onHorizontalDragCancel: _endSeek,
              child: painted,
            ),
          );
        },
      );
    }

    return Semantics(
      slider: widget.onSeek != null,
      label: widget.label,
      value: '$pct%',
      onIncrease: widget.onSeek == null
          ? null
          : () => widget.onSeek!((clamped + 0.05).clamp(0.0, 1.0)),
      onDecrease: widget.onSeek == null
          ? null
          : () => widget.onSeek!((clamped - 0.05).clamp(0.0, 1.0)),
      child: painted,
    );
  }
}

class _PlayheadPainter extends CustomPainter {
  const _PlayheadPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4) return;
    final x = (size.width * value).clamp(2.0, size.width - 2.0);
    final h = math.max(12.0, size.height + 2);
    final rect = Rect.fromCenter(
      center: Offset(x, size.height / 2),
      width: 3,
      height: h,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(1.5)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_PlayheadPainter old) =>
      old.value != value || old.color != color;
}

class _WavyMotion extends ChangeNotifier {
  _WavyMotion(
    TickerProvider vsync, {
    required double value,
    required bool moving,
  }) : _level = LiquidTuning.level(value),
       _amp = LiquidSpring(moving ? 1 : 0, stiffness: 300, dampingRatio: 0.85),
       _moving = moving {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  final LiquidSpring _level;
  final LiquidSpring _amp;
  Duration? _last;
  double _phase = 0;
  bool _moving;
  bool _disposed = false;

  double get value => _level.value.clamp(0.0, 1.0);
  double get amp => _amp.value.clamp(0.0, 1.2);
  double get phase => _phase;

  void sync({
    required double value,
    required bool moving,
    required bool direct,
    required bool reduceMotion,
  }) {
    if (_disposed) return;
    _moving = moving;
    if (direct || reduceMotion) {
      _level.set(value);
    } else {
      _level.target = value;
    }
    _amp.target = moving ? 1.0 : 0.0;
    if (reduceMotion) {
      _amp.settle();
      _phase = 0;
      _ticker.stop();
      notifyListeners();
      return;
    }
    final active = _moving || !_amp.resting(0.005) || !_level.resting(0.001);
    if (active && !_ticker.isActive) {
      _last = null;
      _ticker.start();
    }
    notifyListeners();
  }

  void _tick(Duration elapsed) {
    if (_disposed) return;
    final last = _last;
    _last = elapsed;
    final dt = last == null
        ? 1 / 120
        : ((elapsed - last).inMicroseconds / 1e6).clamp(
            0.0,
            LiquidSpring.maxFrameDt,
          );
    _level.step(dt);
    _amp.step(dt);
    if (_moving) {
      _phase = (_phase + dt * 1.2) % 1.0;
    }
    final resting = !_moving && _amp.resting(0.005) && _level.resting(0.001);
    if (resting) {
      _level.settle();
      _amp.settle();
      _ticker.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.dispose();
    super.dispose();
  }
}

class _MicroWavyPainter extends CustomPainter {
  _MicroWavyPainter({
    required this.motion,
    required this.active,
    required this.track,
    required this.amplitude,
    required this.wavelength,
    required this.stroke,
    required this.showPlayhead,
  }) : super(repaint: motion);

  final _WavyMotion motion;
  final Color active;
  final Color track;
  final double amplitude;
  final double wavelength;
  final double stroke;
  final bool showPlayhead;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    final head = size.width * motion.value;
    final gap = stroke * 1.6;
    final halfStroke = stroke / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    if (head + gap < size.width - halfStroke) {
      canvas.drawLine(
        Offset(math.max(head + gap, halfStroke), mid),
        Offset(size.width - halfStroke, mid),
        paint..color = track,
      );
    }

    if (head > halfStroke) {
      final a = amplitude * motion.amp;
      if (a.abs() < 0.05) {
        canvas.drawLine(
          Offset(halfStroke, mid),
          Offset(head, mid),
          paint..color = active,
        );
      } else {
        final wave = Path();
        final omega = (2 * math.pi) / wavelength;
        final phaseRad = motion.phase * 2 * math.pi;
        var first = true;
        for (var x = halfStroke; x < head; x += 1.5) {
          final y = mid + a * math.sin(x * omega - phaseRad);
          if (first) {
            wave.moveTo(x, y);
            first = false;
          } else {
            wave.lineTo(x, y);
          }
        }
        final endY = mid + a * math.sin(head * omega - phaseRad);
        if (first) {
          wave.moveTo(head, endY);
        } else {
          wave.lineTo(head, endY);
        }
        canvas.drawPath(wave, paint..color = active);
      }
    }

    if (showPlayhead && size.width > 4) {
      final x = head.clamp(1.5, size.width - 1.5);
      final h = math.max(size.height + 2, 10.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, mid), width: 2.5, height: h),
          const Radius.circular(1.25),
        ),
        Paint()..color = active,
      );
    }
  }

  @override
  bool shouldRepaint(_MicroWavyPainter old) =>
      old.motion != motion ||
      old.active != active ||
      old.track != track ||
      old.amplitude != amplitude ||
      old.wavelength != wavelength ||
      old.stroke != stroke ||
      old.showPlayhead != showPlayhead;
}
